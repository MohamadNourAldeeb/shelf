package app.shelf.shelf

import android.content.Context
import android.content.Intent
import android.os.Bundle
import com.ryanheise.audioservice.AudioServicePlugin
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine

/**
 * FlutterFragmentActivity is required by local_auth (app lock). The engine
 * comes from audio_service's cache so Dart keeps running (downloads and
 * playback) after the activity is gone.
 */
class MainActivity : FlutterFragmentActivity() {

    override fun provideFlutterEngine(context: Context): FlutterEngine =
        AudioServicePlugin.getFlutterEngine(context)

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        ShelfBridge.attach(flutterEngine, this)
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

    override fun onDestroy() {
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
