package app.shelf.shelf

import android.content.Context
import android.content.Intent
import androidx.core.content.pm.ShortcutInfoCompat
import androidx.core.content.pm.ShortcutManagerCompat
import androidx.core.graphics.drawable.IconCompat

/**
 * Publishes the sharing shortcut that lets Android show رف in the top row of
 * the share sheet (George, 0.3.6). Android decides the order itself and
 * moves it up the more it is used; pushing it again after each share counts
 * as a use.
 */
object ShareShortcut {
    private const val ID = "shelf-share"
    const val CATEGORY = "app.shelf.category.SHARE_TARGET"

    fun push(context: Context) {
        try {
            val app = context.applicationContext
            val intent = Intent(app, OverlayActivity::class.java)
                .setAction("app.shelf.action.ADD")
                .putExtra(OverlayActivity.EXTRA_SOURCE, "tile")
            val shortcut = ShortcutInfoCompat.Builder(app, ID)
                .setShortLabel(app.getString(R.string.share_shortcut))
                .setLongLabel(app.getString(R.string.share_shortcut))
                .setIcon(IconCompat.createWithResource(app, R.mipmap.ic_launcher))
                .setIntent(intent)
                .setLongLived(true)
                .setCategories(setOf(CATEGORY))
                .build()
            ShortcutManagerCompat.pushDynamicShortcut(app, shortcut)
        } catch (_: Throwable) {
            // A launcher without shortcuts: sharing still works the normal way.
        }
    }
}
