package app.shelf.shelf

import android.app.AlarmManager
import android.app.PendingIntent
import android.app.job.JobInfo
import android.app.job.JobParameters
import android.app.job.JobScheduler
import android.app.job.JobService
import android.content.BroadcastReceiver
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Handler
import android.os.Looper
import android.provider.Settings

/**
 * Scheduled downloads (0.5): wakes Shelf when a deferred download may start.
 * The Dart engine decides everything; this only asks Android to start the
 * app's main engine (headless when the app is closed) at a time, when the
 * charger is connected, or when Wi-Fi is back.
 *
 * - A time: an exact alarm when SCHEDULE_EXACT_ALARM is allowed (which also
 *   lets the download service start from the background), else an inexact
 *   one that Android may move by a few minutes.
 * - The charger and Wi-Fi: JobScheduler constraints (what WorkManager uses
 *   underneath), persisted across reboots.
 */
object Wake {
    private const val PREFS = "shelf_wake"
    private const val KEY_AT = "at"
    private const val KEY_RESUME = "resume"
    const val ACTION = "app.shelf.WAKE"
    private const val JOB_CHARGE = 7301
    private const val JOB_NET = 7302

    fun canExact(context: Context): Boolean =
        context.getSystemService(AlarmManager::class.java).canScheduleExactAlarms()

    /** Opens "Alarms & reminders" for Shelf. */
    fun requestExact(context: Context) {
        val intent = Intent(Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM, Uri.parse("package:${context.packageName}"))
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        try { context.startActivity(intent) } catch (_: Throwable) {}
    }

    private fun alarmIntent(context: Context): PendingIntent = PendingIntent.getBroadcast(
        context, 7300,
        Intent(context, WakeReceiver::class.java).setAction(ACTION),
        PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
    )

    fun schedule(context: Context, at: Long?, charging: Boolean, unmetered: Boolean, resume: Boolean) {
        val app = context.applicationContext
        app.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit().apply {
            if (at == null) remove(KEY_AT) else putLong(KEY_AT, at)
            putBoolean(KEY_RESUME, resume)
        }.apply()
        setAlarm(app, at)
        val js = app.getSystemService(JobScheduler::class.java)
        val service = ComponentName(app, WakeJobService::class.java)
        js.cancel(JOB_CHARGE)
        js.cancel(JOB_NET)
        try {
            if (charging) {
                js.schedule(JobInfo.Builder(JOB_CHARGE, service).setRequiresCharging(true).setPersisted(true).build())
            }
            if (unmetered) {
                js.schedule(JobInfo.Builder(JOB_NET, service).setRequiredNetworkType(JobInfo.NETWORK_TYPE_UNMETERED).setPersisted(true).build())
            }
        } catch (_: Throwable) {
        }
    }

    private fun setAlarm(app: Context, at: Long?) {
        val am = app.getSystemService(AlarmManager::class.java)
        val pi = alarmIntent(app)
        am.cancel(pi)
        if (at == null) return
        try {
            if (am.canScheduleExactAlarms()) {
                am.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, pi)
            } else {
                am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, pi)
            }
        } catch (_: SecurityException) {
            am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, pi)
        }
    }

    /**
     * After a reboot: alarms are gone, so the saved one is set again, and
     * downloads that were going on start again (Shelf used to wait for the
     * app to be opened).
     */
    fun rearm(context: Context) {
        val app = context.applicationContext
        val prefs = app.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        if (prefs.getBoolean(KEY_RESUME, false)) wake(app)
        if (!prefs.contains(KEY_AT)) return
        val at = prefs.getLong(KEY_AT, 0L)
        // Missed while the phone was off: wake now.
        setAlarm(app, maxOf(at, System.currentTimeMillis() + 5_000L))
    }

    /** Starts the main engine if needed and tells Dart to look at the queue. */
    fun wake(context: Context) {
        Handler(Looper.getMainLooper()).post {
            try {
                ShelfBridge.wakeForSchedule(context.applicationContext)
            } catch (_: Throwable) {
            }
        }
    }
}

/** The alarm (time and night window). */
class WakeReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action == Wake.ACTION) Wake.wake(context)
    }
}

/** After a reboot: set the alarm again. */
class BootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action == Intent.ACTION_BOOT_COMPLETED ||
            intent.action == "android.intent.action.LOCKED_BOOT_COMPLETED") {
            Wake.rearm(context)
        }
    }
}

/**
 * The charger or Wi-Fi came: wake the engine and keep the job (and so the
 * process) alive for a while, so the downloads get going even when Android
 * doesn't let the download service start from the background.
 */
class WakeJobService : JobService() {
    private val handler = Handler(Looper.getMainLooper())

    override fun onStartJob(params: JobParameters): Boolean {
        Wake.wake(this)
        handler.postDelayed({ jobFinished(params, false) }, 9 * 60 * 1000L)
        return true
    }

    override fun onStopJob(params: JobParameters): Boolean {
        handler.removeCallbacksAndMessages(null)
        return false
    }
}
