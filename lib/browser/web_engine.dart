import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';
import 'package:webview_windows/webview_windows.dart' as win;

import '../core/net_proxy.dart';

/// What the browser session hears from the page.
class WebEvents {
  WebEvents({
    required this.pageStarted,
    required this.progress,
    required this.pageFinished,
    required this.urlChanged,
    required this.message,
    required this.history,
    required this.fullscreen,
  });

  final void Function(String url) pageStarted;
  final void Function(int percent) progress;
  final void Function(String url, String title) pageFinished;
  final void Function(String url) urlChanged;
  final void Function(String raw) message;
  final void Function(bool canGoBack) history;

  /// Android hands over the player's own view; Windows only says on/off.
  final void Function(Widget? view, void Function()? onHidden, bool on)
  fullscreen;
}

/// One web view, whatever the platform: webview_flutter on Android, WebView2
/// (webview_windows) on Windows. The page script talks back through a
/// `ShelfSniff.postMessage(text)` object on both.
abstract class WebEngine {
  static WebEngine create(WebEvents events) =>
      Platform.isWindows ? WindowsWebEngine(events) : AndroidWebEngine(events);

  /// The ad blocker (George). Android blocks requests to known ad hosts in
  /// Kotlin (AdBlock.kt); both platforms hide leftover ad boxes with CSS.
  static bool adBlock = true;

  static Future<void> setAdBlock(bool on) async {
    adBlock = on;
    if (!Platform.isAndroid) return;
    try {
      await AndroidWebEngine._bridge.invokeMethod('adBlockSet', {'on': on});
    } catch (_) {}
  }

  /// The browser's cookies for [url] (Android's CookieManager), so a
  /// download or Shelf's player asks for the file the way the page did.
  /// Null on Windows or when there are none.
  static Future<String?> cookiesFor(String url) async {
    if (!Platform.isAndroid) return null;
    try {
      final c = await AndroidWebEngine._bridge.invokeMethod<String>(
        'browserCookies',
        {'url': url},
      );
      return c == null || c.isEmpty ? null : c;
    } catch (_) {
      return null;
    }
  }

  static String? _ua;

  /// The web view's own user agent (Android); some sites tie a video link
  /// to the browser that asked for it.
  static Future<String?> userAgent() async {
    if (!Platform.isAndroid) return null;
    if (_ua != null) return _ua;
    try {
      _ua = await AndroidWebEngine._bridge.invokeMethod<String>(
        'browserUserAgent',
      );
    } catch (_) {}
    return _ua;
  }

  /// Requests blocked on the current page (Android; 0 elsewhere).
  Future<int> blockedCount();

  Widget view();
  Future<void> load(Uri uri);
  Future<void> reload();
  Future<bool> goBack();

  /// Forward in the tab's history; false when there is nothing ahead.
  Future<bool> goForward();
  Future<void> setDesktopMode(bool on, String agent);
  Future<void> run(String script);

  /// Cookies, cache and site storage.
  Future<void> wipe();

  /// The tab was closed.
  Future<void> dispose();
}

// ---- Android --------------------------------------------------------------

class AndroidWebEngine implements WebEngine {
  AndroidWebEngine(this.e) {
    c
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..addJavaScriptChannel(
        'ShelfSniff',
        onMessageReceived: (m) => e.message(m.message),
      )
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageStarted: e.pageStarted,
          onProgress: e.progress,
          onPageFinished: (u) async {
            e.pageFinished(u, await c.getTitle() ?? '');
            e.history(await c.canGoBack());
          },
          onUrlChange: (change) async {
            final u = change.url;
            if (u != null) e.urlChanged(u);
            e.history(await c.canGoBack());
          },
          onNavigationRequest: (request) {
            // Only web pages: no jumping out to other apps or app stores.
            final u = request.url;
            if (u.startsWith('http://') ||
                u.startsWith('https://') ||
                u.startsWith('about:')) {
              return NavigationDecision.navigate;
            }
            return NavigationDecision.prevent;
          },
        ),
      );
    final platform = c.platform;
    if (platform is AndroidWebViewController) {
      platform.setMediaPlaybackRequiresUserGesture(false);
      // Phone pages, not desktop ones, unless "desktop site" is turned on.
      platform.setUseWideViewPort(false);
      platform.setCustomWidgetCallbacks(
        onShowCustomWidget: (view, onHidden) =>
            e.fullscreen(view, onHidden, true),
        onHideCustomWidget: () => e.fullscreen(null, null, false),
      );
      // The ad blocker wraps the view's client; after the delegate above.
      unawaited(
        _bridge
            .invokeMethod('adBlockAttach', {'id': platform.webViewIdentifier})
            .catchError((_) {}),
      );
    }
  }

  final WebEvents e;
  final WebViewController c = WebViewController();

  static const _bridge = MethodChannel('app.shelf/bridge');

  int? get _id {
    final platform = c.platform;
    return platform is AndroidWebViewController
        ? platform.webViewIdentifier
        : null;
  }

  @override
  Future<int> blockedCount() async {
    final id = _id;
    if (id == null) return 0;
    try {
      return await _bridge.invokeMethod<int>('adBlockCount', {'id': id}) ?? 0;
    } catch (_) {
      return 0;
    }
  }

  @override
  Widget view() => WebViewWidget(controller: c);

  @override
  Future<void> load(Uri uri) => c.loadRequest(uri);

  @override
  Future<void> reload() => c.reload();

  @override
  Future<bool> goBack() async {
    if (!await c.canGoBack()) return false;
    await c.goBack();
    return true;
  }

  @override
  Future<bool> goForward() async {
    if (!await c.canGoForward()) return false;
    await c.goForward();
    return true;
  }

  @override
  Future<void> setDesktopMode(bool on, String agent) async {
    await c.setUserAgent(on ? agent : null);
    final platform = c.platform;
    if (platform is AndroidWebViewController) {
      await platform.setUseWideViewPort(on);
    }
    await c.reload();
  }

  @override
  Future<void> run(String script) => c.runJavaScript(script);

  @override
  Future<void> wipe() async {
    try {
      await WebViewCookieManager().clearCookies();
      await c.clearCache();
      await c.clearLocalStorage();
    } catch (_) {}
  }

  @override
  Future<void> dispose() async {
    try {
      await c.loadRequest(Uri.parse('about:blank'));
    } catch (_) {}
    final id = _id;
    if (id != null) {
      unawaited(
        _bridge.invokeMethod('adBlockForget', {'id': id}).catchError((_) {}),
      );
    }
  }
}

// ---- Windows --------------------------------------------------------------

/// WebView2 through webview_windows. Its profile lives in a folder of its
/// own that is deleted at every start, so the browser stays private like on
/// the phone. Right click plays the part of the phone's long press.
class WindowsWebEngine implements WebEngine {
  WindowsWebEngine(this.e) {
    _ready = _init();
  }

  final WebEvents e;
  final win.WebviewController c = win.WebviewController();
  late final Future<bool> _ready;
  final List<StreamSubscription<Object?>> _subs = [];
  String _url = '';
  String _title = '';

  static const _bridge = '''
window.ShelfSniff = window.ShelfSniff || { postMessage: function(s){ try { window.chrome.webview.postMessage(s); } catch(e){} } };
''';

  static Future<void>? _environment;

  static Future<void> _prepareEnvironment() async {
    final dir = Directory(
      p.join((await getApplicationSupportDirectory()).path, 'browser'),
    );
    try {
      if (await dir.exists()) await dir.delete(recursive: true);
    } catch (_) {}
    await dir.create(recursive: true);
    try {
      await win.WebviewController.initializeEnvironment(
        userDataPath: dir.path,
        // WebView2 follows Windows' proxy by itself; a typed one is passed.
        additionalArguments: NetProxy.webViewArgs,
      );
    } catch (_) {
      // Already set up by an earlier controller in this run.
    }
  }

  Future<bool> _init() async {
    try {
      if (await win.WebviewController.getWebViewVersion() == null) {
        return false; // no WebView2 runtime
      }
      await (_environment ??= _prepareEnvironment());
      await c.initialize();
      await c.setPopupWindowPolicy(win.WebviewPopupWindowPolicy.sameWindow);
      await c.addScriptToExecuteOnDocumentCreated(_bridge);
      _subs
        ..add(
          c.url.listen((u) {
            _url = u;
            e.urlChanged(u);
          }),
        )
        ..add(c.title.listen((t) => _title = t))
        ..add(
          c.loadingState.listen((s) {
            switch (s) {
              case win.LoadingState.loading:
                e.pageStarted(_url);
                e.progress(30);
              case win.LoadingState.navigationCompleted:
                e.pageFinished(_url, _title);
              case win.LoadingState.none:
                break;
            }
          }),
        )
        ..add(c.historyChanged.listen((h) => e.history(h.canGoBack)))
        ..add(c.webMessage.listen((m) => e.message(m is String ? m : '$m')))
        ..add(
          c.containsFullScreenElementChanged.listen(
            (on) => e.fullscreen(null, null, on),
          ),
        );
      return true;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<int> blockedCount() async => 0;

  /// False when WebView2 is missing (very old Windows 10): the screen says so.
  Future<bool> get available => _ready;

  @override
  Widget view() => FutureBuilder<bool>(
    future: _ready,
    builder: (context, snap) =>
        snap.data == true ? win.Webview(c) : const SizedBox.expand(),
  );

  @override
  Future<void> load(Uri uri) async {
    if (await _ready) await c.loadUrl(uri.toString());
  }

  @override
  Future<void> reload() async {
    if (await _ready) await c.reload();
  }

  @override
  Future<bool> goBack() async {
    if (!await _ready) return false;
    await c.goBack();
    return true;
  }

  @override
  Future<bool> goForward() async {
    if (!await _ready) return false;
    await c.goForward();
    return true;
  }

  @override
  Future<void> setDesktopMode(bool on, String agent) async {
    // A desktop already gets the full sites; nothing to change.
  }

  @override
  Future<void> run(String script) async {
    if (await _ready) await c.executeScript(_bridge + script);
  }

  @override
  Future<void> wipe() async {
    if (!await _ready) return;
    try {
      await c.clearCookies();
      await c.clearCache();
      await c.executeScript(
        'try { localStorage.clear(); sessionStorage.clear(); } catch(e) {}',
      );
    } catch (_) {}
  }

  @override
  Future<void> dispose() async {
    for (final sub in _subs) {
      await sub.cancel();
    }
    try {
      if (await _ready) await c.dispose();
    } catch (_) {}
  }
}
