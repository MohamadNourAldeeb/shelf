package app.shelf.shelf

import android.Manifest
import android.app.Activity
import android.content.ContentUris
import android.content.Context
import android.content.pm.PackageManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.MediaStore
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.Executors

/**
 * «أغاني على جهازك» (0.5.8): the songs already on the phone, read from
 * MediaStore and played by رف's own player. Nothing is copied. رف's own
 * downloads (Music/Shelf…) are left out: they are already in the Library.
 */
object DeviceMusic {
    private const val REQUEST = 41
    private val io = Executors.newSingleThreadExecutor()
    private val main = Handler(Looper.getMainLooper())
    private var pending: MethodChannel.Result? = null

    private val permission: String
        get() = if (Build.VERSION.SDK_INT >= 33) Manifest.permission.READ_MEDIA_AUDIO
        else Manifest.permission.READ_EXTERNAL_STORAGE

    fun allowed(context: Context) =
        ContextCompat.checkSelfPermission(context, permission) == PackageManager.PERMISSION_GRANTED

    /** Asks once; the answer comes back through [onPermissionResult]. */
    fun request(act: Activity?, context: Context, result: MethodChannel.Result) {
        if (allowed(context)) { result.ok(true); return }
        if (act == null) { result.ok(false); return }
        pending?.ok(false)
        pending = result
        ActivityCompat.requestPermissions(act, arrayOf(permission), REQUEST)
    }

    fun onPermissionResult(requestCode: Int, grants: IntArray) {
        if (requestCode != REQUEST) return
        val r = pending ?: return
        pending = null
        r.ok(grants.isNotEmpty() && grants[0] == PackageManager.PERMISSION_GRANTED)
    }

    fun songs(context: Context, result: MethodChannel.Result) {
        io.execute {
            try {
                val list = query(context)
                main.post { result.ok(list) }
            } catch (e: Throwable) {
                main.post { result.fail("failed", e.message ?: e.toString()) }
            }
        }
    }

    private fun query(context: Context): List<Map<String, Any?>> {
        if (!allowed(context)) return emptyList()
        val uri = MediaStore.Audio.Media.EXTERNAL_CONTENT_URI
        val pathCol = if (Build.VERSION.SDK_INT >= 29) MediaStore.Audio.Media.RELATIVE_PATH
        else @Suppress("DEPRECATION") MediaStore.Audio.Media.DATA
        val cols = arrayOf(
            MediaStore.Audio.Media._ID,
            MediaStore.Audio.Media.TITLE,
            MediaStore.Audio.Media.ARTIST,
            MediaStore.Audio.Media.ALBUM,
            MediaStore.Audio.Media.DURATION,
            MediaStore.Audio.Media.SIZE,
            MediaStore.Audio.Media.MIME_TYPE,
            pathCol,
        )
        // Ringtones, alarms and notification sounds are not songs.
        val where = "${MediaStore.Audio.Media.IS_RINGTONE} = 0 AND " +
            "${MediaStore.Audio.Media.IS_ALARM} = 0 AND " +
            "${MediaStore.Audio.Media.IS_NOTIFICATION} = 0"
        val out = ArrayList<Map<String, Any?>>()
        context.contentResolver.query(uri, cols, where, null, "${MediaStore.Audio.Media.TITLE} COLLATE NOCASE")?.use { c ->
            val iId = c.getColumnIndexOrThrow(MediaStore.Audio.Media._ID)
            val iTitle = c.getColumnIndexOrThrow(MediaStore.Audio.Media.TITLE)
            val iArtist = c.getColumnIndexOrThrow(MediaStore.Audio.Media.ARTIST)
            val iAlbum = c.getColumnIndexOrThrow(MediaStore.Audio.Media.ALBUM)
            val iDur = c.getColumnIndexOrThrow(MediaStore.Audio.Media.DURATION)
            val iSize = c.getColumnIndexOrThrow(MediaStore.Audio.Media.SIZE)
            val iMime = c.getColumnIndexOrThrow(MediaStore.Audio.Media.MIME_TYPE)
            val iPath = c.getColumnIndexOrThrow(pathCol)
            while (c.moveToNext() && out.size < 5000) {
                val path = (c.getString(iPath) ?: "").replace('\\', '/')
                val dir = if (Build.VERSION.SDK_INT >= 29) path.trimEnd('/') else path.substringBeforeLast('/', "")
                // رف's own files: Music/Shelf, Music/Shelf/<playlist>…
                if (dir.split('/').any { it.equals("Shelf", ignoreCase = true) }) continue
                val dur = c.getLong(iDur)
                // Very short clips are usually sounds, not songs.
                if (dur in 1 until 10_000) continue
                val id = c.getLong(iId)
                out.add(mapOf(
                    "uri" to ContentUris.withAppendedId(uri, id).toString(),
                    "title" to c.getString(iTitle),
                    "artist" to c.getString(iArtist),
                    "album" to c.getString(iAlbum),
                    "duration" to if (dur > 0) dur else null,
                    "size" to c.getLong(iSize),
                    "mime" to c.getString(iMime),
                    "folder" to dir.substringAfterLast('/').ifBlank { null },
                ))
            }
        }
        return out
    }
}
