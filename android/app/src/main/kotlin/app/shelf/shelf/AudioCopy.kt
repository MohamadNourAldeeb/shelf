package app.shelf.shelf

import android.content.Context
import android.media.MediaCodec
import android.media.MediaExtractor
import android.media.MediaFormat
import android.media.MediaMuxer
import android.net.Uri
import java.io.File
import java.nio.ByteBuffer

/**
 * "Convert to audio" (George, 0.4.0): copies the audio track of a video in
 * the library into a new file, without re-encoding, with Android's own
 * MediaExtractor and MediaMuxer. AAC goes into .m4a, Opus into .ogg and
 * Vorbis into .webm.
 */
object AudioCopy {
    /** Returns the extension written ("m4a", "ogg" or "webm"). */
    fun extract(context: Context, source: Uri, outBase: String): Map<String, Any> {
        val ex = MediaExtractor()
        try {
            ex.setDataSource(context, source, null)
            val track = (0 until ex.trackCount).firstOrNull {
                ex.getTrackFormat(it).getString(MediaFormat.KEY_MIME)?.startsWith("audio/") == true
            } ?: throw IllegalStateException("no audio track")
            val format = ex.getTrackFormat(track)
            val mime = format.getString(MediaFormat.KEY_MIME)!!
            val (container, ext) = when (mime) {
                MediaFormat.MIMETYPE_AUDIO_AAC -> MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4 to "m4a"
                MediaFormat.MIMETYPE_AUDIO_OPUS -> MediaMuxer.OutputFormat.MUXER_OUTPUT_OGG to "ogg"
                MediaFormat.MIMETYPE_AUDIO_VORBIS -> MediaMuxer.OutputFormat.MUXER_OUTPUT_WEBM to "webm"
                else -> throw IllegalStateException("unsupported audio: $mime")
            }
            val out = File("$outBase.$ext")
            out.delete()
            ex.selectTrack(track)
            val muxer = MediaMuxer(out.absolutePath, container)
            try {
                val dst = muxer.addTrack(format)
                muxer.start()
                val size = if (format.containsKey(MediaFormat.KEY_MAX_INPUT_SIZE)) format.getInteger(MediaFormat.KEY_MAX_INPUT_SIZE) else 1 shl 20
                val buf = ByteBuffer.allocate(maxOf(size, 256 * 1024))
                val info = MediaCodec.BufferInfo()
                while (true) {
                    val n = ex.readSampleData(buf, 0)
                    if (n < 0) break
                    info.set(0, n, ex.sampleTime, if (ex.sampleFlags and MediaExtractor.SAMPLE_FLAG_SYNC != 0) MediaCodec.BUFFER_FLAG_KEY_FRAME else 0)
                    muxer.writeSampleData(dst, buf, info)
                    ex.advance()
                }
                muxer.stop()
            } finally {
                muxer.release()
            }
            val durationMs = if (format.containsKey(MediaFormat.KEY_DURATION)) format.getLong(MediaFormat.KEY_DURATION) / 1000 else -1L
            return mapOf("path" to out.absolutePath, "ext" to ext, "bytes" to out.length(), "durationMs" to durationMs)
        } finally {
            ex.release()
        }
    }
}
