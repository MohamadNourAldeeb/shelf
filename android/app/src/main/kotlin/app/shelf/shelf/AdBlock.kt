package app.shelf.shelf

import android.content.Context
import android.graphics.Bitmap
import android.net.http.SslError
import android.os.Handler
import android.os.Looper
import android.os.Message
import android.view.KeyEvent
import android.webkit.ClientCertRequest
import android.webkit.HttpAuthHandler
import android.webkit.RenderProcessGoneDetail
import android.webkit.SafeBrowsingResponse
import android.webkit.SslErrorHandler
import android.webkit.WebResourceError
import android.webkit.WebResourceRequest
import android.webkit.WebResourceResponse
import android.webkit.WebView
import android.webkit.WebViewClient
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugins.webviewflutter.WebViewFlutterAndroidExternalApi
import java.io.ByteArrayInputStream
import java.util.concurrent.Executors
import java.util.concurrent.atomic.AtomicInteger

/**
 * The in-app browser's ad blocker (George, 0.4.7). Requests to known ad and
 * tracker hosts (assets/adblock_hosts.txt: StevenBlack unified hosts + AdAway,
 * MIT / CC BY 3.0) get an empty answer; a page that tries to send the whole
 * tab to one of them (pop-under, redirect ads) is stopped.
 *
 * webview_flutter has no request hook, so the plugin's own WebViewClient is
 * wrapped: every call is passed on to it untouched, only
 * shouldInterceptRequest and shouldOverrideUrlLoading look at the host first.
 */
object AdBlock {
    @Volatile var enabled = true
    @Volatile private var hosts: Set<String> = emptySet()
    private var loading = false
    private val io = Executors.newSingleThreadExecutor()
    private val main = Handler(Looper.getMainLooper())

    /** Blocked requests per web view, since its page started. */
    private val counts = HashMap<Long, AtomicInteger>()

    fun load(context: Context) {
        synchronized(this) {
            if (loading) return
            loading = true
        }
        val app = context.applicationContext
        io.execute {
            try {
                val set = HashSet<String>(100_000)
                app.assets.open("adblock_hosts.txt").bufferedReader().useLines { lines ->
                    lines.forEach { if (it.isNotBlank()) set.add(it.trim()) }
                }
                hosts = set
            } catch (_: Exception) {
                // No list: nothing is blocked, the browser works as before.
            }
        }
    }

    /** The host or any parent domain is on the list. */
    fun blocked(host: String?): Boolean {
        if (!enabled || host.isNullOrEmpty()) return false
        val list = hosts
        if (list.isEmpty()) return false
        var h = host.lowercase()
        while (true) {
            if (list.contains(h)) return true
            val dot = h.indexOf('.')
            if (dot < 0 || dot == h.length - 1) return false
            h = h.substring(dot + 1)
            if (h.indexOf('.') < 0) return false // never a bare TLD
        }
    }

    fun count(id: Long): Int = synchronized(counts) { counts[id]?.get() ?: 0 }

    fun forget(id: Long) = synchronized(counts) { counts.remove(id) }

    private fun counter(id: Long) = synchronized(counts) { counts.getOrPut(id) { AtomicInteger() } }

    /**
     * Wraps the web view's client. The view is made by the plugin on another
     * message, so it may not exist yet: try again for a moment.
     */
    fun attach(engine: FlutterEngine, id: Long, context: Context, tries: Int = 0) {
        load(context)
        @Suppress("DEPRECATION")
        val view = WebViewFlutterAndroidExternalApi.getWebView(engine, id)
        if (view == null) {
            if (tries < 20) main.postDelayed({ attach(engine, id, context, tries + 1) }, 100)
            return
        }
        val current = view.webViewClient
        if (current is Guard) return
        view.webViewClient = Guard(current, counter(id))
    }

    private fun empty() = WebResourceResponse("text/plain", "utf-8", ByteArrayInputStream(ByteArray(0)))

    private class Guard(private val inner: WebViewClient, private val count: AtomicInteger) : WebViewClient() {

        override fun shouldInterceptRequest(view: WebView, request: WebResourceRequest): WebResourceResponse? {
            if (blocked(request.url.host)) {
                count.incrementAndGet()
                return empty()
            }
            return inner.shouldInterceptRequest(view, request)
        }

        override fun shouldOverrideUrlLoading(view: WebView, request: WebResourceRequest): Boolean {
            // A page sending the whole tab to an ad host: stay where we are.
            if (request.isForMainFrame && blocked(request.url.host)) {
                count.incrementAndGet()
                return true
            }
            return inner.shouldOverrideUrlLoading(view, request)
        }

        @Deprecated("Deprecated in Java")
        override fun shouldOverrideUrlLoading(view: WebView, url: String): Boolean {
            @Suppress("DEPRECATION")
            return inner.shouldOverrideUrlLoading(view, url)
        }

        override fun onPageStarted(view: WebView, url: String, favicon: Bitmap?) {
            count.set(0)
            inner.onPageStarted(view, url, favicon)
        }

        override fun onPageFinished(view: WebView, url: String) = inner.onPageFinished(view, url)
        override fun onPageCommitVisible(view: WebView, url: String) = inner.onPageCommitVisible(view, url)
        override fun onLoadResource(view: WebView, url: String) = inner.onLoadResource(view, url)
        override fun doUpdateVisitedHistory(view: WebView, url: String, isReload: Boolean) =
            inner.doUpdateVisitedHistory(view, url, isReload)

        override fun onReceivedError(view: WebView, request: WebResourceRequest, error: WebResourceError) =
            inner.onReceivedError(view, request, error)

        @Deprecated("Deprecated in Java")
        override fun onReceivedError(view: WebView, errorCode: Int, description: String?, failingUrl: String?) {
            @Suppress("DEPRECATION")
            inner.onReceivedError(view, errorCode, description, failingUrl)
        }

        override fun onReceivedHttpError(view: WebView, request: WebResourceRequest, errorResponse: WebResourceResponse) =
            inner.onReceivedHttpError(view, request, errorResponse)

        override fun onReceivedHttpAuthRequest(view: WebView, handler: HttpAuthHandler, host: String, realm: String) =
            inner.onReceivedHttpAuthRequest(view, handler, host, realm)

        override fun onReceivedSslError(view: WebView, handler: SslErrorHandler, error: SslError) =
            inner.onReceivedSslError(view, handler, error)

        override fun onReceivedClientCertRequest(view: WebView, request: ClientCertRequest) =
            inner.onReceivedClientCertRequest(view, request)

        override fun onReceivedLoginRequest(view: WebView, realm: String, account: String?, args: String) =
            inner.onReceivedLoginRequest(view, realm, account, args)

        override fun onFormResubmission(view: WebView, dontResend: Message, resend: Message) =
            inner.onFormResubmission(view, dontResend, resend)

        override fun onScaleChanged(view: WebView, oldScale: Float, newScale: Float) =
            inner.onScaleChanged(view, oldScale, newScale)

        override fun onUnhandledKeyEvent(view: WebView, event: KeyEvent) = inner.onUnhandledKeyEvent(view, event)
        override fun shouldOverrideKeyEvent(view: WebView, event: KeyEvent) = inner.shouldOverrideKeyEvent(view, event)

        override fun onRenderProcessGone(view: WebView, detail: RenderProcessGoneDetail) =
            inner.onRenderProcessGone(view, detail)

        override fun onSafeBrowsingHit(view: WebView, request: WebResourceRequest, threatType: Int, callback: SafeBrowsingResponse) =
            inner.onSafeBrowsingHit(view, request, threatType, callback)
    }
}
