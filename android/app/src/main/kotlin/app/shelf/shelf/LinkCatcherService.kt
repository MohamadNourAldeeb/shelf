package app.shelf.shelf

import android.accessibilityservice.AccessibilityService
import android.content.ComponentName
import android.content.Context
import android.provider.Settings
import android.view.accessibility.AccessibilityEvent
import android.view.accessibility.AccessibilityNodeInfo

/**
 * Optional helper for the floating bubble (George, 0.3.6): when he taps the
 * bubble, read the address of the page that is open in the browser, so he
 * does not have to copy it first. Off until he turns it on in Android's
 * Accessibility settings. It reads nothing on its own: only at the moment
 * the bubble is tapped, only the address bar, and nothing leaves the phone.
 */
class LinkCatcherService : AccessibilityService() {

    override fun onServiceConnected() {
        super.onServiceConnected()
        instance = this
    }

    private val handler = android.os.Handler(android.os.Looper.getMainLooper())
    private var lastPop = 0L

    /**
     * YouTube, Facebook, Instagram and the like show no address. There the
     * signal is him pressing "Copy link" in the app's share panel: right
     * after it, the add sheet opens over that app and takes the link from
     * the clipboard (only a focused window may read it, and the sheet is
     * one). If what was copied is not a link, the sheet closes at once.
     */
    override fun onAccessibilityEvent(event: AccessibilityEvent?) {
        try {
            if (event == null || event.eventType != AccessibilityEvent.TYPE_VIEW_CLICKED) return
            if (event.packageName?.toString() == packageName) return
            val sb = StringBuilder()
            for (t in event.text) sb.append(t).append(' ')
            event.contentDescription?.let { sb.append(it).append(' ') }
            if (sb.isBlank()) collect(try { event.source } catch (_: Throwable) { null }, 0, sb)
            if (!isCopyLink(sb.toString())) return
            val now = android.os.SystemClock.elapsedRealtime()
            if (now - lastPop < 2000) return
            lastPop = now
            // Give the app a moment to put the link on the clipboard.
            handler.postDelayed({
                try {
                    startActivity(OverlayActivity.intent(this, "copied"))
                } catch (_: Throwable) {
                }
            }, 400)
        } catch (_: Throwable) {
        }
    }

    private fun collect(node: AccessibilityNodeInfo?, depth: Int, out: StringBuilder) {
        if (node == null || depth > 3) return
        node.text?.let { out.append(it).append(' ') }
        node.contentDescription?.let { out.append(it).append(' ') }
        for (i in 0 until node.childCount) collect(try { node.getChild(i) } catch (_: Throwable) { null }, depth + 1, out)
    }

    override fun onInterrupt() {}

    override fun onUnbind(intent: android.content.Intent?): Boolean {
        if (instance === this) instance = null
        return super.onUnbind(intent)
    }

    override fun onDestroy() {
        handler.removeCallbacksAndMessages(null)
        if (instance === this) instance = null
        super.onDestroy()
    }

    private fun read(): String? {
        val root = try { rootInActiveWindow } catch (_: Throwable) { null } ?: return null
        val pkg = root.packageName?.toString() ?: return null
        if (pkg == packageName) return null
        // Known address bars first.
        for (id in BAR_IDS) {
            val nodes = try { root.findAccessibilityNodeInfosByViewId("$pkg:id/$id") } catch (_: Throwable) { null } ?: continue
            for (n in nodes) clean(n.text)?.let { return it }
        }
        // Unknown browser: the first text field that holds an address.
        return scan(root, 0, intArrayOf(0))
    }

    private fun scan(node: AccessibilityNodeInfo?, depth: Int, seen: IntArray): String? {
        if (node == null || depth > 14 || seen[0] > 400) return null
        seen[0]++
        val cls = node.className?.toString() ?: ""
        if (cls.endsWith("EditText")) clean(node.text)?.let { return it }
        // Web pages are huge and never hold the address bar.
        if (cls.endsWith("WebView")) return null
        for (i in 0 until node.childCount) {
            val child = try { node.getChild(i) } catch (_: Throwable) { null }
            scan(child, depth + 1, seen)?.let { return it }
        }
        return null
    }

    companion object {
        @Volatile
        private var instance: LinkCatcherService? = null

        /** Chrome and Chromium browsers, Firefox, Samsung, Opera, DuckDuckGo, Mi Browser. */
        private val BAR_IDS = listOf(
            "url_bar", "mozac_browser_toolbar_url_view", "url_bar_title", "location_bar_edit_text",
            "url_field", "omnibarTextInput", "address_bar_edit_text", "search_text", "url",
        )

        private val COPY_LINK = listOf("copy link", "copy url", "copy video url", "نسخ الرابط", "نسخ رابط", "انسخ الرابط")
        private val COPY_ONLY = setOf("copy", "نسخ")

        /** Whether the pressed button's label means "copy the link". */
        fun isCopyLink(label: String): Boolean {
            val t = label.trim().lowercase()
            if (t.isEmpty() || t.length > 80) return false
            return COPY_ONLY.contains(t) || COPY_LINK.any { t.contains(it) }
        }

        private val HOST = Regex("^[\\w-]+(\\.[\\w-]+)+(:\\d+)?([/?#]\\S*)?$")

        /** An address as the bar shows it ("youtube.com/watch?v=…") into a full link, or null. */
        fun clean(text: CharSequence?): String? {
            val t = text?.toString()?.trim() ?: return null
            if (t.isEmpty() || t.length > 2000 || t.contains(' ')) return null
            if (t.startsWith("http://") || t.startsWith("https://")) return t
            return if (HOST.matches(t)) "https://$t" else null
        }

        /** The link of the page on screen, or null when off or nothing found. Never throws. */
        fun currentUrl(): String? = try { instance?.read() } catch (_: Throwable) { null }

        fun isEnabled(context: Context): Boolean {
            if (instance != null) return true
            val on = Settings.Secure.getString(context.contentResolver, Settings.Secure.ENABLED_ACCESSIBILITY_SERVICES) ?: return false
            val me = ComponentName(context, LinkCatcherService::class.java)
            return on.split(':').any { ComponentName.unflattenFromString(it) == me }
        }
    }
}
