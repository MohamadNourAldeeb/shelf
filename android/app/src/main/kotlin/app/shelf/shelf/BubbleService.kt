package app.shelf.shelf

import android.annotation.SuppressLint
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.PixelFormat
import android.graphics.RectF
import android.os.Build
import android.os.IBinder
import android.provider.Settings
import android.view.Gravity
import android.view.MotionEvent
import android.view.View
import android.view.WindowManager
import androidx.core.app.NotificationCompat
import androidx.core.app.ServiceCompat
import androidx.core.content.ContextCompat
import kotlin.math.abs
import kotlin.math.max
import kotlin.math.min

/**
 * FR-5b: a floating round button over other apps. Tap opens the add sheet;
 * drag to move (it snaps to the nearest edge). Shows a progress ring while
 * downloads run and a red dot after a failure. Off by default; needs the
 * "display over other apps" permission.
 */
class BubbleService : Service() {

    private var view: BubbleView? = null
    private lateinit var wm: WindowManager
    private lateinit var params: WindowManager.LayoutParams

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        instance = this
        wm = getSystemService(WindowManager::class.java)
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val type = if (Build.VERSION.SDK_INT >= 34) ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE else 0
        ServiceCompat.startForeground(this, NOTIFICATION_ID, notification(), type)
        if (view == null) {
            if (!Settings.canDrawOverlays(this)) { stopSelf(); return START_NOT_STICKY }
            addView()
        }
        return START_STICKY
    }

    override fun onDestroy() {
        view?.let { wm.removeView(it) }
        view = null
        instance = null
        super.onDestroy()
    }

    private fun notification(): Notification {
        val nm = getSystemService(NotificationManager::class.java)
        if (nm.getNotificationChannel(CHANNEL) == null) {
            nm.createNotificationChannel(NotificationChannel(CHANNEL, getString(R.string.bubble_channel), NotificationManager.IMPORTANCE_MIN))
        }
        val open = PendingIntent.getActivity(this, 0, OverlayActivity.intent(this, "bubble"), PendingIntent.FLAG_IMMUTABLE)
        return NotificationCompat.Builder(this, CHANNEL)
            .setSmallIcon(R.drawable.ic_stat_shelf)
            .setContentTitle(getString(R.string.bubble_notification))
            .setContentIntent(open)
            .setOngoing(true)
            .setSilent(true)
            .setPriority(NotificationCompat.PRIORITY_MIN)
            .build()
    }

    @SuppressLint("ClickableViewAccessibility")
    private fun addView() {
        val size = (56 * resources.displayMetrics.density).toInt()
        params = WindowManager.LayoutParams(
            size, size,
            WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY,
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or WindowManager.LayoutParams.FLAG_LAYOUT_NO_LIMITS,
            PixelFormat.TRANSLUCENT,
        ).apply {
            gravity = Gravity.TOP or Gravity.START
            x = resources.displayMetrics.widthPixels - size
            y = resources.displayMetrics.heightPixels / 3
        }
        val v = BubbleView(this)
        v.contentDescription = getString(R.string.tile_label)
        var downX = 0f; var downY = 0f; var startX = 0; var startY = 0; var moved = false
        v.setOnTouchListener { _, e ->
            when (e.actionMasked) {
                MotionEvent.ACTION_DOWN -> {
                    downX = e.rawX; downY = e.rawY; startX = params.x; startY = params.y; moved = false
                }
                MotionEvent.ACTION_MOVE -> {
                    val dx = e.rawX - downX; val dy = e.rawY - downY
                    if (abs(dx) > 12 || abs(dy) > 12) moved = true
                    if (moved) {
                        params.x = startX + dx.toInt(); params.y = startY + dy.toInt()
                        wm.updateViewLayout(v, params)
                    }
                }
                MotionEvent.ACTION_UP -> {
                    if (!moved) {
                        v.failed = false
                        v.invalidate()
                        // Read the page's link before our sheet covers it.
                        startActivity(OverlayActivity.intent(this, "bubble", LinkCatcherService.currentUrl()))
                    } else {
                        val w = resources.displayMetrics.widthPixels
                        params.x = if (params.x + size / 2 < w / 2) 0 else w - size
                        params.y = max(0, min(params.y, resources.displayMetrics.heightPixels - size))
                        wm.updateViewLayout(v, params)
                    }
                }
            }
            true
        }
        wm.addView(v, params)
        view = v
    }

    /** Draws the bubble: dark disc, the shelf glyph, progress ring, error dot. */
    private class BubbleView(context: Context) : View(context) {
        var progress: Float = -1f
        var failed = false
        private val disc = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = Color.parseColor("#17301F") }
        private val ring = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = Color.parseColor("#7CF599"); style = Paint.Style.STROKE; strokeCap = Paint.Cap.ROUND
        }
        private val track = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = Color.parseColor("#334CAF6E"); style = Paint.Style.STROKE
        }
        private val dot = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = Color.parseColor("#FF6B6B") }
        private val icon = ContextCompat.getDrawable(context, R.drawable.ic_stat_shelf)!!.mutate().apply {
            setTint(Color.parseColor("#C4FFD3"))
        }
        private val arc = RectF()

        override fun onDraw(canvas: Canvas) {
            val w = width.toFloat(); val h = height.toFloat()
            val stroke = w * 0.07f
            ring.strokeWidth = stroke; track.strokeWidth = stroke
            canvas.drawCircle(w / 2, h / 2, w / 2, disc)
            val inset = (w * 0.27f).toInt()
            icon.setBounds(inset, inset, width - inset, height - inset)
            icon.draw(canvas)
            if (progress >= 0f) {
                arc.set(stroke, stroke, w - stroke, h - stroke)
                canvas.drawArc(arc, 0f, 360f, false, track)
                canvas.drawArc(arc, -90f, 360f * progress, false, ring)
            }
            if (failed) canvas.drawCircle(w * 0.82f, h * 0.18f, w * 0.12f, dot)
        }
    }

    companion object {
        private const val CHANNEL = "bubble"
        private const val NOTIFICATION_ID = 4100
        private var instance: BubbleService? = null

        fun start(context: Context) {
            if (!Settings.canDrawOverlays(context)) return
            ContextCompat.startForegroundService(context, Intent(context, BubbleService::class.java))
        }

        fun stop(context: Context) {
            context.stopService(Intent(context, BubbleService::class.java))
        }

        /** Called from DownloadService.update: aggregate progress, or -1. */
        fun setProgress(fraction: Float) {
            instance?.view?.let { if (it.progress != fraction) { it.progress = fraction; it.invalidate() } }
        }

        fun markFailed() {
            instance?.view?.let { it.failed = true; it.invalidate() }
        }
    }
}
