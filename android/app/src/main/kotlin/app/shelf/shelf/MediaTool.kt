package app.shelf.shelf

import android.content.Context
import android.graphics.Bitmap
import android.media.MediaExtractor
import android.media.MediaFormat
import android.media.MediaMetadataRetriever
import android.net.Uri
import android.os.Handler
import android.os.Looper
import android.provider.MediaStore
import com.yausername.ffmpeg.FFmpeg
import com.yausername.youtubedl_android.YoutubeDL
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.io.File
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.Executors

/**
 * "Convert and trim" (George, 0.4.6): runs the ffmpeg that youtubedl-android
 * already ships (libffmpeg.so in nativeLibraryDir, its libraries unpacked
 * under noBackupFilesDir), so the app grows by nothing. Its own channel
 * ("app.shelf/media") keeps it apart from ShelfBridge's methods.
 *
 * Dart builds the argument list; "{in}" in it stands for the input, which is
 * the MediaStore file's own path when the app can read it (Android 11+ lets
 * an app read the media it saved), else a temporary copy.
 */
object MediaTool {
    private const val CHANNEL = "app.shelf/media"
    private val pool = Executors.newCachedThreadPool()
    private val main = Handler(Looper.getMainLooper())
    private val running = ConcurrentHashMap<Int, Process>()
    private val cancelled = ConcurrentHashMap.newKeySet<Int>()
    private var channel: MethodChannel? = null
    @Volatile private var ready = false

    fun attach(messenger: BinaryMessenger, context: Context) {
        val app = context.applicationContext
        channel = MethodChannel(messenger, CHANNEL).also {
            it.setMethodCallHandler { call, result -> onCall(app, call, result) }
        }
    }

    @Synchronized
    private fun ensureInit(context: Context) {
        if (ready) return
        // Both are idempotent and shared with SiteEngine. Python's lib folder
        // holds libraries ffmpeg links against (as yt-dlp runs it).
        YoutubeDL.getInstance().init(context)
        FFmpeg.getInstance().init(context)
        ready = true
    }

    private fun onCall(context: Context, call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "available" -> result.success(File(context.applicationInfo.nativeLibraryDir, "libffmpeg.so").exists())
            "info" -> background(result) { info(context, Uri.parse(call.argument<String>("ref")!!)) }
            "frames" -> background(result) {
                frames(
                    context,
                    Uri.parse(call.argument<String>("ref")!!),
                    call.argument<List<Number>>("atMs")!!.map { it.toLong() },
                    call.argument<Int>("width") ?: 160,
                )
            }
            "run" -> background(result) {
                run(
                    context,
                    call.argument<Int>("id")!!,
                    call.argument<String>("ref")!!,
                    call.argument<List<String>>("args")!!,
                )
            }
            "cancel" -> {
                val id = call.argument<Int>("id")!!
                cancelled.add(id)
                running[id]?.destroy()
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }

    private fun background(result: MethodChannel.Result, work: () -> Any?) {
        pool.execute {
            try {
                val v = work()
                main.post { result.success(v) }
            } catch (e: Throwable) {
                main.post { result.error(if (e is Cancelled) "cancelled" else "failed", e.message ?: e.toString(), null) }
            }
        }
    }

    private class Cancelled : Exception("cancelled")

    /** Duration, picture size, codecs and the sound's bit rate, from the container. */
    private fun info(context: Context, uri: Uri): Map<String, Any?> {
        val ex = MediaExtractor()
        try {
            ex.setDataSource(context, uri, null)
            val out = HashMap<String, Any?>()
            var duration = -1L
            for (i in 0 until ex.trackCount) {
                val f = ex.getTrackFormat(i)
                val mime = f.getString(MediaFormat.KEY_MIME) ?: continue
                if (f.containsKey(MediaFormat.KEY_DURATION)) duration = maxOf(duration, f.getLong(MediaFormat.KEY_DURATION))
                if (mime.startsWith("video/") && !out.containsKey("videoCodec")) {
                    out["videoCodec"] = mime.removePrefix("video/")
                    if (f.containsKey(MediaFormat.KEY_WIDTH)) out["width"] = f.getInteger(MediaFormat.KEY_WIDTH)
                    if (f.containsKey(MediaFormat.KEY_HEIGHT)) out["height"] = f.getInteger(MediaFormat.KEY_HEIGHT)
                } else if (mime.startsWith("audio/") && !out.containsKey("audioCodec")) {
                    out["audioCodec"] = when (mime) {
                        MediaFormat.MIMETYPE_AUDIO_AAC -> "aac"
                        MediaFormat.MIMETYPE_AUDIO_OPUS -> "opus"
                        MediaFormat.MIMETYPE_AUDIO_VORBIS -> "vorbis"
                        MediaFormat.MIMETYPE_AUDIO_MPEG -> "mp3"
                        MediaFormat.MIMETYPE_AUDIO_FLAC -> "flac"
                        else -> mime.removePrefix("audio/")
                    }
                    if (f.containsKey(MediaFormat.KEY_BIT_RATE)) out["audioBitrate"] = f.getInteger(MediaFormat.KEY_BIT_RATE)
                }
            }
            if (duration > 0) out["durationMs"] = duration / 1000
            try {
                context.contentResolver.openAssetFileDescriptor(uri, "r")?.use { out["bytes"] = it.length }
            } catch (_: Throwable) {}
            return out
        } finally {
            ex.release()
        }
    }

    /** JPEG thumbnails for the trim filmstrip, nearest key frame to each time. */
    private fun frames(context: Context, uri: Uri, atMs: List<Long>, width: Int): List<ByteArray?> {
        val r = MediaMetadataRetriever()
        try {
            r.setDataSource(context, uri)
            val w = r.extractMetadata(MediaMetadataRetriever.METADATA_KEY_VIDEO_WIDTH)?.toIntOrNull() ?: 0
            val h = r.extractMetadata(MediaMetadataRetriever.METADATA_KEY_VIDEO_HEIGHT)?.toIntOrNull() ?: 0
            val rot = r.extractMetadata(MediaMetadataRetriever.METADATA_KEY_VIDEO_ROTATION)?.toIntOrNull() ?: 0
            val (vw, vh) = if (rot == 90 || rot == 270) h to w else w to h
            val th = if (vw > 0) maxOf(1, width * vh / vw) else width * 9 / 16
            return atMs.map { ms ->
                try {
                    val bmp = r.getScaledFrameAtTime(ms * 1000, MediaMetadataRetriever.OPTION_CLOSEST_SYNC, width, th)
                        ?: return@map null
                    val bytes = ByteArrayOutputStream()
                    bmp.compress(Bitmap.CompressFormat.JPEG, 70, bytes)
                    bmp.recycle()
                    bytes.toByteArray()
                } catch (_: Throwable) {
                    null
                }
            }
        } finally {
            r.release()
        }
    }

    /** A path ffmpeg can open for [ref], and whether it is a temporary copy. */
    private fun inputPath(context: Context, id: Int, ref: String): Pair<String, Boolean> {
        if (ref.startsWith("/")) return ref to false
        val uri = Uri.parse(ref)
        if (uri.scheme == "file") return uri.path!! to false
        try {
            context.contentResolver.query(uri, arrayOf(MediaStore.MediaColumns.DATA), null, null, null)?.use { c ->
                if (c.moveToFirst()) {
                    val path = c.getString(0)
                    if (path != null && File(path).canRead()) return path to false
                }
            }
        } catch (_: Throwable) {}
        val tmp = File(context.cacheDir, "media-in-$id")
        context.contentResolver.openInputStream(uri)!!.use { input ->
            tmp.outputStream().use { input.copyTo(it, 1 shl 20) }
        }
        return tmp.absolutePath to true
    }

    private fun run(context: Context, id: Int, ref: String, args: List<String>): Map<String, Any?> {
        cancelled.remove(id)
        ensureInit(context)
        val (input, temp) = inputPath(context, id, ref)
        var errLog: File? = null
        try {
            if (cancelled.contains(id)) throw Cancelled()
            val bin = File(context.applicationInfo.nativeLibraryDir, "libffmpeg.so")
            val packages = File(context.noBackupFilesDir, "youtubedl-android/packages")
            val pb = ProcessBuilder(listOf(bin.absolutePath) + args.map { if (it == "{in}") input else it })
            pb.environment()["LD_LIBRARY_PATH"] = listOf("python", "ffmpeg").joinToString(":") {
                File(packages, "$it/usr/lib").absolutePath
            }
            pb.environment()["TMPDIR"] = context.cacheDir.absolutePath
            // stderr goes to a file, not a reader thread: Android closes a
            // finished (or destroyed) process's pipes from its own thread,
            // which threw InterruptedIOException in that reader (0.5.2 log).
            val errFile = File(context.cacheDir, "media-err-$id.txt").also { it.delete() }
            errLog = errFile
            pb.redirectError(errFile)
            val proc = pb.start()
            running[id] = proc
            // stdout carries "-progress pipe:1": out_time_us=…
            var lastSent = 0L
            try {
                proc.inputStream.bufferedReader().forEachLine { line ->
                    if (line.startsWith("out_time_us=") || line.startsWith("out_time_ms=")) {
                        val us = line.substringAfter('=').toLongOrNull() ?: return@forEachLine
                        val now = System.currentTimeMillis()
                        if (now - lastSent > 250) {
                            lastSent = now
                            main.post { channel?.invokeMethod("progress", mapOf("id" to id, "us" to us)) }
                        }
                    }
                }
            } catch (_: java.io.IOException) {
                // Pipe closed under us (cancel or exit); the exit code decides.
            }
            val code = proc.waitFor()
            running.remove(id)
            if (cancelled.remove(id)) throw Cancelled()
            if (code != 0) {
                val tail = try { errFile.readText().takeLast(1500) } catch (_: Throwable) { "" }
                throw IllegalStateException("ffmpeg exit $code\n$tail")
            }
            return mapOf("code" to code)
        } finally {
            running.remove(id)
            if (temp) File(input).delete()
            errLog?.delete()
        }
    }
}
