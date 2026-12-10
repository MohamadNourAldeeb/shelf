package app.shelf.shelf

import android.content.Context
import android.util.Log
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

/**
 * Replies to Dart that never crash the app. A reply can arrive after its
 * engine is gone (the overlay sheet was closed while yt-dlp was still
 * working); Flutter then throws "FlutterJNI is not attached", which used to
 * take the whole app down ("Shelf keeps stopping").
 */
fun MethodChannel.Result.ok(value: Any?) {
    try { success(value) } catch (e: Throwable) { Log.w("Shelf", "late reply dropped", e) }
}

fun MethodChannel.Result.fail(code: String, message: String?) {
    try { error(code, message, null) } catch (e: Throwable) { Log.w("Shelf", "late error dropped", e) }
}

fun MethodChannel.safeInvoke(method: String, args: Any?) {
    try { invokeMethod(method, args) } catch (e: Throwable) { Log.w("Shelf", "invoke $method dropped", e) }
}

/**
 * Keeps the last crash in a file the user can copy from Settings, then
 * lets Android handle it as usual.
 */
object CrashLog {
    @Volatile private var installed = false
    private const val FILE = "last-crash.txt"

    fun install(context: Context) {
        if (installed) return
        installed = true
        val app = context.applicationContext
        val previous = Thread.getDefaultUncaughtExceptionHandler()
        Thread.setDefaultUncaughtExceptionHandler { thread, error ->
            try {
                val stamp = SimpleDateFormat("yyyy-MM-dd HH:mm:ss", Locale.US).format(Date())
                val info = app.packageManager.getPackageInfo(app.packageName, 0)
                File(app.filesDir, FILE).writeText(
                    "Shelf ${info.versionName} (${info.longVersionCode}) · Android ${android.os.Build.VERSION.RELEASE} · ${android.os.Build.MODEL}\n" +
                        "$stamp · thread ${thread.name}\n\n" + Log.getStackTraceString(error)
                )
            } catch (_: Throwable) {}
            // A FlutterView was asked to lay out after its engine went away
            // (George, 0.3.7, Android 16). The view is on its way out and the
            // call has nothing left to do, so keep the app alive instead of
            // closing it: carry on with the main thread's message loop.
            if (thread === android.os.Looper.getMainLooper().thread && isDeadEngineCall(error)) {
                while (true) {
                    try {
                        android.os.Looper.loop()
                        return@setDefaultUncaughtExceptionHandler
                    } catch (e: Throwable) {
                        if (!isDeadEngineCall(e)) {
                            previous?.uncaughtException(thread, e)
                            return@setDefaultUncaughtExceptionHandler
                        }
                    }
                }
            }
            previous?.uncaughtException(thread, error)
        }
    }

    private fun isDeadEngineCall(error: Throwable): Boolean {
        var e: Throwable? = error
        var depth = 0
        while (e != null && depth < 6) {
            if (e.message?.contains("FlutterJNI is not attached to native") == true) return true
            e = e.cause
            depth++
        }
        return false
    }

    fun read(context: Context): String? = File(context.filesDir, FILE).takeIf { it.exists() }?.readText()

    fun clear(context: Context) { File(context.filesDir, FILE).delete() }
}
