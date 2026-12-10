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
        nm.createNotificationChannel(NotificationChannel(CH_DONE, "التنزيلات الخالصة", NotificationManager.IMPORTANCE_DEFAULT))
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

    fun active(context: Context, items: List<Map<String, Any?>>, s: Map<String, String>, ongoing: Boolean = true): Notification {
        val running = items.filter { it["state"] == "running" }
        val b = NotificationCompat.Builder(context, CH_ACTIVE)
            .setSmallIcon(R.drawable.ic_stat_shelf)
            .setColor(ACCENT)
            .setOnlyAlertOnce(true)
            .setSilent(true)
            .setOngoing(ongoing)
            .setContentIntent(openApp(context))
            // Show at once: Android otherwise holds a foreground-service
            // notification back for up to 10 seconds.
            .setForegroundServiceBehavior(NotificationCompat.FOREGROUND_SERVICE_IMMEDIATE)
            .setCategory(NotificationCompat.CATEGORY_PROGRESS)
            .setSubText(s["channelActive"])
            .setVisibility(if (privateNames) NotificationCompat.VISIBILITY_PRIVATE else NotificationCompat.VISIBILITY_PUBLIC)
        if (items.size == 1) {
            val it = items[0]
            b.setContentTitle(it["name"] as? String ?: "")
                .setContentText(it["text"] as? String ?: "")
            val fraction = (it["fraction"] as? Number)?.toDouble()
            if (it["state"] == "running") b.setProgress(1000, ((fraction ?: 0.0) * 1000).toInt(), fraction == null)
            val id = (it["id"] as Number).toInt()
            if (it["state"] == "running") {
                b.addAction(0, s["pause"], action(context, "pause", id))
                b.addAction(0, s["cancel"], action(context, "cancel", id))
            }
        } else {
            val title = if (running.isEmpty()) s["allPaused"] else (s["downloadingMany"] ?: "%d").replace("%d", running.size.toString())
            b.setContentTitle(title)
            s["summary"]?.takeIf { it.isNotEmpty() && running.isNotEmpty() }?.let { b.setContentText(it) }
            val inbox = NotificationCompat.InboxStyle()
            s["summary"]?.takeIf { it.isNotEmpty() && running.isNotEmpty() }?.let { inbox.setSummaryText(it) }
            items.take(5).forEach { inbox.addLine("${it["name"]} · ${it["text"]}") }
            b.setStyle(inbox)
            var done = 0L; var total = 0L
            running.forEach { r -> (r["total"] as? Number)?.let { total += it.toLong(); done += (r["downloaded"] as Number).toLong() } }
            if (running.isNotEmpty()) b.setProgress(1000, if (total > 0) (done * 1000 / total).toInt() else 0, total == 0L)
            if (running.isNotEmpty()) b.addAction(0, s["pauseAll"], action(context, "pauseAll", null))
            else b.addAction(0, s["resumeAll"], action(context, "resumeAll", null))
        }
        if (privateNames) {
            b.setPublicVersion(
                NotificationCompat.Builder(context, CH_ACTIVE).setSmallIcon(R.drawable.ic_stat_shelf).setContentTitle("رفّ").build(),
            )
        }
        return b.build()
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
        val n = NotificationCompat.Builder(context, CH_DONE)
            .setSmallIcon(R.drawable.ic_stat_shelf)
            .setColor(ACCENT)
            .setContentTitle(s["completedTitle"] as String)
            .setContentText("${a["name"]} · ${a["detail"]}")
            .setContentIntent(play)
            .setAutoCancel(true)
            .setGroup("done")
            .addAction(0, s["share"] as String, share)
            .setVisibility(if (privateNames) NotificationCompat.VISIBILITY_PRIVATE else NotificationCompat.VISIBILITY_PUBLIC)
            .build()
        notify(context, 10_000 + id, n)
    }

    fun failed(context: Context, a: Map<*, *>) {
        BubbleService.markFailed()
        val s = a["strings"] as Map<*, *>
        val id = (a["id"] as Number).toInt()
        val n = NotificationCompat.Builder(context, CH_FAILED)
            .setSmallIcon(R.drawable.ic_stat_shelf)
            .setColor(ACCENT)
            .setContentTitle(s["failedTitle"] as String)
            .setContentText("${a["name"]}: ${a["message"]}")
            .setContentIntent(openApp(context))
            .setAutoCancel(true)
            .addAction(0, s["retry"] as String, action(context, "retry", id))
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
