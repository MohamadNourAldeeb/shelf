package app.shelf.shelf

import android.content.Intent
import android.content.res.Configuration
import android.os.Bundle
import com.ryanheise.audioservice.AudioServiceFragmentActivity
import io.flutter.embedding.engine.FlutterEngine

/**
 * FlutterFragmentActivity is required by local_auth (app lock). The engine
 * comes from audio_service's cache so Dart keeps running (downloads and
 * playback) after the activity is gone.
 *
 * 0.4.1: AudioServiceFragmentActivity (a FlutterFragmentActivity) also says
 * the engine is NOT destroyed with the activity. Before, closing the app
 * destroyed it, and audio_service destroying it again when its service
 * stopped crashed ("FlutterJNI is not attached to native").
 */
class MainActivity : AudioServiceFragmentActivity() {

    /** Picture in picture for the video players (Pip.kt). */
    private val pip by lazy { Pip(this) }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        ShelfBridge.attach(flutterEngine, this)
        pip.attach(flutterEngine)
    }

    override fun onPictureInPictureModeChanged(isInPictureInPictureMode: Boolean, newConfig: Configuration) {
        super.onPictureInPictureModeChanged(isInPictureInPictureMode, newConfig)
        pip.onModeChanged(isInPictureInPictureMode)
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        ShareShortcut.push(this)
        if (savedInstanceState == null) handleIntent(intent, initial = true)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        handleIntent(intent, initial = false)
    }

    /** «أغاني على جهازك»: the answer to the music permission (DeviceMusic.kt). */
    @Deprecated("Activity result API is not used for this one permission")
    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        @Suppress("DEPRECATION")
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        DeviceMusic.onPermissionResult(requestCode, grantResults)
    }

    override fun onDestroy() {
        pip.detach()
        ShelfBridge.detachActivity(this)
        super.onDestroy()
    }

    /** Notification taps and launcher. Shares and open-with go to OverlayActivity. */
    private fun handleIntent(intent: Intent?, initial: Boolean) {
        val type = intent?.type ?: ""
        val text = when (intent?.action) {
            Intent.ACTION_SEND -> intent.getStringExtra(Intent.EXTRA_TEXT)
            // A finished download's notification: play it in رف's player.
            ACTION_PLAY -> "shelf-play:" + intent.getIntExtra("id", -1)
            // "Open with" رف from the gallery or a file manager.
            Intent.ACTION_VIEW -> if (type.startsWith("video/") || type.startsWith("audio/")) "shelf-file:$type|${intent.dataString}" else intent.dataString
            else -> null
        } ?: return
        ShelfBridge.onSharedText(text, initial)
    }

    companion object {
        const val ACTION_PLAY = "app.shelf.PLAY"
    }
}
