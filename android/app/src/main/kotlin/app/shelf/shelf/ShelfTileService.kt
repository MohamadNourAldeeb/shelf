package app.shelf.shelf

import android.app.PendingIntent
import android.app.StatusBarManager
import android.content.ComponentName
import android.content.Context
import android.graphics.drawable.Icon
import android.os.Build
import android.service.quicksettings.TileService

/** FR-5a: Quick Settings tile "Download a link" opens the add sheet. */
class ShelfTileService : TileService() {

    override fun onClick() {
        val intent = OverlayActivity.intent(this, "tile")
        if (Build.VERSION.SDK_INT >= 34) {
            val pending = PendingIntent.getActivity(this, 0, intent, PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
            startActivityAndCollapse(pending)
        } else {
            @Suppress("DEPRECATION")
            startActivityAndCollapse(intent)
        }
    }

    companion object {
        /** Android 13+: the system asks the user to add the tile. */
        fun requestAdd(context: Context) {
            if (Build.VERSION.SDK_INT < 33) return
            val sbm = context.getSystemService(StatusBarManager::class.java) ?: return
            sbm.requestAddTileService(
                ComponentName(context, ShelfTileService::class.java),
                context.getString(R.string.tile_label),
                Icon.createWithResource(context, R.drawable.ic_stat_shelf),
                context.mainExecutor,
            ) { }
        }
    }
}
