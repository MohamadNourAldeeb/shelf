package app.shelf.shelf

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.BitmapShader
import android.graphics.Canvas
import android.graphics.Paint
import android.graphics.RectF
import android.graphics.Shader
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.util.SizeF
import android.view.View
import android.widget.RemoteViews
import org.json.JSONObject
import java.io.File
import java.net.HttpURLConnection
import java.net.URL
import java.util.concurrent.Executors

/**
 * Home-screen widgets (George, 15 Dec; boards in shelf/brand/screens/widgets).
 *
 * «يُشغَّل الآن»: cover, title, progress, play/pause and next.
 * «التنزيلات»: the download running now, its progress, pause/resume, and the
 * next one in the queue.
 *
 * Both are fed by Dart through ShelfBridge ("nowPlaying") and
 * DownloadService.update, and keep their last state in preferences so they
 * draw something sensible after the process is gone. Buttons go to Dart as
 * notification actions while the app's engine runs; otherwise they open the
 * app. No permissions, no background work of their own.
 */
object ShelfWidgets {
    private const val PREFS = "shelf_widgets"
    private const val ACTION = "app.shelf.widget.ACTION"
    private val main = Handler(Looper.getMainLooper())
    private val io = Executors.newSingleThreadExecutor()

    // ---------------------------------------------------------------- input

    /** From Dart (PlayerController): the current item, or null when stopped. */
    fun onNowPlaying(context: Context, m: Map<*, *>?) {
        val app = context.applicationContext
        val o = JSONObject()
        if (m != null) {
            o.put("title", m["title"] as? String ?: "")
            o.put("artist", m["artist"] as? String ?: "")
            o.put("art", m["art"] as? String ?: "")
            o.put("playing", m["playing"] == true)
            o.put("position", (m["position"] as? Number)?.toLong() ?: 0L)
            o.put("duration", (m["duration"] as? Number)?.toLong() ?: 0L)
            o.put("hasNext", m["hasNext"] == true)
            o.put("at", System.currentTimeMillis())
        }
        prefs(app).edit().putString("player", if (m == null) null else o.toString())
            .putInt("pid", android.os.Process.myPid()).apply()
        refreshPlayer(app)
    }

    private var lastDownloads = 0L
    private var lastShape = ""

    /** From DownloadService.update: the visible queue, about once a second. */
    fun onDownloads(context: Context, items: List<Map<String, Any?>>) {
        val app = context.applicationContext
        val head = items.firstOrNull { it["state"] == "running" } ?: items.firstOrNull()
        val next = items.firstOrNull { it !== head }
        // Redraw at once when something other than the numbers changed.
        val shape = items.joinToString { "${it["id"]}:${it["state"]}" }
        val now = SystemClock.elapsedRealtime()
        // With no widget placed, only keep the saved state honest.
        val placed = ids(app, DownloadsWidget::class.java).isNotEmpty()
        if (shape == lastShape && (!placed || now - lastDownloads < 1500)) return
        lastShape = shape
        lastDownloads = now
        val o = JSONObject().put("count", items.size)
        fun pack(i: Map<String, Any?>) = JSONObject()
            .put("id", (i["id"] as? Number)?.toInt() ?: -1)
            .put("name", i["name"] as? String ?: "")
            .put("state", i["state"] as? String ?: "")
            .put("fraction", (i["fraction"] as? Number)?.toDouble() ?: -1.0)
            .put("percent", i["percent"] as? String ?: "")
            .put("meta", i["meta"] as? String ?: (i["text"] as? String ?: ""))
            .put("kind", i["kind"] as? String ?: "")
        head?.let { o.put("head", pack(it)) }
        next?.let { o.put("next", pack(it)) }
        prefs(app).edit().putString("downloads", o.toString()).putInt("pid", android.os.Process.myPid()).apply()
        refreshDownloads(app)
    }

    /** A widget button. */
    fun onAction(context: Context, intent: Intent) {
        val what = intent.getStringExtra("what") ?: return
        val id = intent.getIntExtra("id", -1).takeIf { it >= 0 }
        if (!live(context)) {
            // The app isn't running: open it. If Android doesn't let a
            // broadcast start it, the redraw below points the buttons
            // straight at the app for the next tap.
            try { openApp(context) } catch (_: Throwable) {}
            refreshPlayer(context)
            refreshDownloads(context)
            return
        }
        // Show the new state right away; Dart confirms it a moment later.
        val p = prefs(context)
        when (what) {
            "playPause" -> p.getString("player", null)?.let {
                val o = JSONObject(it)
                val playing = o.optBoolean("playing")
                o.put("position", position(o)).put("at", System.currentTimeMillis()).put("playing", !playing)
                p.edit().putString("player", o.toString()).apply()
                refreshPlayer(context)
            }
            "pause", "resume" -> p.getString("downloads", null)?.let {
                val o = JSONObject(it)
                o.optJSONObject("head")?.takeIf { h -> h.optInt("id") == id }
                    ?.put("state", if (what == "pause") "paused" else "queued")
                p.edit().putString("downloads", o.toString()).apply()
                lastShape = ""
                refreshDownloads(context)
            }
        }
        ShelfBridge.onNotificationAction(what, id)
    }

    // ---------------------------------------------------------------- state

    private fun prefs(c: Context) = c.applicationContext.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    /** Saved by this process while Dart runs; else what's saved is stale. */
    private fun live(c: Context) =
        ShelfBridge.hasEngine() && prefs(c).getInt("pid", -1) == android.os.Process.myPid()

    private fun position(o: JSONObject): Long {
        val pos = o.optLong("position")
        if (!o.optBoolean("playing")) return pos
        val d = o.optLong("duration")
        val p = pos + (System.currentTimeMillis() - o.optLong("at"))
        return if (d > 0) p.coerceAtMost(d) else p
    }

    private fun ids(c: Context, cls: Class<*>): IntArray =
        AppWidgetManager.getInstance(c).getAppWidgetIds(ComponentName(c, cls))

    private fun openApp(c: Context) {
        c.startActivity(
            Intent(c, MainActivity::class.java)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP),
        )
    }

    private fun openIntent(c: Context): PendingIntent = PendingIntent.getActivity(
        c, 7100,
        Intent(c, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP),
        PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
    )

    private fun action(c: Context, cls: Class<*>, what: String, id: Int = -1): PendingIntent = PendingIntent.getBroadcast(
        c, (what.hashCode() * 31) + id,
        Intent(c, cls).setAction(ACTION).putExtra("what", what).putExtra("id", id),
        PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
    )

    internal fun isAction(intent: Intent) = intent.action == ACTION

    /** Western or Arabic-Indic digits, as the widget's own language uses. */
    private fun digits(c: Context, s: String): String {
        if (c.resources.configuration.locales[0].language != "ar") return s
        val sb = StringBuilder()
        for (ch in s) sb.append(if (ch in '0'..'9') ('٠' + (ch - '0')) else ch)
        return sb.toString()
    }

    private fun clock(c: Context, ms: Long): String {
        val s = (ms / 1000).coerceAtLeast(0)
        val t = if (s >= 3600) "%d:%02d:%02d".format(s / 3600, s / 60 % 60, s % 60) else "%d:%02d".format(s / 60, s % 60)
        return digits(c, t)
    }

    // --------------------------------------------------------------- player

    private var artKey: String? = null
    private var artBitmap: Bitmap? = null
    private var artLoading: String? = null

    fun refreshPlayer(context: Context) {
        val c = context.applicationContext
        val ids = ids(c, PlayerWidget::class.java)
        if (ids.isEmpty()) return
        val raw = prefs(c).getString("player", null)
        val o = raw?.let { JSONObject(it) }
        // A dead process plays nothing: show the last item as paused.
        if (o != null && !live(c)) o.put("playing", false)
        val art = o?.optString("art").orEmpty()
        val bmp = cover(c, art)
        val small = playerViews(c, R.layout.widget_player_small, o, bmp)
        val large = playerViews(c, R.layout.widget_player, o, bmp)
        val views = RemoteViews(mapOf(SizeF(100f, 100f) to small, SizeF(220f, 100f) to large))
        AppWidgetManager.getInstance(c).updateAppWidget(ids, views)
    }

    private fun playerViews(c: Context, layout: Int, o: JSONObject?, art: Bitmap?): RemoteViews {
        val v = RemoteViews(c.packageName, layout)
        val cls = PlayerWidget::class.java
        v.setOnClickPendingIntent(R.id.w_root, openIntent(c))
        if (art != null) v.setImageViewBitmap(R.id.w_cover, art) else v.setImageViewResource(R.id.w_cover, R.drawable.widget_cover_placeholder)
        if (o == null) {
            v.setTextViewText(R.id.w_title, c.getString(R.string.widget_nothing_playing))
            v.setTextViewText(R.id.w_artist, c.getString(R.string.widget_nothing_playing_hint))
            v.setViewVisibility(R.id.w_progress_box, View.GONE)
            v.setViewVisibility(R.id.w_next, View.GONE)
            v.setImageViewResource(R.id.w_play, R.drawable.widget_ic_play)
            v.setOnClickPendingIntent(R.id.w_play, openIntent(c))
            return v
        }
        val playing = o.optBoolean("playing")
        v.setTextViewText(R.id.w_title, o.optString("title"))
        v.setTextViewText(R.id.w_artist, o.optString("artist"))
        v.setImageViewResource(R.id.w_play, if (playing) R.drawable.widget_ic_pause else R.drawable.widget_ic_play)
        v.setContentDescription(R.id.w_play, c.getString(if (playing) R.string.widget_pause else R.string.widget_play))
        val alive = live(c)
        v.setOnClickPendingIntent(R.id.w_play, if (alive) action(c, cls, "playPause") else openIntent(c))
        val hasNext = o.optBoolean("hasNext")
        v.setViewVisibility(R.id.w_next, if (hasNext) View.VISIBLE else View.GONE)
        v.setOnClickPendingIntent(R.id.w_next, if (alive) action(c, cls, "next") else openIntent(c))
        val d = o.optLong("duration")
        val pos = position(o)
        if (d > 0) {
            v.setViewVisibility(R.id.w_progress_box, View.VISIBLE)
            v.setProgressBar(R.id.w_progress, 1000, (pos * 1000 / d).toInt(), false)
            v.setTextViewText(R.id.w_elapsed, clock(c, pos))
            v.setTextViewText(R.id.w_total, clock(c, d))
        } else {
            v.setViewVisibility(R.id.w_progress_box, View.GONE)
        }
        return v
    }

    /** The cover, cropped square with round corners; loaded off the main thread. */
    private fun cover(c: Context, art: String): Bitmap? {
        if (art.isEmpty()) return null
        if (art == artKey) return artBitmap
        if (artLoading != art) {
            artLoading = art
            io.execute {
                val b = try { load(c, art) } catch (_: Throwable) { null }
                main.post {
                    if (artLoading == art) {
                        artKey = art
                        artBitmap = b
                        artLoading = null
                        refreshPlayer(c)
                    }
                }
            }
        }
        return if (artKey != null) artBitmap else null
    }

    private fun load(c: Context, art: String): Bitmap? {
        val src: Bitmap? = if (art.startsWith("http")) {
            val file = File(c.cacheDir, "widget-art-${art.hashCode()}.img")
            if (!file.exists()) {
                val conn = URL(art).openConnection() as HttpURLConnection
                conn.connectTimeout = 8000
                conn.readTimeout = 8000
                conn.inputStream.use { input -> file.outputStream().use { input.copyTo(it) } }
                conn.disconnect()
            }
            decode(file.path)
        } else {
            decode(art.removePrefix("file://"))
        }
        return src?.let { rounded(it, 300, 36f) }
    }

    private fun decode(path: String): Bitmap? {
        val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        BitmapFactory.decodeFile(path, bounds)
        if (bounds.outWidth <= 0) return null
        var sample = 1
        while (minOf(bounds.outWidth, bounds.outHeight) / (sample * 2) >= 300) sample *= 2
        return BitmapFactory.decodeFile(path, BitmapFactory.Options().apply { inSampleSize = sample })
    }

    private fun rounded(src: Bitmap, size: Int, radius: Float): Bitmap {
        val out = Bitmap.createBitmap(size, size, Bitmap.Config.ARGB_8888)
        val side = minOf(src.width, src.height).toFloat()
        val scale = size / side
        val shader = BitmapShader(src, Shader.TileMode.CLAMP, Shader.TileMode.CLAMP)
        shader.setLocalMatrix(android.graphics.Matrix().apply {
            postTranslate(-(src.width - side) / 2f, -(src.height - side) / 2f)
            postScale(scale, scale)
        })
        val paint = Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG).apply { this.shader = shader }
        Canvas(out).drawRoundRect(RectF(0f, 0f, size.toFloat(), size.toFloat()), radius, radius, paint)
        return out
    }

    // ------------------------------------------------------------ downloads

    fun refreshDownloads(context: Context) {
        val c = context.applicationContext
        val ids = ids(c, DownloadsWidget::class.java)
        if (ids.isEmpty()) return
        val o = prefs(c).getString("downloads", null)?.let { JSONObject(it) }
        val alive = live(c)
        val small = downloadViews(c, R.layout.widget_downloads_small, o, alive)
        val large = downloadViews(c, R.layout.widget_downloads, o, alive)
        val views = RemoteViews(mapOf(SizeF(100f, 100f) to small, SizeF(220f, 100f) to large))
        AppWidgetManager.getInstance(c).updateAppWidget(ids, views)
    }

    private fun downloadViews(c: Context, layout: Int, o: JSONObject?, alive: Boolean): RemoteViews {
        val v = RemoteViews(c.packageName, layout)
        val cls = DownloadsWidget::class.java
        v.setOnClickPendingIntent(R.id.w_root, openIntent(c))
        val head = o?.optJSONObject("head")
        if (head == null) {
            v.setViewVisibility(R.id.w_content, View.GONE)
            v.setViewVisibility(R.id.w_empty, View.VISIBLE)
            return v
        }
        v.setViewVisibility(R.id.w_content, View.VISIBLE)
        v.setViewVisibility(R.id.w_empty, View.GONE)
        // Without the engine nothing downloads, whatever was saved.
        val state = head.optString("state").let { if (!alive && it == "running") "paused" else it }
        val running = state == "running"
        val paused = state == "paused"
        val f = head.optDouble("fraction", -1.0)
        val pct = (f * 1000).toInt().coerceIn(0, 1000)
        v.setTextViewText(R.id.w_name, head.optString("name"))
        v.setTextViewText(R.id.w_percent, head.optString("percent").ifEmpty { if (f >= 0) digits(c, "${(f * 100).toInt()}%") else "" })
        v.setTextViewText(R.id.w_meta, head.optString("meta"))
        v.setTextViewText(R.id.w_count, c.getString(R.string.widget_in_queue, digits(c, o.optInt("count").toString())))
        v.setImageViewResource(R.id.w_kind, if (head.optString("kind") == "audio") R.drawable.widget_ic_audio else R.drawable.widget_ic_video)
        val status = when (state) {
            "paused" -> c.getString(R.string.widget_paused)
            "queued" -> c.getString(R.string.widget_queued)
            "waitingForNetwork" -> c.getString(R.string.widget_waiting)
            else -> c.getString(R.string.widget_downloading)
        }
        v.setTextViewText(R.id.w_status, status)
        v.setTextViewText(R.id.w_chip_wait, status)
        if (layout == R.layout.widget_downloads) v.setViewVisibility(R.id.w_chip_wait, if (running) View.GONE else View.VISIBLE)
        // Green bar while it moves, amber when it waits.
        v.setViewVisibility(R.id.w_bar, if (running) View.VISIBLE else View.GONE)
        v.setViewVisibility(R.id.w_bar_wait, if (running) View.GONE else View.VISIBLE)
        v.setProgressBar(R.id.w_bar, 1000, pct, false)
        v.setProgressBar(R.id.w_bar_wait, 1000, pct, false)
        // Pause while it runs, resume when paused; nothing to press otherwise.
        val id = head.optInt("id")
        v.setViewVisibility(R.id.w_pause, if (running) View.VISIBLE else View.GONE)
        v.setViewVisibility(R.id.w_resume, if (paused) View.VISIBLE else View.GONE)
        v.setOnClickPendingIntent(R.id.w_pause, action(c, cls, "pause", id))
        v.setOnClickPendingIntent(R.id.w_resume, if (alive) action(c, cls, "resume", id) else openIntent(c))
        if (layout == R.layout.widget_downloads) {
            val next = o.optJSONObject("next")
            v.setViewVisibility(R.id.w_next_row, if (next == null) View.GONE else View.VISIBLE)
            if (next != null) {
                val nf = next.optDouble("fraction", -1.0)
                v.setTextViewText(R.id.w_next_name, next.optString("name"))
                v.setProgressBar(R.id.w_next_bar, 1000, (nf * 1000).toInt().coerceIn(0, 1000), false)
                v.setTextViewText(R.id.w_next_percent, if (nf >= 0) next.optString("percent").ifEmpty { digits(c, "${(nf * 100).toInt()}%") } else "")
            }
        }
        return v
    }
}

/** «يُشغَّل الآن» widget. */
class PlayerWidget : AppWidgetProvider() {
    override fun onReceive(context: Context, intent: Intent) {
        if (ShelfWidgets.isAction(intent)) ShelfWidgets.onAction(context, intent) else super.onReceive(context, intent)
    }

    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) = ShelfWidgets.refreshPlayer(context)

    override fun onAppWidgetOptionsChanged(context: Context, manager: AppWidgetManager, id: Int, options: android.os.Bundle) =
        ShelfWidgets.refreshPlayer(context)
}

/** «التنزيلات» widget. */
class DownloadsWidget : AppWidgetProvider() {
    override fun onReceive(context: Context, intent: Intent) {
        if (ShelfWidgets.isAction(intent)) ShelfWidgets.onAction(context, intent) else super.onReceive(context, intent)
    }

    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) = ShelfWidgets.refreshDownloads(context)

    override fun onAppWidgetOptionsChanged(context: Context, manager: AppWidgetManager, id: Int, options: android.os.Bundle) =
        ShelfWidgets.refreshDownloads(context)
}
