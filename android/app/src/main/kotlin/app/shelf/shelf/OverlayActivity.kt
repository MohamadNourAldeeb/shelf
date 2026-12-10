package app.shelf.shelf

import android.content.Context
import android.content.Intent
import com.github.dart_lang.jni.JniPlugin
import com.github.dart_lang.jni_flutter.JniFlutterPlugin
import com.tekartik.sqflite.SqflitePlugin
import io.flutter.embedding.android.FlutterActivityLaunchConfigs.BackgroundMode
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine

/**
 * The add sheet over whatever app the user is in (FR-2 share, FR-4 open
 * with, FR-5a tile, FR-5b bubble). Runs Dart's overlayMain() in its own
 * small engine with only the plugins it needs (no audio_service, so the
 * main app's player is untouched). The download itself runs in the main
 * engine, which this wakes through ShelfBridge.
 */
class OverlayActivity : FlutterFragmentActivity() {

    private var engine: FlutterEngine? = null

    override fun getDartEntrypointFunctionName(): String = "overlayMain"

    override fun getBackgroundMode(): BackgroundMode = BackgroundMode.transparent

    override fun provideFlutterEngine(context: Context): FlutterEngine =
        FlutterEngine(context.applicationContext, null, false).also {
            it.plugins.add(SqflitePlugin())
            it.plugins.add(JniPlugin())
            it.plugins.add(JniFlutterPlugin())
            engine = it
        }

    override fun onCreate(savedInstanceState: android.os.Bundle?) {
        CrashLog.install(this)
        super.onCreate(savedInstanceState)
        ShareShortcut.push(this)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        ShelfBridge.attachOverlay(flutterEngine, this)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        // One sheet at a time: a second share replaces the first. Close this
        // one and open a fresh one; recreate() could lay out the old view
        // after its engine was gone.
        setIntent(intent)
        finish()
        overridePendingTransition(0, 0)
        try {
            startActivity(Intent(intent).setClass(this, OverlayActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        } catch (_: Throwable) {
        }
    }

    override fun onDestroy() {
        try {
            ShelfBridge.detachOverlay(this)
        } catch (_: Throwable) {
        }
        super.onDestroy()
        // The host usually destroys the engine itself once its view is
        // detached (seen on Android 16). Destroying it here, in the same
        // pass, could leave a view laying out on a dead engine, so do it a
        // moment later and only as a safety net against leaking the engine.
        val e = engine
        engine = null
        android.os.Handler(android.os.Looper.getMainLooper()).postDelayed({
            try {
                e?.destroy()
            } catch (_: Throwable) {
            }
        }, 1500)
    }

    /** What opened the sheet: shared text or a link, and from where. */
    fun payload(): Map<String, String?> {
        val i = intent
        return when (i?.action) {
            Intent.ACTION_SEND -> mapOf("text" to i.getStringExtra(Intent.EXTRA_TEXT), "source" to "share")
            Intent.ACTION_VIEW -> mapOf("text" to i.dataString, "source" to "view")
            else -> mapOf("text" to i?.getStringExtra(EXTRA_LINK), "source" to (i?.getStringExtra(EXTRA_SOURCE) ?: "tile"))
        }
    }

    companion object {
        const val EXTRA_SOURCE = "source"

        const val EXTRA_LINK = "link"

        fun intent(context: Context, source: String, link: String? = null): Intent =
            Intent(context, OverlayActivity::class.java)
                .putExtra(EXTRA_SOURCE, source)
                .putExtra(EXTRA_LINK, link)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TASK)
    }
}
