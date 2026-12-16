package app.shelf.shelf

import android.content.Context
import android.os.Handler
import android.os.Looper
import com.yausername.ffmpeg.FFmpeg
import com.yausername.youtubedl_android.YoutubeDL
import com.yausername.youtubedl_android.YoutubeDLException
import com.yausername.youtubedl_android.YoutubeDLRequest
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.IOException
import java.net.HttpURLConnection
import java.net.SocketTimeoutException
import java.net.URL
import java.net.UnknownHostException
import java.util.zip.ZipEntry
import java.util.zip.ZipInputStream
import java.util.zip.ZipOutputStream
import org.json.JSONObject
import java.util.concurrent.Executors

/**
 * Site links (YouTube, Facebook, Instagram, …) through youtubedl-android,
 * which bundles Python, yt-dlp and ffmpeg. yt-dlp both resolves the page and
 * downloads; the Dart engine only schedules it and publishes the result.
 */
object SiteEngine {
    private val pool = Executors.newCachedThreadPool()
    private val main = Handler(Looper.getMainLooper())
    @Volatile private var ready = false

    /** First use unpacks Python (a few seconds), so it runs off the main thread. */
    @Synchronized
    private fun ensureInit(context: Context) {
        if (ready) return
        YoutubeDL.getInstance().init(context.applicationContext)
        FFmpeg.getInstance().init(context.applicationContext)
        ready = true
    }

    fun handles(method: String) = method.startsWith("site")

    /**
     * Options for every request: a persistent cache (YouTube's player code,
     * so later links resolve faster) and permission to fetch yt-dlp's
     * YouTube challenge solver (yt-dlp-ejs) if this yt-dlp build lacks it.
     */
    private fun YoutubeDLRequest.common(context: Context): YoutubeDLRequest =
        addOption("--cache-dir", File(context.cacheDir, "yt-dlp").absolutePath)
            .addOption("--remote-components", "ejs:github")
            .addOption("--no-warnings")

    fun onCall(context: Context, call: MethodCall, result: MethodChannel.Result, progress: (Map<String, Any?>) -> Unit) {
        when (call.method) {
            "siteInfo" -> run(result) {
                val url = call.argument<String>("url")!!
                // full: skip NewPipe (the «استمع» video switch when NewPipe
                // had no picture-and-sound stream).
                val full = call.argument<Boolean>("full") ?: false
                // YouTube: NewPipe answers in a second or two; anything it
                // can't read goes to yt-dlp below.
                if (!full && FastEngine.supports(url)) {
                    try {
                        return@run FastEngine.info(url)
                    } catch (e: Throwable) {
                        lastFastError = e.toString()
                    }
                }
                ensureInit(context)
                val req = YoutubeDLRequest(url)
                    .addOption("-J")
                    .addOption("--no-playlist")
                    .common(context)
                // Caught in the in-app browser: say which page it came from.
                call.argument<String>("referer")?.let { req.addOption("--referer", it) }
                YoutubeDL.getInstance().execute(req, null, null).out
            }
            "sitePlaylist" -> run(result) {
                // A playlist or channel (0.5): the entries only, no formats,
                // so 50 videos list in seconds.
                ensureInit(context)
                val req = YoutubeDLRequest(call.argument<String>("url")!!)
                    .addOption("-J")
                    .addOption("--flat-playlist")
                    .common(context)
                call.argument<Int>("limit")?.let { req.addOption("--playlist-end", it) }
                if (call.argument<Boolean>("dates") == true) {
                    req.addOption("--extractor-args", "youtubetab:approximate_date")
                }
                YoutubeDL.getInstance().execute(req, null, null).out
            }
            "siteListSearch" -> run(result) {
                // «تنزيل قائمة أو قناة» (0.5.7): NewPipe first, else yt-dlp
                // reading YouTube's results page with the same filter.
                val query = call.argument<String>("query")!!
                val channels = call.argument<Boolean>("channels") ?: false
                try {
                    return@run FastEngine.searchLists(query, channels)
                } catch (e: Throwable) {
                    lastFastError = e.toString()
                }
                ensureInit(context)
                val req = YoutubeDLRequest(call.argument<String>("fallbackUrl")!!)
                    .addOption("-J")
                    .addOption("--flat-playlist")
                    .addOption("--playlist-end", 20)
                    .common(context)
                YoutubeDL.getInstance().execute(req, null, null).out
            }
            "siteSearch" -> run(result) {
                // The Listen tab (0.4.1): NewPipe answers fast; yt-dlp if it can't.
                // 0.4.5: "next" (NewPipe's page) or "count" (yt-dlp) for more.
                val query = call.argument<String>("query")!!
                val next = call.argument<String>("next")
                val count = call.argument<Int>("count") ?: 20
                try {
                    return@run if (next != null) FastEngine.searchMore(query, next)
                    else FastEngine.search(query)
                } catch (e: Throwable) {
                    lastFastError = e.toString()
                }
                ensureInit(context)
                val req = YoutubeDLRequest("ytsearch$count:$query")
                    .addOption("-J")
                    .addOption("--flat-playlist")
                    .common(context)
                YoutubeDL.getInstance().execute(req, null, null).out
            }
            "siteDownload" -> run(result) {
                val id = call.argument<Int>("id")!!
                val dir = File(call.argument<String>("dir")!!).apply { mkdirs() }
                val format = call.argument<String>("format")!!
                val merge = call.argument<Boolean>("merge") ?: false
                val extract = format.startsWith("x:")
                val url = call.argument<String>("url")!!
                // Reuse the page read at add time (much faster start) when given.
                var infoJson = call.argument<String>("infoJson")

                // Fast path (YouTube): our own multi-connection download and
                // MediaMuxer. Any failure falls through to yt-dlp, which
                // reads the page itself.
                if (FastEngine.supports(url)) {
                    val saved = infoJson?.let { path -> try { File(path).readText() } catch (_: Exception) { null } }
                    val wasFast = saved != null && FastEngine.isFast(saved)
                    // First the answer saved at add time; if its links have
                    // expired, read the page again once.
                    val sources = if (wasFast) listOf<() -> String>({ saved!! }, { FastEngine.info(url) })
                        else if (saved == null) listOf<() -> String>({ FastEngine.info(url) })
                        else emptyList()
                    for ((n, source) in sources.withIndex()) {
                        try {
                            val answer = source()
                            // A fresh read replaces the saved answer, so the
                            // next resume starts from links that still work
                            // (stream links expire after a few hours and are
                            // tied to the network's address).
                            val fresh = n > 0 || saved == null
                            if (fresh) try { File(dir, "info.json").writeText(answer) } catch (_: Exception) {}
                            val out = FastEngine.download(id, JSONObject(answer), format, dir) { percent, eta ->
                                main.post { progress(mapOf("id" to id, "progress" to percent, "eta" to eta)) }
                            }
                            if (out != null) return@run out.absolutePath
                            break // this quality needs yt-dlp
                        } catch (e: FastEngine.Cancelled) {
                            throw Cancelled()
                        } catch (e: Throwable) {
                            lastFastError = e.toString()
                        }
                    }
                    // yt-dlp can't load NewPipe's answer.
                    if (wasFast) infoJson = null
                }
                ensureInit(context)
                val req = (if (infoJson != null) YoutubeDLRequest(emptyList<String>()).addOption("--load-info-json", infoJson)
                    else YoutubeDLRequest(url))
                    .addOption("-f", if (extract) format.substring(2) else format)
                    .addOption("-N", 4)
                    // The format is part of the name: if a fresh page read picks
                    // another format, --continue must not append its bytes to
                    // the old format's .part file.
                    .addOption("-o", File(dir, "%(id)s.%(format_id)s.%(ext)s").absolutePath)
                    .addOption("--no-playlist")
                    .addOption("--no-mtime")
                    .addOption("--continue")
                    .common(context)
                if (merge && !extract) req.addOption("--merge-output-format", "mp4")
                if (extract) req.addOption("-x").addOption("--audio-format", "m4a")
                try {
                    YoutubeDL.getInstance().execute(req, "shelf-$id") { percent, eta, _ ->
                        main.post { progress(mapOf("id" to id, "progress" to percent.toDouble(), "eta" to eta)) }
                    }
                } catch (e: YoutubeDL.CanceledException) {
                    throw Cancelled()
                }
                finishedFile(dir)?.absolutePath ?: throw YoutubeDLException("no output file")
            }
            // Off the main thread: it runs a shell (pstree) and waits.
            "siteCancel" -> run(result) {
                FastEngine.cancel(call.argument<Int>("id")!!)
                YoutubeDL.getInstance().destroyProcessById("shelf-${call.argument<Int>("id")!!}")
                null
            }
            "siteUpdate" -> run(result) {
                ensureInit(context)
                update(context.applicationContext)
            }
            "siteVersion" -> run(result) {
                ensureInit(context)
                // The library only remembers versions it updated to itself;
                // ask the bundled yt-dlp otherwise.
                prefs(context).getString(TAG_KEY, null)
                    ?: YoutubeDL.getInstance().execute(YoutubeDLRequest(emptyList<String>()).addOption("--version"), null, null)
                        .out.trim().lineSequence().firstOrNull()
            }
            "siteWarmUp" -> run(result) { ensureInit(context); true }
            else -> try { result.notImplemented() } catch (_: Throwable) {}
        }
    }

    private class Cancelled : Exception()

    /** Why the fast path last gave up (for the problem report). */
    @Volatile var lastFastError: String? = null

    private const val TAG_KEY = "ytdlpTag"
    private fun prefs(context: Context) = context.getSharedPreferences("shelf_site_engine", Context.MODE_PRIVATE)

    /**
     * Updates yt-dlp straight from the official GitHub release, without the
     * GitHub API (rate limits, JSON parsing): /releases/latest redirects to
     * /tag/<version>; the `yt-dlp` asset of that tag replaces the bundled
     * one. Returns "updated" or "upToDate"; throws with a readable reason.
     */
    private fun update(context: Context): String {
        return try {
            updateFromGitHub(context)
        } catch (github: Exception) {
            try {
                updateFromPyPI(context)
            } catch (pypi: Exception) {
                throw YoutubeDLException("${github.message} · PyPI: ${pypi.message}")
            }
        }
    }

    private fun install(context: Context, file: File) {
        val dir = File(File(context.noBackupFilesDir, YoutubeDL.baseName), YoutubeDL.ytdlpDirName)
        val target = File(dir, YoutubeDL.ytdlpBin)
        dir.mkdirs()
        val backup = File(dir, "yt-dlp.old")
        if (target.exists()) target.renameTo(backup)
        try {
            file.copyTo(target, overwrite = true)
            backup.delete()
        } catch (e: IOException) {
            backup.renameTo(target)
            throw e
        }
    }

    private fun get(url: String, readTimeout: Int = 60_000): HttpURLConnection =
        (URL(url).openConnection() as HttpURLConnection).apply {
            instanceFollowRedirects = true
            connectTimeout = 15_000
            this.readTimeout = readTimeout
            setRequestProperty("User-Agent", "Shelf")
            if (responseCode != 200) throw IOException("HTTP $responseCode from ${URL(url).host}")
        }

    /**
     * Fallback when GitHub is unreachable: the same yt-dlp release from
     * PyPI (the official Python package), plus its YouTube solver
     * (yt-dlp-ejs), packed into one zip app with a __main__.py.
     */
    private fun updateFromPyPI(context: Context): String {
        fun wheelUrl(pkg: String): Pair<String, String> {
            val json = get("https://pypi.org/pypi/$pkg/json", 15_000).inputStream.use { it.readBytes().toString(Charsets.UTF_8) }
            val root = JSONObject(json)
            val version = root.getJSONObject("info").getString("version")
            val urls = root.getJSONArray("urls")
            for (i in 0 until urls.length()) {
                val u = urls.getJSONObject(i)
                if (u.getString("packagetype") == "bdist_wheel") return version to u.getString("url")
            }
            throw IOException("no wheel for $pkg")
        }
        val (version, dlpUrl) = wheelUrl("yt-dlp")
        if (prefs(context).getString(TAG_KEY, null) == version) return "upToDate"
        val ejsUrl = try { wheelUrl("yt-dlp-ejs").second } catch (_: Exception) { null }
        val out = File(context.cacheDir, "yt-dlp.pypi")
        try {
            val seen = HashSet<String>()
            ZipOutputStream(out.outputStream().buffered()).use { zip ->
                zip.putNextEntry(ZipEntry("__main__.py"))
                zip.write("import runpy\nrunpy.run_module('yt_dlp', run_name='__main__', alter_sys=True)\n".toByteArray())
                zip.closeEntry()
                seen.add("__main__.py")
                for (url in listOfNotNull(dlpUrl, ejsUrl)) {
                    ZipInputStream(get(url).inputStream.buffered()).use { wheel ->
                        while (true) {
                            val e = wheel.nextEntry ?: break
                            if (e.isDirectory || e.name.contains(".dist-info/") || !seen.add(e.name)) continue
                            zip.putNextEntry(ZipEntry(e.name))
                            wheel.copyTo(zip)
                            zip.closeEntry()
                        }
                    }
                }
            }
            if (out.length() < 1_000_000) throw IOException("package too small")
            install(context, out)
        } finally {
            out.delete()
        }
        prefs(context).edit().putString(TAG_KEY, version).apply()
        return "updated"
    }

    private fun updateFromGitHub(context: Context): String {
        val tag = try {
            val c = (URL("https://github.com/yt-dlp/yt-dlp/releases/latest").openConnection() as HttpURLConnection).apply {
                instanceFollowRedirects = false
                connectTimeout = 15_000
                readTimeout = 15_000
                setRequestProperty("User-Agent", "Shelf")
            }
            val location = c.getHeaderField("Location") ?: throw IOException("GitHub HTTP ${c.responseCode}")
            c.disconnect()
            location.substringAfterLast("/tag/").takeIf { it.isNotBlank() && it != location }
                ?: throw IOException("unexpected redirect: $location")
        } catch (e: UnknownHostException) {
            throw YoutubeDLException("Can't reach github.com (no internet, or GitHub is blocked on this network)")
        } catch (e: SocketTimeoutException) {
            throw YoutubeDLException("github.com timed out")
        }
        val current = prefs(context).getString(TAG_KEY, null)
        if (current == tag) return "upToDate"

        val tmp = File(context.cacheDir, "yt-dlp.download")
        try {
            val c = get("https://github.com/yt-dlp/yt-dlp/releases/download/$tag/yt-dlp")
            c.inputStream.use { input -> tmp.outputStream().use { input.copyTo(it, 64 * 1024) } }
            c.disconnect()
            // The release is a Python zip app (shebang line + zip), ~3 MB.
            if (tmp.length() < 1_000_000) throw IOException("download too small (${tmp.length()} bytes)")
            install(context, tmp)
        } catch (e: UnknownHostException) {
            throw YoutubeDLException("Can't reach GitHub's download server")
        } catch (e: IOException) {
            throw YoutubeDLException("Update failed: ${e.message}")
        } finally {
            tmp.delete()
        }
        prefs(context).edit().putString(TAG_KEY, tag).apply()
        return "updated"
    }

    private fun <T> run(result: MethodChannel.Result, block: () -> T) {
        pool.execute {
            try {
                val v = block()
                main.post { result.ok(v) }
            } catch (e: Cancelled) {
                main.post { result.fail("cancelled", null) }
            } catch (e: Throwable) {
                val message = (e as? YoutubeDLException)?.message ?: e.toString()
                main.post { result.fail("ytdlp", message) }
            }
        }
    }

    /** The largest finished file: not a .part, fragment or temp file. */
    private fun finishedFile(dir: File): File? =
        dir.listFiles()
            ?.filter { it.isFile && !it.name.endsWith(".part") && !it.name.endsWith(".ytdl") && !it.name.contains(".part-Frag") && !it.name.endsWith(".temp") }
            ?.maxByOrNull { it.length() }
}
