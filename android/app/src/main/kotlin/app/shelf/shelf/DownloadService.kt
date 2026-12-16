package app.shelf.shelf

import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.IBinder
import androidx.core.app.ServiceCompat

/**
 * Foreground service that keeps the process (and the cached Flutter engine
 * running the Dart download engine) alive while downloads are active
 * (FR-17). It does no networking itself; it only owns the ongoing
 * notification. Stopped as soon as nothing is running (NFR-3).
 *
 * Android requires startForeground() within seconds of
 * startForegroundService(), even if we want it stopped again by then (a
 * fast site download). Calling stopService() first crashes the app
 * ("did not then call startForeground"), so a stop requested before the
 * service is up is remembered and done after startForeground().
 */
class DownloadService : Service() {

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        instance = this
    }

    override fun onDestroy() {
        instance = null
        releaseLocks()
        super.onDestroy()
    }

    // Keep the CPU and Wi-Fi awake while downloads run with the screen off
    // or the app in the background; released as soon as nothing is active.
    private var wakeLock: android.os.PowerManager.WakeLock? = null
    private var wifiLock: android.net.wifi.WifiManager.WifiLock? = null

    private fun acquireLocks() {
        try {
            if (wakeLock == null) {
                wakeLock = (getSystemService(Context.POWER_SERVICE) as android.os.PowerManager)
                    .newWakeLock(android.os.PowerManager.PARTIAL_WAKE_LOCK, "shelf:downloads").apply { setReferenceCounted(false) }
            }
            // Safety limit; renewed on every start while downloads go on.
            wakeLock?.acquire(60 * 60 * 1000L)
            if (wifiLock == null) {
                wifiLock = (applicationContext.getSystemService(Context.WIFI_SERVICE) as android.net.wifi.WifiManager)
                    .createWifiLock(android.net.wifi.WifiManager.WIFI_MODE_FULL_HIGH_PERF, "shelf:downloads").apply { setReferenceCounted(false) }
            }
            wifiLock?.acquire()
        } catch (_: Throwable) {
        }
    }

    private fun releaseLocks() {
        try { wakeLock?.takeIf { it.isHeld }?.release() } catch (_: Throwable) {}
        try { wifiLock?.takeIf { it.isHeld }?.release() } catch (_: Throwable) {}
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val notification = Notifications.active(this, lastItems, lastStrings)
        try {
            ServiceCompat.startForeground(this, Notifications.ACTIVE_ID, notification, ServiceInfo.FOREGROUND_SERVICE_TYPE_DATA_SYNC)
        } catch (e: Exception) {
            // Not allowed now (e.g. dataSync budget used up): post it plainly.
            Notifications.postActive(this, lastItems, lastStrings)
        }
        if (pendingStop) finish() else acquireLocks()
        return START_NOT_STICKY
    }

    private fun finish() {
        pendingStop = false
        running = false
        releaseLocks()
        // Nothing left: take the progress notification away with the
        // service. Paused/waiting items keep a plain one (FR-18a).
        val keep = lastItems.isNotEmpty()
        ServiceCompat.stopForeground(this, if (keep) ServiceCompat.STOP_FOREGROUND_DETACH else ServiceCompat.STOP_FOREGROUND_REMOVE)
        stopSelf()
        val app = applicationContext
        afterStop(app)
        // Some phones (seen on HyperOS) re-show the last progress after the
        // service stops; settle it once more a moment later.
        android.os.Handler(android.os.Looper.getMainLooper()).postDelayed({ if (!running) afterStop(app) }, 800)
    }

    /** Android 15+: dataSync has a daily time budget. Pause cleanly. */
    override fun onTimeout(startId: Int, fgsType: Int) {
        ShelfBridge.onNotificationAction("pauseAll", null)
        finish()
    }

    companion object {
        @Volatile private var running = false
        @Volatile private var pendingStop = false
        private var lastRenew = 0L
        @Volatile private var instance: DownloadService? = null
        private var lastItems: List<Map<String, Any?>> = emptyList()
        private var lastStrings: Map<String, String> = emptyMap()

        @Suppress("UNCHECKED_CAST")
        fun update(context: Context, items: List<*>, strings: Map<*, *>) {
            lastItems = items as List<Map<String, Any?>>
            lastStrings = strings as Map<String, String>
            val anyActive = lastItems.any { it["state"] == "running" || it["state"] == "queued" }
            var total = 0L; var done = 0L
            lastItems.filter { it["state"] == "running" }.forEach { r ->
                (r["total"] as? Number)?.let { total += it.toLong(); done += (r["downloaded"] as? Number)?.toLong() ?: 0L }
            }
            BubbleService.setProgress(if (anyActive && total > 0) done.toFloat() / total else if (anyActive) 0f else -1f)
            ShelfWidgets.onDownloads(context, lastItems)

            if (anyActive) {
                pendingStop = false
                if (!running) {
                    running = try {
                        context.startForegroundService(Intent(context, DownloadService::class.java))
                        true
                    } catch (_: Exception) {
                        // Not allowed from the background on Android 12+;
                        // downloads still run while the process lives.
                        false
                    }
                }
                Notifications.postActive(context, lastItems, lastStrings)
                // Renew the one-hour wake lock about every ten minutes.
                val now = android.os.SystemClock.elapsedRealtime()
                if (now - lastRenew > 10 * 60 * 1000L) {
                    lastRenew = now
                    instance?.acquireLocks()
                }
            } else if (running) {
                val service = instance
                if (service != null) service.finish() else pendingStop = true
            } else {
                afterStop(context)
            }
        }

        /** Paused / waiting items keep a silent notification (FR-18a). */
        private fun afterStop(context: Context) {
            if (lastItems.isNotEmpty()) Notifications.postActive(context, lastItems, lastStrings, ongoing = false)
            else Notifications.cancelActive(context)
        }
    }
}
