package app.shelf.shelf

import android.Manifest
import android.app.Activity
import android.content.ClipDescription
import android.content.ClipboardManager
import android.content.ContentValues
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.icu.text.NumberingSystem
import android.media.MediaMetadataRetriever
import android.net.ConnectivityManager
import android.net.Network
import android.net.NetworkCapabilities
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.os.Handler
import android.os.Looper
import android.os.StatFs
import android.provider.MediaStore
import android.provider.Settings
import com.ryanheise.audioservice.AudioServicePlugin
import android.view.WindowManager
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.lang.ref.WeakReference
import java.util.Locale
import java.util.concurrent.Executors

/**
 * Everything Dart's AndroidBridge calls. One instance per process; the
 * engine outlives activities (it's cached by audio_service), so the
 * activity reference is weak and refreshed on each attach.
 */
object ShelfBridge {
    private const val CHANNEL = "app.shelf/bridge"
    private const val NETWORK = "app.shelf/network"

    private var channel: MethodChannel? = null
    private var mainEngine: FlutterEngine? = null
    private var overlayChannel: MethodChannel? = null
    private var overlay = WeakReference<OverlayActivity>(null)
    private var activity = WeakReference<Activity>(null)
    private lateinit var app: Context
    private val main = Handler(Looper.getMainLooper())
    private val io = Executors.newSingleThreadExecutor()
    private var initialShared: String? = null
    private var networkCallback: ConnectivityManager.NetworkCallback? = null

    /**
     * Binds the main engine (once per engine). [act] is null when the engine
     * runs headless, started by the overlay, the tile or the bubble.
     */
    fun attach(engine: FlutterEngine, act: Activity?, context: Context = act!!) {
        app = context.applicationContext
        CrashLog.install(app)
        if (act != null) activity = WeakReference(act)
        if (mainEngine === engine) return
        mainEngine = engine
        val messenger = engine.dartExecutor.binaryMessenger
        channel = MethodChannel(messenger, CHANNEL).also { it.setMethodCallHandler(::onCall) }
        EventChannel(messenger, NETWORK).setStreamHandler(object : EventChannel.StreamHandler {
            override fun onListen(arguments: Any?, events: EventChannel.EventSink) = startNetwork(events)
            override fun onCancel(arguments: Any?) = stopNetwork()
        })
        Notifications.ensureChannels(app)
    }

    /** Starts the cached main engine (running main()) if it isn't running. */
    fun ensureMainEngine(context: Context) {
        if (mainEngine != null) return
        attach(AudioServicePlugin.getFlutterEngine(context.applicationContext), null, context)
    }

    /** The overlay's own engine: overlay methods first, then the shared ones. */
    fun attachOverlay(engine: FlutterEngine, act: OverlayActivity) {
        app = act.applicationContext
        overlay = WeakReference(act)
        overlayChannel = MethodChannel(engine.dartExecutor.binaryMessenger, CHANNEL).also {
            it.setMethodCallHandler { call, result ->
                when (call.method) {
                    "overlayIntent" -> result.ok(act.payload())
                    "finishOverlay" -> { overlay.get()?.finish(); result.ok(null) }
                    // "Open in Shelf's browser" from the share sheet: start the
                    // main activity with a marked text; Dart opens the tab.
                    "openInShelfBrowser" -> {
                        val ctx = overlay.get() ?: app
                        val open = Intent(ctx, MainActivity::class.java).apply {
                            action = Intent.ACTION_SEND
                            type = "text/plain"
                            putExtra(Intent.EXTRA_TEXT, "shelf-browse:" + call.argument<String>("url")!!)
                            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
                        }
                        ctx.startActivity(open)
                        overlay.get()?.finish()
                        result.ok(null)
                    }
                    "queueChanged" -> {
                        ensureMainEngine(act)
                        main.post { channel?.safeInvoke("queueChanged", null) }
                        result.ok(null)
                    }
                    "takeInitialSharedText" -> result.ok(null)
                    "setSecure" -> result.ok(true)
                    // Shares are where most downloads start: ask here too.
                    "requestNotifications" -> result.ok(requestNotifications(act))
                    else -> onCall(call, result)
                }
            }
        }
    }

    fun detachOverlay(act: OverlayActivity) {
        if (overlay.get() === act) {
            overlay.clear()
            overlayChannel = null
        }
    }

    fun detachActivity(act: Activity) {
        if (activity.get() === act) activity.clear()
    }

    fun onSharedText(text: String, initial: Boolean) {
        if (initial || channel == null) initialShared = text
        else channel?.safeInvoke("sharedText", text)
    }

    /** Notification button pressed (from NotificationActionReceiver). */
    fun onNotificationAction(action: String, id: Int?) {
        main.post { channel?.safeInvoke("notificationAction", mapOf("action" to action, "id" to id)) }
    }

    private fun onCall(call: MethodCall, result: MethodChannel.Result) {
        if (SiteEngine.handles(call.method)) {
            SiteEngine.onCall(app, call, result) { p -> channel?.safeInvoke("siteProgress", p) }
            return
        }
        try {
            when (call.method) {
                "takeInitialSharedText" -> result.ok(initialShared.also { initialShared = null })
                "publish" -> background(result) {
                    publish(call.argument("path")!!, call.argument("name")!!, call.argument("mime")!!, call.argument("kind")!!, call.argument("root"), call.argument("platform"))
                }
                "exists" -> background(result) { exists(Uri.parse(call.argument("uri"))) }
                "delete" -> background(result) { app.contentResolver.delete(Uri.parse(call.argument("uri")), null, null); null }
                "rename" -> background(result) {
                    val values = ContentValues().apply { put(MediaStore.MediaColumns.DISPLAY_NAME, call.argument<String>("name")) }
                    app.contentResolver.update(Uri.parse(call.argument("uri")), values, null, null); null
                }
                "open" -> result.ok(open(Uri.parse(call.argument("uri")), call.argument("mime") ?: "*/*"))
                "share" -> { share(call.argument<List<String>>("uris")!!, call.argument<List<String>>("mimes")!!); result.ok(null) }
                "freeBytes" -> result.ok(StatFs(Environment.getExternalStorageDirectory().path).availableBytes)
                "duration" -> background(result) { duration(Uri.parse(call.argument("uri"))) }
                "extractAudio" -> background(result) {
                    AudioCopy.extract(app, Uri.parse(call.argument<String>("uri")!!), call.argument<String>("out")!!)
                }
                "network" -> result.ok(currentNetwork())
                "clipboardHint" -> result.ok(clipboardHint())
                "arabicDigits" -> result.ok(arabicDigits(call.argument("lang") ?: "ar"))
                "updateActive" -> { DownloadService.update(app, call.argument("items")!!, call.argument("strings")!!); result.ok(null) }
                "notifyCompleted" -> { Notifications.completed(app, call.arguments as Map<*, *>); result.ok(null) }
                "notifyFailed" -> { Notifications.failed(app, call.arguments as Map<*, *>); result.ok(null) }
                "requestNotifications" -> result.ok(requestNotifications())
                "setSecure" -> { setSecure(call.argument("secure") ?: false); result.ok(null) }
                "setBrightness" -> {
                    // Video player swipe: this window only, null hands it back to the system.
                    val value = call.argument<Double>("value")
                    activity.get()?.window?.let { w ->
                        val attrs = w.attributes
                        attrs.screenBrightness = value?.toFloat()?.coerceIn(0.01f, 1f) ?: WindowManager.LayoutParams.BRIGHTNESS_OVERRIDE_NONE
                        w.attributes = attrs
                    }
                    result.ok(null)
                }
                "currentBrightness" -> {
                    val own = activity.get()?.window?.attributes?.screenBrightness ?: -1f
                    val level = if (own >= 0f) own.toDouble() else try {
                        (Settings.System.getInt(app.contentResolver, Settings.System.SCREEN_BRIGHTNESS) / 255.0).coerceIn(0.0, 1.0)
                    } catch (_: Throwable) { 0.5 }
                    result.ok(level)
                }
                "lastCrash" -> result.ok(listOfNotNull(CrashLog.read(app), SiteEngine.lastFastError?.let { "Fast path (NewPipe) fell back to yt-dlp: $it" }).joinToString("\n\n").ifBlank { null })
                "clearCrash" -> { CrashLog.clear(app); SiteEngine.lastFastError = null; result.ok(null) }
                "canDrawOverlays" -> result.ok(Settings.canDrawOverlays(app))
                "requestOverlayPermission" -> {
                    val intent = Intent(Settings.ACTION_MANAGE_OVERLAY_PERMISSION, Uri.parse("package:${app.packageName}"))
                        .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                    (activity.get() ?: app).startActivity(intent)
                    result.ok(null)
                }
                "linkCatcherOn" -> result.ok(LinkCatcherService.isEnabled(app))
                "openLinkCatcherSettings" -> {
                    val intent = Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                    (activity.get() ?: app).startActivity(intent)
                    result.ok(null)
                }
                "setBubble" -> {
                    if (call.argument<Boolean>("enabled") == true) BubbleService.start(app) else BubbleService.stop(app)
                    result.ok(null)
                }
                "requestAddTile" -> { ShelfTileService.requestAdd(app); result.ok(null) }
                else -> result.notImplemented()
            }
        } catch (e: Exception) {
            result.fail("bridge", e.toString())
        }
    }

    private fun <T> background(result: MethodChannel.Result, block: () -> T) {
        io.execute {
            try {
                val v = block()
                main.post { result.ok(v) }
            } catch (e: Exception) {
                main.post { result.fail("bridge", e.toString()) }
            }
        }
    }

    // ---- storage (D5, NFR-5) -------------------------------------------

    /**
     * Copies the finished partial into Music/Shelf, Movies/Shelf,
     * Pictures/Shelf or Download/Shelf (images and regular files, 0.4.0) through a
     * pending MediaStore entry, then deletes the partial. MediaStore picks
     * a " (1)" suffix if the name exists (FR-9).
     */
    /** A name safe as one folder in a MediaStore relative path. */
    private fun safeFolder(s: String): String {
        val out = s.replace(Regex("[\\\\/:*?\"<>|\\x00-\\x1F]"), "").trim(' ', '.')
        return if (out.isEmpty()) "Shelf" else out.take(60)
    }

    // Default: Movies/Shelf/YouTube, Music/Shelf/YouTube, Pictures/Shelf, Download/Shelf.
    // A chosen folder lives under Download (the one place MediaStore lets
    // every kind share a folder): Download/<root>/Videos/YouTube, .../Audio/YouTube.
    private fun publish(path: String, name: String, mime: String, kind: String, root: String?, platform: String?): String {
        val volume = MediaStore.VOLUME_EXTERNAL_PRIMARY
        val sub = if ((kind == "video" || kind == "audio") && !platform.isNullOrBlank()) "/" + safeFolder(platform) else ""
        val (collection, folder) = if (!root.isNullOrBlank()) {
            val kindFolder = when (kind) { "audio" -> "Audio"; "image" -> "Images"; "file" -> "Files"; else -> "Videos" }
            val rootPath = root.split('/').filter { it.isNotBlank() }.joinToString("/") { safeFolder(it) }
            MediaStore.Downloads.getContentUri(volume) to "${Environment.DIRECTORY_DOWNLOADS}/$rootPath/$kindFolder$sub"
        } else when (kind) {
            "audio" -> MediaStore.Audio.Media.getContentUri(volume) to "${Environment.DIRECTORY_MUSIC}/Shelf$sub"
            "image" -> MediaStore.Images.Media.getContentUri(volume) to "${Environment.DIRECTORY_PICTURES}/Shelf"
            "file" -> MediaStore.Downloads.getContentUri(volume) to "${Environment.DIRECTORY_DOWNLOADS}/Shelf"
            else -> MediaStore.Video.Media.getContentUri(volume) to "${Environment.DIRECTORY_MOVIES}/Shelf$sub"
        }
        val values = ContentValues().apply {
            put(MediaStore.MediaColumns.DISPLAY_NAME, name)
            put(MediaStore.MediaColumns.MIME_TYPE, if (mime.endsWith("/*")) null else mime)
            put(MediaStore.MediaColumns.RELATIVE_PATH, folder)
            put(MediaStore.MediaColumns.IS_PENDING, 1)
        }
        val resolver = app.contentResolver
        val uri = resolver.insert(collection, values) ?: throw IllegalStateException("MediaStore insert failed")
        try {
            val source = File(path)
            resolver.openOutputStream(uri, "w")!!.use { out ->
                source.inputStream().use { it.copyTo(out, 256 * 1024) }
            }
            resolver.update(uri, ContentValues().apply { put(MediaStore.MediaColumns.IS_PENDING, 0) }, null, null)
            source.delete()
            return uri.toString()
        } catch (e: Exception) {
            resolver.delete(uri, null, null)
            throw e
        }
    }

    private fun exists(uri: Uri): Boolean = try {
        app.contentResolver.query(uri, arrayOf(MediaStore.MediaColumns._ID), null, null, null)?.use { it.count > 0 } ?: false
    } catch (_: Exception) {
        false
    }

    private fun duration(uri: Uri): Int? = try {
        MediaMetadataRetriever().run {
            setDataSource(app, uri)
            val d = extractMetadata(MediaMetadataRetriever.METADATA_KEY_DURATION)?.toIntOrNull()
            release()
            d
        }
    } catch (_: Exception) {
        null
    }

    // ---- open / share (FR-40, FR-41) ------------------------------------

    private fun open(uri: Uri, mime: String): Boolean {
        val intent = Intent(Intent.ACTION_VIEW).apply {
            setDataAndType(uri, mime)
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_ACTIVITY_NEW_TASK)
        }
        return try {
            (activity.get() ?: app).startActivity(intent); true
        } catch (_: Exception) {
            false
        }
    }

    private fun share(uris: List<String>, mimes: List<String>) {
        val parsed = ArrayList(uris.map(Uri::parse))
        val type = mimes.distinct().singleOrNull() ?: "*/*"
        val send = if (parsed.size == 1) Intent(Intent.ACTION_SEND).apply { putExtra(Intent.EXTRA_STREAM, parsed[0]) }
        else Intent(Intent.ACTION_SEND_MULTIPLE).apply { putParcelableArrayListExtra(Intent.EXTRA_STREAM, parsed) }
        send.type = type
        send.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        val chooser = Intent.createChooser(send, null).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        (activity.get() ?: app).startActivity(chooser)
    }

    // ---- network (FR-25, NFR-4) -----------------------------------------

    private fun currentNetwork(): Map<String, Boolean> {
        val cm = app.getSystemService(ConnectivityManager::class.java)
        val caps = cm.getNetworkCapabilities(cm.activeNetwork)
        return statusOf(caps)
    }

    /** "Wi-Fi only" means unmetered, so a phone hotspot counts as metered. */
    private fun statusOf(caps: NetworkCapabilities?): Map<String, Boolean> {
        val online = caps?.hasCapability(NetworkCapabilities.NET_CAPABILITY_VALIDATED) == true ||
            caps?.hasCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET) == true
        val metered = caps?.hasCapability(NetworkCapabilities.NET_CAPABILITY_NOT_METERED) != true
        return mapOf("online" to online, "metered" to metered)
    }

    private fun startNetwork(events: EventChannel.EventSink) {
        val cm = app.getSystemService(ConnectivityManager::class.java)
        val cb = object : ConnectivityManager.NetworkCallback() {
            override fun onCapabilitiesChanged(network: Network, caps: NetworkCapabilities) {
                main.post { try { events.success(statusOf(caps)) } catch (_: Throwable) {} }
            }
            override fun onLost(network: Network) {
                main.post { try { events.success(currentNetwork()) } catch (_: Throwable) {} }
            }
        }
        networkCallback = cb
        cm.registerDefaultNetworkCallback(cb)
    }

    private fun stopNetwork() {
        networkCallback?.let { app.getSystemService(ConnectivityManager::class.java).unregisterNetworkCallback(it) }
        networkCallback = null
    }

    // ---- clipboard (FR-5) -----------------------------------------------

    /** Classification only: never reads the clip, so no system toast. */
    private fun clipboardHint(): Map<String, Any?> {
        val cm = app.getSystemService(ClipboardManager::class.java)
        val desc = cm.primaryClipDescription ?: return mapOf("hasUrl" to false)
        val looksLikeText = desc.hasMimeType(ClipDescription.MIMETYPE_TEXT_PLAIN)
        // getConfidenceScore throws until classification is complete
        // (crash report 0.3.7): only ask once it is.
        val complete = desc.classificationStatus == ClipDescription.CLASSIFICATION_COMPLETE
        val urlScore = if (complete) {
            try { desc.getConfidenceScore(android.view.textclassifier.TextClassifier.TYPE_URL) } catch (_: Exception) { 1f }
        } else 1f
        val hasUrl = looksLikeText && urlScore > 0.5f
        return mapOf("hasUrl" to hasUrl, "clipId" to desc.timestamp.toString())
    }

    // ---- digits (D7) ----------------------------------------------------

    private fun arabicDigits(lang: String): Boolean {
        val locale = Locale.getDefault()
        val effective = if (locale.language == lang) locale else Locale.forLanguageTag(lang)
        return NumberingSystem.getInstance(effective).name == "arab"
    }

    // ---- permissions / window -------------------------------------------

    private fun requestNotifications(from: Activity? = activity.get()): Boolean {
        if (Build.VERSION.SDK_INT < 33) return true
        val granted = ContextCompat.checkSelfPermission(app, Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED
        if (!granted) from?.let { ActivityCompat.requestPermissions(it, arrayOf(Manifest.permission.POST_NOTIFICATIONS), 7) }
        return granted
    }

    /** App lock on → blank recents thumbnail (design §6B). */
    private fun setSecure(secure: Boolean) {
        Notifications.privateNames = secure
        val window = activity.get()?.window ?: return
        if (secure) window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
        else window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
    }
}
