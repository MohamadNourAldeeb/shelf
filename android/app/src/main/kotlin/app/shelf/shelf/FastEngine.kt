package app.shelf.shelf

import android.media.MediaCodec
import android.media.MediaExtractor
import android.media.MediaFormat
import android.media.MediaMuxer
import java.io.File
import java.io.IOException
import java.io.RandomAccessFile
import java.net.HttpURLConnection
import java.net.URL
import java.nio.ByteBuffer
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.Executors
import java.util.concurrent.TimeUnit
import java.util.concurrent.atomic.AtomicBoolean
import java.util.concurrent.atomic.AtomicInteger
import java.util.concurrent.atomic.AtomicLong
import java.util.concurrent.atomic.AtomicReference
import org.json.JSONArray
import org.json.JSONObject
import org.schabi.newpipe.extractor.NewPipe
import org.schabi.newpipe.extractor.downloader.Downloader
import org.schabi.newpipe.extractor.downloader.Request
import org.schabi.newpipe.extractor.downloader.Response
import org.schabi.newpipe.extractor.exceptions.ReCaptchaException
import org.schabi.newpipe.extractor.stream.AudioTrackType
import org.schabi.newpipe.extractor.stream.DeliveryMethod
import org.schabi.newpipe.extractor.stream.StreamInfo

/**
 * The fast path for YouTube (C25): NewPipeExtractor resolves the page in
 * Kotlin (no Python start-up), then the streams are fetched here over
 * several connections with small ranged requests, and video + audio are
 * joined with Android's own MediaMuxer (no re-encoding, no ffmpeg run).
 *
 * It answers in the same JSON shape as `yt-dlp -J`, so the Dart side does
 * not know which engine ran. Anything it cannot do (other sites, VP9/AV1
 * only heights, an error of any kind) falls back to yt-dlp in SiteEngine.
 */
object FastEngine {
    private const val UA = "Mozilla/5.0 (Windows NT 10.0; Win64; x64; rv:140.0) Gecko/20100101 Firefox/140.0"
    private const val CHUNK = 4L * 1024 * 1024 // small ranges keep YouTube at full speed
    private const val WORKERS = 4
    const val MARK = "_shelf_fast"

    @Volatile private var ready = false
    private val cancels = ConcurrentHashMap<Int, AtomicBoolean>()

    class Cancelled : Exception()

    fun supports(url: String): Boolean {
        val host = try { URL(url).host.lowercase() } catch (_: Exception) { return false }
        return host == "youtu.be" || host == "youtube.com" || host.endsWith(".youtube.com") ||
            host == "youtube-nocookie.com" || host.endsWith(".youtube-nocookie.com")
    }

    @Synchronized
    private fun ensureInit() {
        if (ready) return
        NewPipe.init(Http())
        ready = true
    }

    /** NewPipe's network access, over the platform HTTP stack. */
    private class Http : Downloader() {
        override fun execute(request: Request): Response {
            val c = URL(request.url()).openConnection() as HttpURLConnection
            c.connectTimeout = 15_000
            c.readTimeout = 30_000
            c.instanceFollowRedirects = true
            c.requestMethod = request.httpMethod()
            c.setRequestProperty("User-Agent", UA)
            for ((name, values) in request.headers()) {
                var first = true
                for (v in values) {
                    if (first) c.setRequestProperty(name, v) else c.addRequestProperty(name, v)
                    first = false
                }
            }
            val data = request.dataToSend()
            if (data != null) {
                c.doOutput = true
                c.outputStream.use { it.write(data) }
            }
            try {
                val code = c.responseCode
                if (code == 429) throw ReCaptchaException("reCaptcha challenge requested", request.url())
                val stream = if (code >= 400) c.errorStream else c.inputStream
                val body = stream?.use { it.readBytes().toString(Charsets.UTF_8) } ?: ""
                val headers = HashMap<String, List<String>>()
                for ((k, v) in c.headerFields) if (k != null) headers[k] = v
                return Response(code, c.responseMessage ?: "", headers, body, c.url.toString())
            } finally {
                c.disconnect()
            }
        }
    }

    /** Resolves [url]; returns JSON shaped like `yt-dlp -J`. Throws on any problem. */
    fun info(url: String): String {
        ensureInit()
        val info = StreamInfo.getInfo(url)
        val formats = JSONArray()
        fun progressive(s: org.schabi.newpipe.extractor.stream.Stream) =
            s.isUrl && s.deliveryMethod == DeliveryMethod.PROGRESSIVE_HTTP && s.content.startsWith("http")

        for (a in info.audioStreams) {
            if (!progressive(a)) continue
            val ext = a.format?.suffix ?: continue
            val kbps = (if (a.averageBitrate > 0) a.averageBitrate else a.bitrate / 1000).coerceAtLeast(0)
            formats.put(JSONObject().apply {
                put("format_id", a.itag.toString())
                put("url", a.content)
                put("ext", if (ext == "weba") "webm" else ext)
                put("vcodec", "none")
                put("acodec", a.codec ?: ext)
                put("abr", kbps)
                put("tbr", kbps)
                // Videos with several sound tracks (YouTube's auto-dubbing):
                // mark the original so it wins over a dubbed one. Same scale
                // as yt-dlp's language_preference.
                put("language_preference", when (a.audioTrackType) {
                    AudioTrackType.ORIGINAL -> 10
                    null -> 5
                    AudioTrackType.DESCRIPTIVE -> -10
                    else -> -1
                })
                a.audioLocale?.toLanguageTag()?.let { put("language", it) }
            })
        }
        for ((list, muxed) in listOf(info.videoOnlyStreams to false, info.videoStreams to true)) {
            for (v in list) {
                if (!progressive(v)) continue
                val ext = v.format?.suffix ?: continue
                val height = if (v.height > 0) v.height else v.getResolution().substringBefore('p').toIntOrNull() ?: continue
                formats.put(JSONObject().apply {
                    put("format_id", v.itag.toString())
                    put("url", v.content)
                    put("ext", ext)
                    put("height", height)
                    if (v.fps > 0) put("fps", v.fps)
                    put("vcodec", v.codec ?: ext)
                    put("acodec", if (muxed) "mp4a" else "none")
                    if (v.bitrate > 0) put("tbr", v.bitrate / 1000)
                })
            }
        }
        if (formats.length() == 0) throw IOException("NewPipe: no direct streams")
        return JSONObject().apply {
            put(MARK, true)
            put("id", info.id)
            put("title", info.name)
            put("duration", info.duration)
            put("uploader", info.uploaderName ?: "")
            // «تنزيل فيديوهات القناة» from the player (0.5.7).
            info.uploaderUrl?.let { put("channel_url", it) }
            put("webpage_url", url)
            put("thumbnail", "https://i.ytimg.com/vi/${info.id}/hqdefault.jpg")
            put("extractor", "youtube")
            put("extractor_key", "Youtube")
            put("formats", formats)
            // «استمع» suggestions and autoplay (0.4.2): YouTube's own
            // related videos, in the search answer's shape.
            val related = JSONArray()
            try {
                for (item in info.relatedItems) {
                    val e = entryOf(item) ?: continue
                    if (e.optString("id") == info.id) continue
                    related.put(e)
                    if (related.length() >= 20) break
                }
            } catch (_: Throwable) {}
            put("shelf_related", related)
        }.toString()
    }

    /** One search/related row: {id,title,channel,duration,url}, or null. */
    private fun entryOf(item: Any?): JSONObject? {
        if (item !is org.schabi.newpipe.extractor.stream.StreamInfoItem) return null
        val url = item.url ?: return null
        val id = Regex("[?&]v=([\\w-]{11})").find(url)?.groupValues?.get(1)
            ?: Regex("youtu\\.be/([\\w-]{11})").find(url)?.groupValues?.get(1)
            ?: Regex("/shorts/([\\w-]{11})").find(url)?.groupValues?.get(1)
            ?: return null
        return JSONObject().apply {
            put("id", id)
            put("title", item.name ?: "")
            put("channel", item.uploaderName ?: "")
            put("duration", item.duration)
            put("url", "https://www.youtube.com/watch?v=$id")
            // «شاهد من يوتيوب» shows views and age under each result.
            if (item.viewCount >= 0) put("view_count", item.viewCount)
            try {
                item.uploadDate?.offsetDateTime()?.toEpochSecond()?.let { put("timestamp", it) }
            } catch (_: Throwable) {}
        }
    }

    /**
     * YouTube search for the Listen tab: up to 20 videos, as
     * `{"shelf_search":[{id,title,channel,duration,url}]}`.
     */
    fun search(query: String): String {
        ensureInit()
        val service = org.schabi.newpipe.extractor.ServiceList.YouTube
        val handler = service.searchQHFactory.fromQuery(query, listOf("videos"), "")
        val info = org.schabi.newpipe.extractor.search.SearchInfo.getInfo(service, handler)
        val out = JSONArray()
        for (item in info.relatedItems) {
            out.put(entryOf(item) ?: continue)
            if (out.length() >= 20) break
        }
        if (out.length() == 0) throw IOException("NewPipe: no results")
        return JSONObject().apply {
            put("shelf_search", out)
            pageToJson(info.nextPage)?.let { put("shelf_next", it) }
        }.toString()
    }

    /**
     * Playlists or channels for «تنزيل قائمة أو قناة» (0.5.7), as
     * `{"entries":[{_type,title,url,channel,playlist_count,channel_follower_count,thumbnail}]}`,
     * the shape yt-dlp gives for a search page.
     */
    fun searchLists(query: String, channels: Boolean): String {
        ensureInit()
        val service = org.schabi.newpipe.extractor.ServiceList.YouTube
        val filter = if (channels) "channels" else "playlists"
        val handler = service.searchQHFactory.fromQuery(query, listOf(filter), "")
        val info = org.schabi.newpipe.extractor.search.SearchInfo.getInfo(service, handler)
        val out = JSONArray()
        for (item in info.relatedItems) {
            val e = JSONObject()
            when (item) {
                is org.schabi.newpipe.extractor.playlist.PlaylistInfoItem -> {
                    e.put("_type", "playlist")
                    e.put("channel", item.uploaderName ?: "")
                    if (item.streamCount >= 0) e.put("playlist_count", item.streamCount)
                }
                is org.schabi.newpipe.extractor.channel.ChannelInfoItem -> {
                    e.put("_type", "channel")
                    if (item.subscriberCount >= 0) e.put("channel_follower_count", item.subscriberCount)
                    if (item.streamCount >= 0) e.put("playlist_count", item.streamCount)
                }
                else -> continue
            }
            e.put("title", item.name ?: "")
            e.put("url", item.url ?: continue)
            try {
                item.thumbnails.maxByOrNull { it.width }?.url?.let {
                    e.put("thumbnail", if (it.startsWith("//")) "https:$it" else it)
                }
            } catch (_: Throwable) {}
            out.put(e)
            if (out.length() >= 20) break
        }
        if (out.length() == 0) throw IOException("NewPipe: no results")
        return JSONObject().put("entries", out).toString()
    }

    /** The next 20 or so for the Listen tab's endless list (0.4.5). */
    fun searchMore(query: String, next: String): String {
        ensureInit()
        val service = org.schabi.newpipe.extractor.ServiceList.YouTube
        val handler = service.searchQHFactory.fromQuery(query, listOf("videos"), "")
        val page = pageFromJson(next) ?: throw IOException("NewPipe: bad page")
        val more = org.schabi.newpipe.extractor.search.SearchInfo.getMoreItems(service, handler, page)
        val out = JSONArray()
        for (item in more.items) out.put(entryOf(item) ?: continue)
        return JSONObject().apply {
            put("shelf_search", out)
            pageToJson(more.nextPage)?.let { put("shelf_next", it) }
        }.toString()
    }

    private fun pageToJson(page: org.schabi.newpipe.extractor.Page?): String? {
        if (page == null) return null
        if (page.url == null && page.id == null && page.body == null) return null
        return JSONObject().apply {
            page.url?.let { put("url", it) }
            page.id?.let { put("id", it) }
            page.ids?.let { put("ids", JSONArray(it)) }
            page.cookies?.let { put("cookies", JSONObject(it as Map<*, *>)) }
            page.body?.let { put("body", android.util.Base64.encodeToString(it, android.util.Base64.NO_WRAP)) }
        }.toString()
    }

    private fun pageFromJson(text: String): org.schabi.newpipe.extractor.Page? = try {
        val j = JSONObject(text)
        val ids = j.optJSONArray("ids")?.let { a -> List(a.length()) { a.getString(it) } }
        val cookies = j.optJSONObject("cookies")?.let { o ->
            o.keys().asSequence().associateWith { o.getString(it) }
        }
        val body = if (j.has("body")) android.util.Base64.decode(j.getString("body"), android.util.Base64.NO_WRAP) else null
        org.schabi.newpipe.extractor.Page(
            if (j.has("url")) j.getString("url") else null,
            if (j.has("id")) j.getString("id") else null,
            ids,
            cookies,
            body,
        )
    } catch (_: Throwable) {
        null
    }

    fun isFast(json: String) = json.contains("\"$MARK\"")

    fun cancel(id: Int) {
        cancels[id]?.set(true)
    }

    private class Pick(val video: JSONObject?, val audio: JSONObject?)

    /**
     * Applies our own yt-dlp selectors (see parseSiteInfo in Dart) to the
     * fast answer. Returns null when the wanted quality needs a codec that
     * MediaMuxer can't put in MP4; yt-dlp takes over then.
     */
    private fun pick(info: JSONObject, format: String): Pick? {
        val all = info.getJSONArray("formats")
        val list = (0 until all.length()).map { all.getJSONObject(it) }
        fun isVideo(f: JSONObject) = f.optString("vcodec", "none") != "none"
        fun isAudio(f: JSONObject) = f.optString("acodec", "none") != "none"
        val audio = list.filter { isAudio(it) && !isVideo(it) && it.optString("ext") == "m4a" }
            .maxWithOrNull(compareBy({ it.optInt("language_preference", 0) }, { it.optInt("abr") }))
        val selector = format.removePrefix("x:")
        if (format.startsWith("x:") || selector.startsWith("ba")) {
            return audio?.let { Pick(null, it) }
        }
        val wanted = Regex("height<=(\\d+)").find(selector)?.groupValues?.get(1)?.toInt()
        fun fits(f: JSONObject) = wanted == null || f.optInt("height") <= wanted
        val avc = list.filter { isVideo(it) && !isAudio(it) && it.optString("ext") == "mp4" && it.optString("vcodec").startsWith("avc") && fits(it) }
            .maxWithOrNull(compareBy({ it.optInt("height") }, { it.optInt("fps") }, { it.optInt("tbr") }))
        val muxed = list.filter { isVideo(it) && isAudio(it) && it.optString("ext") == "mp4" && fits(it) }.maxByOrNull { it.optInt("height") }
        // The tallest video of any codec within the limit: if H.264 can't
        // reach the same step, the user asked for more than we can mux.
        val tallest = list.filter { isVideo(it) && fits(it) }.maxOfOrNull { it.optInt("height") } ?: return null
        val best = listOfNotNull(avc, muxed).maxByOrNull { it.optInt("height") } ?: return null
        if (best.optInt("height") < tallest * 0.75) return null
        return if (avc != null && best === avc && audio != null && (muxed == null || avc.optInt("height") > muxed.optInt("height"))) Pick(avc, audio)
        else if (muxed != null) Pick(muxed, null)
        else null
    }

    /**
     * Downloads what [format] asks for into [dir] and returns the finished
     * file, or null when this engine should not handle it. [progress] gets
     * 0..100.
     */
    fun download(id: Int, info: JSONObject, format: String, dir: File, progress: (Double, Long) -> Unit): File? {
        val pick = pick(info, format) ?: return null
        val cancel = AtomicBoolean(false)
        cancels[id] = cancel
        try {
            val name = info.optString("id", "media").replace(Regex("[^A-Za-z0-9_-]"), "_")
            val parts = listOfNotNull(pick.video?.let { it to File(dir, "fast-v.part") }, pick.audio?.let { it to File(dir, "fast-a.part") })
            val sizes = parts.map { (f, _) -> probe(f.getString("url")) }
            val total = sizes.sum()
            val done = AtomicLong(0)
            val started = System.nanoTime()
            var lastTick = 0L
            val tick = {
                val now = System.nanoTime()
                // At most 4 updates a second.
                if (now - lastTick > 250_000_000L) {
                    lastTick = now
                    val d = done.get()
                    val secs = (now - started) / 1e9
                    val eta = if (d > 0 && secs > 1) ((total - d) / (d / secs)).toLong() else 0L
                    progress((d * 98.0 / total).coerceIn(0.0, 98.0), eta)
                }
            }
            for ((i, p) in parts.withIndex()) fetch(p.first.getString("url"), p.second, sizes[i], done, cancel, tick)
            if (cancel.get()) throw Cancelled()

            val out: File
            if (pick.video != null && pick.audio != null) {
                progress(99.0, 0)
                out = File(dir, "$name.mp4")
                val tmp = File(dir, "$name.mp4.temp")
                try {
                    mux(parts[0].second, parts[1].second, tmp, cancel)
                } catch (e: Exception) {
                    tmp.delete()
                    throw e
                }
                if (!tmp.renameTo(out)) throw IOException("could not finish the file")
            } else {
                val ext = if (pick.audio != null) "m4a" else "mp4"
                out = File(dir, "$name.$ext")
                if (!parts[0].second.renameTo(out)) throw IOException("could not finish the file")
            }
            for ((_, f) in parts) {
                f.delete()
                File(f.path + ".temp").delete()
            }
            progress(100.0, 0)
            return out
        } finally {
            cancels.remove(id, cancel)
        }
    }

    private fun open(url: String, range: String): HttpURLConnection =
        (URL(url).openConnection() as HttpURLConnection).apply {
            connectTimeout = 15_000
            readTimeout = 30_000
            setRequestProperty("User-Agent", UA)
            setRequestProperty("Range", range)
        }

    /** Total size, from a one-byte ranged request. */
    private fun probe(url: String): Long {
        val c = open(url, "bytes=0-0")
        try {
            val code = c.responseCode
            if (code != 206 && code != 200) throw IOException("HTTP $code from the stream server")
            val total = c.getHeaderField("Content-Range")?.substringAfterLast('/')?.toLongOrNull()
                ?: c.contentLengthLong.takeIf { code == 200 && it > 0 }
            return total?.takeIf { it > 0 } ?: throw IOException("stream size unknown")
        } finally {
            c.disconnect()
        }
    }

    /**
     * Ranged, parallel download with resume: finished chunks are listed in
     * `<file>.temp`, so pause/resume and app restarts continue from there.
     */
    private fun fetch(url: String, file: File, size: Long, done: AtomicLong, cancel: AtomicBoolean, tick: () -> Unit) {
        val count = ((size + CHUNK - 1) / CHUNK).toInt()
        val state = File(file.path + ".temp")
        val finished = ConcurrentHashMap.newKeySet<Int>()
        if (file.exists() && file.length() == size && state.exists()) {
            // Only whole lines: a crash can cut the last one ("12" of "123"),
            // which would mark the wrong chunk as finished.
            val text = state.readText()
            val saved = text.substring(0, text.lastIndexOf('\n') + 1).split('\n').filter { it.isNotEmpty() }
            if (saved.firstOrNull() == size.toString()) saved.drop(1).mapNotNullTo(finished) { it.toIntOrNull()?.takeIf { n -> n in 0 until count } }
        }
        if (finished.isEmpty()) {
            RandomAccessFile(file, "rw").use { it.setLength(size) }
            state.writeText("$size\n")
        }
        fun length(i: Int) = if (i == count - 1) size - CHUNK * i else CHUNK
        done.addAndGet(finished.sumOf { length(it) })

        val next = AtomicInteger(0)
        val error = AtomicReference<Throwable?>(null)
        val pool = Executors.newFixedThreadPool(WORKERS)
        repeat(WORKERS) {
            pool.execute {
                val buffer = ByteArray(64 * 1024)
                try {
                    RandomAccessFile(file, "rw").use { raf ->
                        while (error.get() == null && !cancel.get()) {
                            val i = next.getAndIncrement()
                            if (i >= count) break
                            if (i in finished) continue
                            val start = CHUNK * i
                            val len = length(i)
                            var attempt = 0
                            while (true) {
                                var got = 0L
                                try {
                                    val c = open(url, "bytes=$start-${start + len - 1}")
                                    try {
                                        val code = c.responseCode
                                        if (code != 206) throw IOException("HTTP $code from the stream server")
                                        c.inputStream.use { input ->
                                            raf.seek(start)
                                            while (got < len) {
                                                if (cancel.get()) throw Cancelled()
                                                val n = input.read(buffer, 0, minOf(buffer.size.toLong(), len - got).toInt())
                                                if (n < 0) break
                                                raf.write(buffer, 0, n)
                                                got += n
                                                done.addAndGet(n.toLong())
                                                tick()
                                            }
                                        }
                                    } finally {
                                        c.disconnect()
                                    }
                                    if (got != len) throw IOException("stream ended early")
                                    break
                                } catch (e: Cancelled) {
                                    throw e
                                } catch (e: IOException) {
                                    done.addAndGet(-got)
                                    // 403/404: the link expired or was refused; retrying won't help.
                                    val fatal = e.message?.let { it.startsWith("HTTP 403") || it.startsWith("HTTP 404") || it.startsWith("HTTP 410") } ?: false
                                    if (fatal || ++attempt >= 4) throw e
                                    Thread.sleep(500L * attempt)
                                }
                            }
                            // Force the chunk to storage before listing it as
                            // finished: after a power cut or reboot the list
                            // must never name bytes that only reached the cache.
                            raf.fd.sync()
                            finished.add(i)
                            synchronized(state) { state.appendText("$i\n") }
                        }
                    }
                } catch (e: Throwable) {
                    error.compareAndSet(null, e)
                }
            }
        }
        pool.shutdown()
        while (!pool.awaitTermination(1, TimeUnit.SECONDS)) { /* workers stop on cancel or error */ }
        if (cancel.get()) throw Cancelled()
        error.get()?.let { throw it }
        if (finished.size != count) throw IOException("download incomplete")
    }

    /** Joins an H.264 MP4 and an AAC M4A into one MP4 without re-encoding. */
    private fun mux(video: File, audio: File, out: File, cancel: AtomicBoolean) {
        val extractors = listOf(video to "video/", audio to "audio/").map { (file, kind) ->
            val ex = MediaExtractor()
            ex.setDataSource(file.absolutePath)
            val track = (0 until ex.trackCount).firstOrNull { ex.getTrackFormat(it).getString(MediaFormat.KEY_MIME)?.startsWith(kind) == true }
                ?: throw IOException("no ${kind.trimEnd('/')} track")
            ex.selectTrack(track)
            ex to ex.getTrackFormat(track)
        }
        val muxer = MediaMuxer(out.absolutePath, MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4)
        try {
            val tracks = extractors.map { muxer.addTrack(it.second) }
            val max = extractors.maxOf { (_, f) -> if (f.containsKey(MediaFormat.KEY_MAX_INPUT_SIZE)) f.getInteger(MediaFormat.KEY_MAX_INPUT_SIZE) else 0 }
            val buffer = ByteBuffer.allocate(maxOf(max, 4 * 1024 * 1024))
            val info = MediaCodec.BufferInfo()
            muxer.start()
            val ended = BooleanArray(extractors.size)
            var n = 0
            // Interleave by time, so the file seeks and streams well.
            while (ended.any { !it }) {
                if (++n % 512 == 0 && cancel.get()) throw Cancelled()
                var i = -1
                var best = Long.MAX_VALUE
                for (k in extractors.indices) {
                    if (ended[k]) continue
                    val t = extractors[k].first.sampleTime
                    if (t < 0) { ended[k] = true; continue }
                    if (t < best) { best = t; i = k }
                }
                if (i < 0) break
                val ex = extractors[i].first
                val size = ex.readSampleData(buffer, 0)
                if (size < 0) { ended[i] = true; continue }
                info.set(0, size, ex.sampleTime, if (ex.sampleFlags and MediaExtractor.SAMPLE_FLAG_SYNC != 0) MediaCodec.BUFFER_FLAG_KEY_FRAME else 0)
                muxer.writeSampleData(tracks[i], buffer, info)
                ex.advance()
            }
            muxer.stop()
        } finally {
            try { muxer.release() } catch (_: Throwable) {}
            extractors.forEach { it.first.release() }
        }
    }
}
