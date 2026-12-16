package app.shelf.shelf

import android.app.Activity
import android.app.PendingIntent
import android.app.PictureInPictureParams
import android.app.RemoteAction
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.graphics.drawable.Icon
import android.util.Rational
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * Picture in picture for the video players (George, 0.4.6: the video keeps
 * playing in a small window when he leaves the app). Dart "arms" it while a
 * video is on screen; Android then enters on its own when Home is pressed
 * (auto-enter, Android 12+, which is minSdk). The small window has −10 s,
 * play/pause and +10 s; taps come back to Dart as "pipAction".
 */
class Pip(private val activity: Activity) {
    private var channel: MethodChannel? = null
    private var armed = false
    private var playing = true
    private var aspect = Rational(16, 9)
    private var registered = false

    private val receiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context, intent: Intent) {
            val a = intent.getStringExtra("a") ?: return
            channel?.safeInvoke("pipAction", a)
        }
    }

    fun attach(engine: FlutterEngine) {
        channel = MethodChannel(engine.dartExecutor.binaryMessenger, "app.shelf/pip").also {
            it.setMethodCallHandler { call, result ->
                try {
                    when (call.method) {
                        "set" -> {
                            armed = call.argument<Boolean>("armed") ?: false
                            playing = call.argument<Boolean>("playing") ?: true
                            val w = call.argument<Number>("w")?.toInt() ?: 16
                            val h = call.argument<Number>("h")?.toInt() ?: 9
                            if (w > 0 && h > 0) aspect = clamp(Rational(w, h))
                            activity.setPictureInPictureParams(params())
                            result.success(true)
                        }
                        "enter" -> result.success(
                            activity.packageManager.hasSystemFeature("android.software.picture_in_picture") &&
                                activity.enterPictureInPictureMode(params())
                        )
                        "isIn" -> result.success(activity.isInPictureInPictureMode)
                        else -> result.notImplemented()
                    }
                } catch (e: Throwable) {
                    // Some phones turn PiP off: never crash for it.
                    result.success(false)
                }
            }
        }
        if (!registered) {
            activity.registerReceiver(receiver, IntentFilter(ACTION), Context.RECEIVER_NOT_EXPORTED)
            registered = true
        }
    }

    fun onModeChanged(inPip: Boolean) {
        channel?.safeInvoke("pipChanged", inPip)
    }

    fun detach() {
        if (registered) {
            try { activity.unregisterReceiver(receiver) } catch (_: Throwable) {}
            registered = false
        }
        channel?.setMethodCallHandler(null)
        channel = null
    }

    private fun clamp(r: Rational): Rational {
        // Android refuses ratios outside 1:2.39 .. 2.39:1.
        val v = r.toFloat()
        return when {
            v > 2.39f -> Rational(239, 100)
            v < 1 / 2.39f -> Rational(100, 239)
            else -> r
        }
    }

    private fun action(id: Int, icon: Int, title: String, a: String): RemoteAction {
        val intent = Intent(ACTION).setPackage(activity.packageName).putExtra("a", a)
        val pi = PendingIntent.getBroadcast(
            activity, id, intent,
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
        return RemoteAction(Icon.createWithResource(activity, icon), title, title, pi)
    }

    private fun params(): PictureInPictureParams = PictureInPictureParams.Builder()
        .setAspectRatio(aspect)
        .setAutoEnterEnabled(armed)
        .setSeamlessResizeEnabled(true)
        .setActions(
            if (!armed) emptyList() else listOf(
                action(1, android.R.drawable.ic_media_rew, "−10", "back"),
                if (playing) action(2, android.R.drawable.ic_media_pause, "إيقاف مؤقت", "toggle")
                else action(2, android.R.drawable.ic_media_play, "تشغيل", "toggle"),
                action(3, android.R.drawable.ic_media_ff, "+10", "forward"),
            )
        )
        .build()

    companion object {
        const val ACTION = "app.shelf.PIP"
    }
}
