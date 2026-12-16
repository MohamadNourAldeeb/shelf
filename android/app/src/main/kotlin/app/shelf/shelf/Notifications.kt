package app.shelf.shelf

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.net.Uri
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat

/** Notification channels and builders (design §8.1). */
object Notifications {
    const val ACTIVE_ID = 1
    private const val CH_ACTIVE = "active"
    private const val CH_DONE = "done"
    private const val CH_FAILED = "failed"
    private const val ACCENT = 0xFF7CF599.toInt()

    /** App lock on: names are hidden on the lock screen (design §6B). */
    @Volatile var privateNames = false

    fun ensureChannels(context: Context) {
        val nm = context.getSystemService(NotificationManager::class.java)
        nm.createNotificationChannel(NotificationChannel(CH_ACTIVE, "التنزيلات الجارية", NotificationManager.IMPORTANCE_LOW).apply { setShowBadge(false) })
        nm.createNotificationChannel(NotificationChannel(CH_DONE, "التنزيلات المكتملة", NotificationManager.IMPORTANCE_DEFAULT))
        nm.createNotificationChannel(NotificationChannel(CH_FAILED, "التنزيلات الفاشلة", NotificationManager.IMPORTANCE_DEFAULT))
    }

    private fun openApp(context: Context): PendingIntent = PendingIntent.getActivity(
        context, 0,
        Intent(context, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP),
        PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
    )

    private fun action(context: Context, action: String, id: Int?): PendingIntent = PendingIntent.getBroadcast(
        context, (action.hashCode() * 31) + (id ?: 0),
        Intent(context, NotificationActionReceiver::class.java).putExtra("action", action).putExtra("id", id ?: -1),
        PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
    )

    // Download notification design (download-notif board): the clean name,
    // one short line, the percent alone in the header, state colours.
    private const val AMBER = 0xFFE0A12E.toInt()
    private const val BLUE = 0xFF5B8DEF.toInt()
    private const val RED = 0xFFE5534B.toInt()
    private const val GREEN_ICON = 0xFF34C062.toInt()

    private fun str(m: Map<*, *>, k: String): String? = (m[k] as? String)?.takeIf { it.isNotEmpty() }

    /** "Lesson_Math_Part2.mp4" → "Lesson Math Part2" (for done/failed). */
    fun cleanName(name: String): String {
        val noExt = name.replace(Regex("\\.[A-Za-z0-9]{1,5}(\u2069?)$"), "$1")
        val t = noExt.replace('_', ' ').replace(Regex("\\s+"), " ").trim()
        return t.ifEmpty { name }
    }

    /** A rounded tile with the file kind's icon, for setLargeIcon. */
    private fun tile(context: Context, icon: Int, color: Int): android.graphics.Bitmap? = try {
        val size = (48 * context.resources.displayMetrics.density).toInt().coerceAtLeast(96)
        val bmp = android.graphics.Bitmap.createBitmap(size, size, android.graphics.Bitmap.Config.ARGB_8888)
        val c = android.graphics.Canvas(bmp)
        val paint = android.graphics.Paint(android.graphics.Paint.ANTI_ALIAS_FLAG).apply {
            this.color = (color and 0x00FFFFFF) or 0x33000000
        }
        val r = size * 0.28f
        c.drawRoundRect(0f, 0f, size.toFloat(), size.toFloat(), r, r, paint)
        val d = androidx.core.content.ContextCompat.getDrawable(context, icon)!!.mutate()
        d.setTint(color)
        val pad = (size * 0.25f).toInt()
        d.setBounds(pad, pad, size - pad, size - pad)
        d.draw(c)
        bmp
    } catch (_: Throwable) {
        null
    }

    private fun kindIcon(kind: String?): Pair<Int, Int> = when (kind) {
        "audio" -> R.drawable.ic_n_audio to AMBER
        "image" -> R.drawable.ic_n_image to BLUE
        "file" -> R.drawable.ic_n_file to BLUE
        else -> R.drawable.ic_n_video to GREEN_ICON
    }

    fun active(context: Context, items: List<Map<String, Any?>>, s: Map<String, String>, ongoing: Boolean = true): Notification {
        val running = items.filter { it["state"] == "running" }
        val b = NotificationCompat.Builder(context, CH_ACTIVE)
            .setSmallIcon(R.drawable.ic_stat_shelf)
            .setColor(ACCENT)
            .setOnlyAlertOnce(true)
            .setSilent(true)
            .setOngoing(ongoing)
            .setShowWhen(false)
            .setContentIntent(openApp(context))
            // Show at once: Android otherwise holds a foreground-service
            // notification back for up to 10 seconds.
            .setForegroundServiceBehavior(NotificationCompat.FOREGROUND_SERVICE_IMMEDIATE)
            .setCategory(NotificationCompat.CATEGORY_PROGRESS)
            .setVisibility(if (privateNames) NotificationCompat.VISIBILITY_PRIVATE else NotificationCompat.VISIBILITY_PUBLIC)
        if (items.size == 1) single(context, b, items[0], s) else many(context, b, items, running, s)
        if (privateNames) {
            b.setPublicVersion(
                NotificationCompat.Builder(context, CH_ACTIVE).setSmallIcon(R.drawable.ic_stat_shelf).setContentTitle("رفّ").build(),
            )
        }
        return b.build()
    }

    private fun single(context: Context, b: NotificationCompat.Builder, it: Map<String, Any?>, s: Map<String, String>) {
        val id = (it["id"] as Number).toInt()
        val state = it["state"] as? String
        val title = str(it, "title") ?: cleanName(it["name"] as? String ?: "")
        val line = str(it, "short") ?: (it["text"] as? String ?: "")
        val fraction = (it["fraction"] as? Number)?.toDouble()
        val progress = ((fraction ?: 0.0) * 1000).toInt()
        b.setContentTitle(title).setContentText(line)
        str(it, "label")?.let { l -> b.setSubText(l) }
        when (state) {
            "running" -> {
                val (icon, color) = kindIcon(it["kind"] as? String)
                b.setLargeIcon(tile(context, icon, color))
                b.setProgress(1000, progress, fraction == null)
                // Speed only once the notification is opened.
                str(it, "speedText")?.let { sp ->
                    b.setStyle(NotificationCompat.BigTextStyle().bigText("$line\n$sp"))
                }
                b.addAction(0, s["pause"], action(context, "pause", id))
                b.addAction(0, s["cancel"], action(context, "cancel", id))
            }
            "paused" -> {
                b.setColor(AMBER)
                b.setLargeIcon(tile(context, R.drawable.ic_n_pause, AMBER))
                if (fraction != null) b.setProgress(1000, progress, false)
                b.addAction(0, s["resume"], action(context, "resume", id))
                b.addAction(0, s["cancel"], action(context, "cancel", id))
            }
            "waitingForNetwork" -> {
                b.setColor(BLUE)
                b.setLargeIcon(tile(context, R.drawable.ic_n_wifi, BLUE))
                if (fraction != null) b.setProgress(1000, progress, false)
                b.addAction(0, s["openApp"], openApp(context))
                b.addAction(0, s["cancel"], action(context, "cancel", id))
            }
            else -> { // queued
                val (icon, color) = kindIcon(it["kind"] as? String)
                b.setLargeIcon(tile(context, icon, color))
                b.addAction(0, s["cancel"], action(context, "cancel", id))
            }
        }
    }

    private val rowIds = listOf(
        intArrayOf(R.id.n_row0, R.id.n_row0_name, R.id.n_row0_state, R.id.n_row0_bar),
        intArrayOf(R.id.n_row1, R.id.n_row1_name, R.id.n_row1_state, R.id.n_row1_bar),
        intArrayOf(R.id.n_row2, R.id.n_row2_name, R.id.n_row2_state, R.id.n_row2_bar),
        intArrayOf(R.id.n_row3, R.id.n_row3_name, R.id.n_row3_state, R.id.n_row3_bar),
    )

    private fun many(
        context: Context,
        b: NotificationCompat.Builder,
        items: List<Map<String, Any?>>,
        running: List<Map<String, Any?>>,
        s: Map<String, String>,
    ) {
        val title = if (running.isEmpty()) s["allPaused"] ?: ""
            else s["aggTitle"]?.takeIf { it.isNotEmpty() } ?: (s["downloadingMany"] ?: "%d").replace("%d", running.size.toString())
        val line = if (running.isEmpty()) "" else s["aggLine"] ?: s["summary"] ?: ""
        b.setContentTitle(title)
        if (line.isNotEmpty()) b.setContentText(line)
        s["aggPercent"]?.takeIf { it.isNotEmpty() && running.isNotEmpty() }?.let { b.setSubText(it) }
        b.setLargeIcon(
            if (running.isEmpty()) tile(context, R.drawable.ic_n_pause, AMBER)
            else tile(context, R.drawable.ic_n_down, GREEN_ICON),
        )
        if (running.isEmpty()) b.setColor(AMBER)
        var done = 0L; var total = 0L
        running.forEach { r -> (r["total"] as? Number)?.let { total += it.toLong(); done += (r["downloaded"] as Number).toLong() } }
        if (running.isNotEmpty()) b.setProgress(1000, if (total > 0) (done * 1000 / total).toInt() else 0, total == 0L)

        // Opened: one row per file, running ones first.
        try {
            val big = android.widget.RemoteViews(context.packageName, R.layout.notif_many)
            big.setTextViewText(R.id.n_title, title)
            big.setTextViewText(R.id.n_line, line)
            big.setViewVisibility(R.id.n_line, if (line.isEmpty()) android.view.View.GONE else android.view.View.VISIBLE)
            val ordered = items.sortedBy { if (it["state"] == "running") 0 else 1 }
            rowIds.forEachIndexed { i, ids ->
                val it = ordered.getOrNull(i)
                if (it == null) { big.setViewVisibility(ids[0], android.view.View.GONE); return@forEachIndexed }
                big.setViewVisibility(ids[0], android.view.View.VISIBLE)
                big.setTextViewText(ids[1], str(it, "title") ?: cleanName(it["name"] as? String ?: ""))
                val isRunning = it["state"] == "running"
                big.setTextViewText(ids[2], str(it, "label") ?: "")
                val fraction = (it["fraction"] as? Number)?.toDouble()
                if (fraction != null && (isRunning || it["state"] == "paused")) {
                    big.setViewVisibility(ids[3], android.view.View.VISIBLE)
                    big.setProgressBar(ids[3], 1000, (fraction * 1000).toInt(), false)
                } else {
                    big.setViewVisibility(ids[3], android.view.View.GONE)
                }
                if (it["state"] == "paused") big.setTextColor(ids[2], AMBER)
            }
            b.setStyle(NotificationCompat.DecoratedCustomViewStyle())
            b.setCustomBigContentView(big)
        } catch (_: Throwable) {
            val inbox = NotificationCompat.InboxStyle()
            items.take(5).forEach { inbox.addLine("${str(it, "title") ?: cleanName(it["name"] as? String ?: "")}  ${str(it, "label") ?: ""}") }
            b.setStyle(inbox)
        }
        if (running.isNotEmpty()) b.addAction(0, s["pauseAll"], action(context, "pauseAll", null))
        else b.addAction(0, s["resumeAll"], action(context, "resumeAll", null))
        b.addAction(0, s["openApp"], openApp(context))
    }

    fun postActive(context: Context, items: List<Map<String, Any?>>, s: Map<String, String>, ongoing: Boolean = true) {
        if (!NotificationManagerCompat.from(context).areNotificationsEnabled()) return
        context.getSystemService(NotificationManager::class.java).notify(ACTIVE_ID, active(context, items, s, ongoing))
    }

    fun cancelActive(context: Context) = context.getSystemService(NotificationManager::class.java).cancel(ACTIVE_ID)

    fun completed(context: Context, a: Map<*, *>) {
        val s = a["strings"] as Map<*, *>
        val id = (a["id"] as Number).toInt()
        val uri = Uri.parse(a["uri"] as String)
        val mime = a["mime"] as String
        // Songs and videos open in رف's own player; other files in their app.
        val inApp = mime.startsWith("audio/") || mime.startsWith("video/")
        val play = PendingIntent.getActivity(
            context, id,
            if (inApp) Intent(context, MainActivity::class.java).setAction(MainActivity.ACTION_PLAY).putExtra("id", id)
                .addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_NEW_TASK)
            else Intent(Intent.ACTION_VIEW).setDataAndType(uri, mime).addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_ACTIVITY_NEW_TASK),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
        val share = PendingIntent.getActivity(
            context, id + 100000,
            Intent.createChooser(
                Intent(Intent.ACTION_SEND).setType(a["mime"] as String).putExtra(Intent.EXTRA_STREAM, uri).addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION),
                null,
            ).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
            PendingIntent.FLAG_IMMUTABLE,
        )
        val title = cleanName(a["name"] as String)
        // "45 MB · 2.1 MB/s" → "45 MB · In your library".
        val size = (a["detail"] as? String ?: "").substringBefore(" · ")
        val inLibrary = s["inLibrary"] as? String
        val line = listOfNotNull(size.ifEmpty { null }, inLibrary).joinToString(" · ")
        val playLabel = (if (inApp) s["play"] else s["open"]) as? String ?: (s["open"] as? String ?: "")
        val n = NotificationCompat.Builder(context, CH_DONE)
            .setSmallIcon(R.drawable.ic_stat_shelf)
            .setColor(ACCENT)
            .setLargeIcon(tile(context, R.drawable.ic_n_done, GREEN_ICON))
            .setSubText(s["doneShort"] as? String ?: s["completedTitle"] as String)
            .setContentTitle(title)
            .setContentText(line)
            .setContentIntent(play)
            .setAutoCancel(true)
            .setGroup(GROUP_DONE)
            .addAction(0, playLabel, play)
            .addAction(0, s["share"] as String, share)
            .setVisibility(if (privateNames) NotificationCompat.VISIBILITY_PRIVATE else NotificationCompat.VISIBILITY_PUBLIC)
            .build()
        notify(context, 10_000 + id, n)
        doneSummary(context, s)
    }

    private const val GROUP_DONE = "done"
    private const val DONE_SUMMARY_ID = 9_999

    /** Two or more finished downloads: one notification that holds them all. */
    private fun doneSummary(context: Context, s: Map<*, *>) {
        val nm = context.getSystemService(NotificationManager::class.java)
        val done = try {
            nm.activeNotifications.filter { it.id in 10_000 until 20_000 }
        } catch (_: Throwable) {
            return
        }
        if (done.size < 2) return
        val count = done.size.toString().let { digits(it, s) }
        val title = (s["doneMany"] as? String ?: "%d").replace("%d", count)
        val inbox = NotificationCompat.InboxStyle().setBigContentTitle(title)
        done.take(6).forEach { sbn ->
            val e = sbn.notification.extras
            val t = e.getCharSequence(Notification.EXTRA_TITLE) ?: ""
            val size = e.getCharSequence(Notification.EXTRA_TEXT)?.toString()?.substringBefore(" · ") ?: ""
            inbox.addLine(if (size.isEmpty()) t else "$t  ·  $size")
        }
        val n = NotificationCompat.Builder(context, CH_DONE)
            .setSmallIcon(R.drawable.ic_stat_shelf)
            .setColor(ACCENT)
            .setSubText(s["doneShort"] as? String)
            .setContentTitle(title)
            .setStyle(inbox)
            .setGroup(GROUP_DONE)
            .setGroupSummary(true)
            .setGroupAlertBehavior(NotificationCompat.GROUP_ALERT_CHILDREN)
            .setAutoCancel(true)
            .setContentIntent(openApp(context))
            .addAction(0, s["openLibrary"] as? String ?: "", openApp(context))
            .setVisibility(if (privateNames) NotificationCompat.VISIBILITY_PRIVATE else NotificationCompat.VISIBILITY_PUBLIC)
            .build()
        notify(context, DONE_SUMMARY_ID, n)
    }

    /** Arabic-Indic digits when the app's strings use them. */
    private fun digits(n: String, s: Map<*, *>): String {
        val arabic = (s["doneShort"] as? String)?.any { it in '\u0600'..'\u06FF' } == true
        return if (!arabic) n else n.map { if (it in '0'..'9') '\u0660' + (it - '0') else it }.joinToString("")
    }

    fun failed(context: Context, a: Map<*, *>) {
        BubbleService.markFailed()
        val s = a["strings"] as Map<*, *>
        val id = (a["id"] as Number).toInt()
        val n = NotificationCompat.Builder(context, CH_FAILED)
            .setSmallIcon(R.drawable.ic_stat_shelf)
            .setColor(RED)
            .setLargeIcon(tile(context, R.drawable.ic_n_fail, RED))
            .setSubText(s["failedShort"] as? String ?: s["failedTitle"] as String)
            .setContentTitle(cleanName(a["name"] as String))
            .setContentText(a["message"] as? String ?: "")
            .setStyle(NotificationCompat.BigTextStyle().bigText(a["message"] as? String ?: ""))
            .setContentIntent(openApp(context))
            .setAutoCancel(true)
            .addAction(0, s["retry"] as String, action(context, "retry", id))
            .addAction(0, (s["openApp"] as? String) ?: "رفّ", openApp(context))
            .setVisibility(if (privateNames) NotificationCompat.VISIBILITY_PRIVATE else NotificationCompat.VISIBILITY_PUBLIC)
            .build()
        notify(context, 20_000 + id, n)
    }

    private fun notify(context: Context, id: Int, n: Notification) {
        val nm = NotificationManagerCompat.from(context)
        if (!nm.areNotificationsEnabled()) return
        try {
            nm.notify(id, n)
        } catch (_: SecurityException) {
        }
    }
}
