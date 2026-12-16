package app.shelf.shelf

import android.app.Activity
import android.app.AlarmManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ClipData
import android.content.ClipboardManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.icu.util.ULocale
import android.os.Bundle
import android.util.SizeF
import android.view.View
import android.widget.RemoteViews
import android.widget.TextView
import android.widget.Toast
import org.json.JSONObject
import java.time.LocalDate
import java.time.ZoneId
import java.util.Date

/**
 * «حديث اليوم» (George, 15 Dec; board shelf/brand/screens/widgets/hadith-widget.png).
 *
 * A short hadith from Sahih al-Bukhari each day, copied letter for letter
 * with its number (assets/hadith/bukhari.json, the Flutter asset, shared
 * with the Windows widget). The same day gives the same hadith on every
 * device: epoch day modulo the count. Offline, no permission; the change at
 * midnight uses an inexact alarm, which needs none.
 *
 * Settings › «ودجت حديث اليوم» turns the provider on or off
 * (ShelfBridge "setHadithWidget"), so it also leaves the widget picker.
 */
object Hadith {
    data class Item(val number: Int, val text: String, val narrator: String?)

    private var cache: List<Item>? = null

    fun all(c: Context): List<Item> = cache ?: run {
        val raw = c.assets.open("flutter_assets/assets/hadith/bukhari.json").bufferedReader().use { it.readText() }
        val arr = JSONObject(raw).getJSONArray("hadiths")
        List(arr.length()) { i ->
            val o = arr.getJSONObject(i)
            Item(o.getInt("n"), o.getString("t"), if (o.isNull("r")) null else o.getString("r"))
        }.also { cache = it }
    }

    fun dayIndex(): Long = LocalDate.now(ZoneId.systemDefault()).toEpochDay()

    fun forDay(c: Context, day: Long = dayIndex()): Item {
        val list = all(c)
        return list[Math.floorMod(day, list.size.toLong()).toInt()]
    }

    /** "الثلاثاء ٦ رجب ١٤٤٨" (Umm al-Qura), in the phone's language. */
    fun hijriToday(c: Context): String = try {
        val lang = if (c.resources.configuration.locales[0].language == "ar") "ar" else "en"
        val loc = ULocale("$lang@calendar=islamic-umalqura")
        android.icu.text.SimpleDateFormat("EEEE d MMMM y", loc).format(Date())
    } catch (_: Throwable) {
        ""
    }

    fun quoted(i: Item) = "«${i.text}»"

    fun source(c: Context, i: Item) = c.getString(R.string.hadith_source, digits(c, i.number.toString()))

    /** Arabic-Indic digits when the phone speaks Arabic. */
    fun digits(c: Context, s: String): String {
        if (c.resources.configuration.locales[0].language != "ar") return s
        return buildString { for (ch in s) append(if (ch in '0'..'9') ('٠' + (ch - '0')) else ch) }
    }

    /** The text to copy or share: the hadith, who narrated it and where. */
    fun shareText(c: Context, i: Item) = buildString {
        append(quoted(i))
        append('\n')
        i.narrator?.let { append(it).append(" · ") }
        append(source(c, i))
    }

    fun setEnabled(c: Context, on: Boolean) {
        c.packageManager.setComponentEnabledSetting(
            ComponentName(c, HadithWidget::class.java),
            if (on) PackageManager.COMPONENT_ENABLED_STATE_ENABLED else PackageManager.COMPONENT_ENABLED_STATE_DISABLED,
            PackageManager.DONT_KILL_APP,
        )
    }

    // ------------------------------------------------------------- widget

    fun refresh(context: Context) {
        val c = context.applicationContext
        val ids = AppWidgetManager.getInstance(c).getAppWidgetIds(ComponentName(c, HadithWidget::class.java))
        if (ids.isEmpty()) return
        val item = try { forDay(c) } catch (_: Throwable) { return }
        val small = views(c, R.layout.widget_hadith_small, item)
        val large = views(c, R.layout.widget_hadith, item)
        AppWidgetManager.getInstance(c).updateAppWidget(
            ids, RemoteViews(mapOf(SizeF(100f, 100f) to small, SizeF(220f, 100f) to large)),
        )
        scheduleMidnight(c)
    }

    private fun views(c: Context, layout: Int, item: Item): RemoteViews {
        val v = RemoteViews(c.packageName, layout)
        v.setTextViewText(R.id.h_text, quoted(item))
        v.setTextViewText(R.id.h_source, source(c, item))
        v.setTextViewText(R.id.h_narrator, item.narrator ?: "")
        v.setViewVisibility(R.id.h_narrator, if (item.narrator == null) View.GONE else View.VISIBLE)
        v.setViewVisibility(R.id.h_dot, if (item.narrator == null) View.GONE else View.VISIBLE)
        v.setTextViewText(R.id.h_date, hijriToday(c))
        v.setOnClickPendingIntent(
            R.id.h_root,
            PendingIntent.getActivity(
                c, 7200,
                Intent(c, HadithActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TASK),
                PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
            ),
        )
        return v
    }

    private fun midnightIntent(c: Context) = PendingIntent.getBroadcast(
        c, 7201,
        Intent(c, HadithWidget::class.java).setAction(HadithWidget.ACTION_NEW_DAY),
        PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
    )

    /** Redraw a little after midnight. Inexact, so no alarm permission. */
    private fun scheduleMidnight(c: Context) {
        val zone = ZoneId.systemDefault()
        val at = LocalDate.now(zone).plusDays(1).atStartOfDay(zone).toInstant().toEpochMilli() + 60_000L
        try {
            c.getSystemService(AlarmManager::class.java).set(AlarmManager.RTC, at, midnightIntent(c))
        } catch (_: Throwable) {
        }
    }

    fun cancelMidnight(c: Context) {
        try { c.getSystemService(AlarmManager::class.java).cancel(midnightIntent(c)) } catch (_: Throwable) {}
    }
}

class HadithWidget : AppWidgetProvider() {
    override fun onReceive(context: Context, intent: Intent) {
        when (intent.action) {
            ACTION_NEW_DAY, Intent.ACTION_TIME_CHANGED, Intent.ACTION_TIMEZONE_CHANGED, Intent.ACTION_LOCALE_CHANGED -> Hadith.refresh(context)
            else -> super.onReceive(context, intent)
        }
    }

    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) = Hadith.refresh(context)

    override fun onAppWidgetOptionsChanged(context: Context, manager: AppWidgetManager, id: Int, options: Bundle) = Hadith.refresh(context)

    override fun onDisabled(context: Context) = Hadith.cancelMidnight(context)

    companion object {
        const val ACTION_NEW_DAY = "app.shelf.hadith.NEW_DAY"
    }
}

/** Tapping the widget: the hadith in full, with copy, share and «حديث آخر». */
class HadithActivity : Activity() {
    private var day = Hadith.dayIndex()

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setContentView(R.layout.activity_hadith)
        day = savedInstanceState?.getLong("day") ?: Hadith.dayIndex()
        findViewById<View>(R.id.h_scrim).setOnClickListener { finish() }
        findViewById<View>(R.id.h_card).setOnClickListener { }
        findViewById<View>(R.id.h_copy).setOnClickListener {
            val item = Hadith.forDay(this, day)
            getSystemService(ClipboardManager::class.java).setPrimaryClip(ClipData.newPlainText("hadith", Hadith.shareText(this, item)))
            Toast.makeText(this, R.string.hadith_copied, Toast.LENGTH_SHORT).show()
        }
        findViewById<View>(R.id.h_share).setOnClickListener {
            val item = Hadith.forDay(this, day)
            startActivity(Intent.createChooser(Intent(Intent.ACTION_SEND).setType("text/plain").putExtra(Intent.EXTRA_TEXT, Hadith.shareText(this, item)), null))
        }
        findViewById<View>(R.id.h_another).setOnClickListener {
            day += 1
            show()
        }
        show()
    }

    override fun onSaveInstanceState(outState: Bundle) {
        super.onSaveInstanceState(outState)
        outState.putLong("day", day)
    }

    private fun show() {
        val item = try { Hadith.forDay(this, day) } catch (_: Throwable) { finish(); return }
        findViewById<TextView>(R.id.h_text).text = Hadith.quoted(item)
        findViewById<TextView>(R.id.h_narrator).apply {
            text = item.narrator ?: ""
            visibility = if (item.narrator == null) View.GONE else View.VISIBLE
        }
        findViewById<TextView>(R.id.h_source).text = Hadith.source(this, item)
        findViewById<TextView>(R.id.h_date).text = if (day == Hadith.dayIndex()) Hadith.hijriToday(this) else ""
    }
}
