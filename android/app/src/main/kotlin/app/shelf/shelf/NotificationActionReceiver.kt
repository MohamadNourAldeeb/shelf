package app.shelf.shelf

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/** Pause / Cancel / Retry / Pause all from notifications → Dart engine. */
class NotificationActionReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val action = intent.getStringExtra("action") ?: return
        val id = intent.getIntExtra("id", -1).takeIf { it >= 0 }
        ShelfBridge.onNotificationAction(action, id)
    }
}
