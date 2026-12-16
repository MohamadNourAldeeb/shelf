import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../core/request_hints.dart';
import 'web_engine.dart';

/// Something the in-app browser caught on the page: a playing video, an
/// audio file, a stream playlist.
class CaughtMedia {
  CaughtMedia({
    required this.url,
    required this.audio,
    required this.page,
    required this.title,
    this.playing = false,
    int? height,
  }) : height = height ?? heightFromUrl(url);
  final String url;
  final bool audio;
  final String page;
  final String title;
  bool playing;

  /// The picture's height (720, 1080...) when the page or the link says.
  int? height;

  /// "720p", for the list (George: say which quality each one is).
  String? get quality => audio || height == null ? null : '${height}p';

  static final _qualityToken = RegExp(
    r'(?<![0-9])(2160|1440|1080|720|540|480|360|240|144)(p|_?hd|_?sd)?(?![0-9])',
    caseSensitive: false,
  );

  /// A height written in the link (…_720p.mp4, /1080/, quality=480...).
  static int? heightFromUrl(String url) {
    final u = Uri.tryParse(url);
    final path = u == null ? url : '${u.path}?${u.query}';
    final m = _qualityToken.allMatches(path).lastOrNull;
    return m == null ? null : int.tryParse(m.group(1)!);
  }

  /// One clip whatever the quality: the link without its quality token, so
  /// the same video in 360p and 720p sits together in the list.
  String get clip {
    final u = Uri.tryParse(url);
    final path = u == null ? url : '${u.host}${u.path}';
    return path.replaceAll(_qualityToken, '#');
  }

  /// Size from a quick check of the link (null: not known yet or not told).
  int? size;

  /// The check found it dead (error, a web page, or a tiny preview / ad
  /// clip): it is left out of the list (George: half the choices didn't
  /// work).
  bool bad = false;

  /// One file, whatever the changing query (tokens, ranges) says.
  String get key {
    final u = Uri.tryParse(url);
    return u == null ? url : '${u.host}${u.path}';
  }

  bool get stream =>
      RegExp(r'\.(m3u8|mpd)(\?|#|$)', caseSensitive: false).hasMatch(url);

  /// File name as the address shows it, for the list.
  String get name {
    final seg =
        Uri.tryParse(url)?.pathSegments.where((s) => s.isNotEmpty).toList() ??
        const [];
    final last = seg.isEmpty ? '' : Uri.decodeComponent(seg.last);
    return last.isEmpty ? (Uri.tryParse(url)?.host ?? url) : last;
  }

  String get extension {
    final m = RegExp(
      r'\.([a-z0-9]{2,5})$',
      caseSensitive: false,
    ).firstMatch(Uri.tryParse(url)?.path ?? '');
    return (m?.group(1) ?? '').toUpperCase();
  }
}

/// What a long press landed on.
class HeldTarget {
  HeldTarget({
    required this.type,
    required this.url,
    required this.page,
    required this.title,
  });

  /// 'video', 'audio', 'image' or 'link'.
  final String type;

  /// Empty when the player hides its address (then the page is used).
  final String url;
  final String page;
  final String title;
}

/// Link shapes of one video or song on the sites the site engine knows. Their
/// players stream in pieces (blob: addresses), so nothing playable is ever
/// caught on the page: the page link itself is what gets downloaded.
final _sitePage = RegExp(
  r'^https?://([a-z0-9-]+\.)*('
  r'youtube\.com/(watch\?|shorts/|live/)|youtu\.be/|'
  r'instagram\.com/(p|reel|reels|tv)/|'
  r'tiktok\.com/(@[^/]+/video/|v/)|vm\.tiktok\.com/|'
  r'facebook\.com/(watch/?\?|reel/|[^/]+/videos/|share/[rv]/)|fb\.watch/|'
  r'(x|twitter)\.com/[^/]+/status/|'
  r'vimeo\.com/\d|'
  r'soundcloud\.com/[^/]+/[^/?#]+|'
  r'dailymotion\.com/video/|'
  r'twitch\.tv/videos/|clips\.twitch\.tv/|'
  r'reddit\.com/r/[^/]+/comments/'
  r')',
  caseSensitive: false,
);

/// True when [url] is a single video or song page of a known site.
bool isSiteMediaPage(String url) =>
    _sitePage.hasMatch(url) && !url.contains('soundcloud.com/discover');

/// One browser tab: its own page, history and what it caught.
class BrowserTab {
  BrowserTab(this._session);

  final BrowserSession _session;
  WebEngine? _engine;

  String url = '';
  String title = '';
  int progress = 100;
  bool desktopMode = false;
  bool canGoBack = false;
  final List<CaughtMedia> caught = [];
  final List<String> frames = [];

  bool get started => _engine != null;
  bool get blank => url.isEmpty;

  WebEngine get engine => _engine ??= _session._createFor(this);

  /// "about:blank" is how a tab goes back to the start page; it never shows.
  static String _clean(String u) => u.startsWith('about:') ? '' : u;

  void _notify() => _session._changed();

  WebEvents _events() => WebEvents(
    pageStarted: (u) {
      caught.clear();
      frames.clear();
      url = _clean(u);
      progress = url.isEmpty ? 100 : 5;
      _notify();
      _inject();
    },
    progress: (p) {
      progress = url.isEmpty ? 100 : p;
      _notify();
      if (p > 20) _inject();
    },
    pageFinished: (u, t) {
      progress = 100;
      if (u.isNotEmpty) url = _clean(u);
      title = url.isEmpty ? '' : t;
      _notify();
      _inject();
    },
    urlChanged: (u) {
      final c = _clean(u);
      if (c != url && u.isNotEmpty) {
        url = c;
        if (c.isEmpty) title = '';
        _notify();
      }
    },
    message: _onMessage,
    history: (back) {
      if (back != canGoBack) {
        canGoBack = back;
        _notify();
      }
    },
    fullscreen: (view, hidden, on) => on
        ? _session.onShowFullscreen?.call(view, hidden)
        : _session.onHideFullscreen?.call(),
  );

  Future<void> open(String input) async {
    final uri = BrowserSession.resolve(input);
    url = uri.toString();
    progress = 5;
    _notify();
    await engine.load(uri);
  }

  /// Back to the start page; the page stops (and any sound with it).
  Future<void> home() async {
    caught.clear();
    frames.clear();
    url = '';
    title = '';
    progress = 100;
    _notify();
    final e = _engine;
    if (e != null) {
      try {
        await e.load(Uri.parse('about:blank'));
      } catch (_) {}
    }
  }

  void _inject() {
    final e = _engine;
    if (e == null || url.isEmpty) return;
    e
        .run(
          _sniffer.replaceFirst('__DESKTOP__', desktopMode ? 'true' : 'false'),
        )
        .catchError((_) {});
    if (WebEngine.adBlock) e.run(_adHider).catchError((_) {});
    e.run(_puller).catchError((_) {});
  }

  /// Ad blocker, the visible part: hides the boxes ads leave behind (the
  /// requests themselves are stopped natively on Android). Kept to selectors
  /// that only ever mean ads, so no page loses real content.
  /// Pull to refresh: a finger dragging down while the page (and whatever
  /// it touched) is already at the very top. Sideways swipes and normal
  /// scrolling never count. 160 px of pull, then let go, reloads.
  static const _puller = r'''
(function(){
  if (window.__shelfPull) return;
  window.__shelfPull = 1;
  var x0 = 0, y0 = -1, d = 0;
  function send(o){ try { ShelfSniff.postMessage(JSON.stringify(o)); } catch(e){} }
  function atTop(t){
    if ((window.scrollY || document.documentElement.scrollTop || 0) > 0) return false;
    for (var e = t; e && e !== document.body && e !== document.documentElement; e = e.parentElement) {
      if (e.scrollTop > 0) return false;
    }
    return true;
  }
  function reset(){ if (d > 0) send({k: 'pull', d: 0}); d = 0; }
  var o = {passive: true, capture: true};
  addEventListener('touchstart', function(ev){
    d = 0;
    if (ev.touches.length !== 1 || !atTop(ev.target)) { y0 = -1; return; }
    x0 = ev.touches[0].clientX; y0 = ev.touches[0].clientY;
  }, o);
  addEventListener('touchmove', function(ev){
    if (y0 < 0) return;
    var dy = ev.touches[0].clientY - y0, dx = ev.touches[0].clientX - x0;
    if (dy <= 0 || Math.abs(dx) > dy || !atTop(ev.target)) {
      if (dy < -10 || Math.abs(dx) > 30) y0 = -1;
      reset(); return;
    }
    var f = Math.min(1, dy / 160);
    if (Math.abs(f - d) > 0.04 || (f === 1 && d !== 1)) { d = f; send({k: 'pull', d: f}); }
  }, o);
  addEventListener('touchend', function(){
    if (y0 < 0) return;
    y0 = -1;
    if (d >= 1) { d = 0; send({k: 'pull', go: 1}); } else reset();
  }, o);
  addEventListener('touchcancel', function(){ y0 = -1; reset(); }, o);
})();
''';

  static const _adHider = r'''
(function(){
  if (document.getElementById('shelf-ab')) return;
  var s = document.createElement('style');
  s.id = 'shelf-ab';
  s.textContent = [
    'ins.adsbygoogle', '.adsbygoogle', '[id^="google_ads_"]',
    '[id^="div-gpt-ad"]', '[data-ad-slot]', '[data-google-query-id]',
    'iframe[src*="doubleclick.net"]', 'iframe[src*="googlesyndication"]',
    'iframe[id^="google_ads_iframe"]', 'iframe[src*="adservice"]',
    'amp-ad', 'amp-embed[type="taboola"]', '.taboola', '[id^="taboola-"]',
    '.OUTBRAIN', '[data-widget-id^="AR_"]'
  ].join(',') + '{display:none!important}';
  (document.head || document.documentElement).appendChild(s);
})();
''';

  void _onMessage(String raw) {
    try {
      final m = jsonDecode(raw) as Map<String, dynamic>;
      final kind = m['k'] as String? ?? '';
      final u = m['u'] as String? ?? '';
      final page = m['page'] as String? ?? url;
      final t = (m['t'] as String? ?? '').trim();
      if (kind == 'here') {
        // Sites that change page without loading one (YouTube): keep the
        // address and the title in step.
        final clean = _clean(page);
        if (clean.isNotEmpty && (clean != url || t != title)) {
          if (clean != url) {
            caught.clear();
            frames.clear();
          }
          url = clean;
          title = t;
          _notify();
        }
        return;
      }
      if (kind == 'pull') {
        // Pull to refresh (George): the page script measures the pull.
        if (!identical(_session.tab, this)) return;
        if (m['go'] == 1) {
          _session.pull.value = 0;
          unawaited(_engine?.reload());
        } else {
          _session.pull.value = ((m['d'] as num?) ?? 0).toDouble().clamp(0, 1);
        }
        return;
      }
      if (kind == 'hold') {
        _session._held.add(
          HeldTarget(
            type: m['type'] as String? ?? 'link',
            url: u,
            page: page,
            title: t,
          ),
        );
        return;
      }
      if (kind == 'frame') {
        if (u.startsWith('http') && !frames.contains(u) && frames.length < 6) {
          frames.add(u);
          _notify();
        }
        return;
      }
      if (!u.startsWith('http')) return;
      final playing = m['p'] == true;
      final existing = caught.where((x) => x.url == u).firstOrNull;
      if (existing != null) {
        final h = (m['h'] as num?)?.toInt() ?? 0;
        if (h > 0 && existing.height != h) {
          existing.height = h;
          _notify();
        }
        if (existing.playing != playing && kind != 'net') {
          existing.playing = playing;
          _notify();
        }
        return;
      }
      if (caught.length >= 40) return;
      final h = (m['h'] as num?)?.toInt() ?? 0;
      final media = CaughtMedia(
        url: u,
        audio: m['a'] == true,
        page: page,
        title: t,
        playing: playing,
        height: h > 0 ? h : null,
      );
      // The same file under a fresh token or another byte range: keep one,
      // the newest link (older tokens expire).
      final twin = caught.where((x) => x.key == media.key).firstOrNull;
      if (twin != null) {
        media.playing = media.playing || twin.playing;
        caught.remove(twin);
      }
      caught.add(media);
      _notify();
      unawaited(_check(media));
    } catch (_) {}
  }

  /// The caught list without dead links: what is playing first, then the
  /// biggest (the real video, not a preview).
  List<CaughtMedia> get ordered {
    final ok = caught.where((m) => !m.bad).toList();
    // Clips in the order: the playing one first, then the biggest; inside
    // a clip, its qualities from the best down.
    int score(CaughtMedia m) => (m.playing ? 1 << 40 : 0) + (m.size ?? 0);
    final best = <String, int>{};
    for (final m in ok) {
      best[m.clip] = math.max(best[m.clip] ?? 0, score(m));
    }
    ok.sort((a, b) {
      if (a.clip != b.clip) {
        final c = best[b.clip]!.compareTo(best[a.clip]!);
        return c != 0 ? c : a.clip.compareTo(b.clip);
      }
      final h = (b.height ?? 0).compareTo(a.height ?? 0);
      return h != 0 ? h : (b.size ?? 0).compareTo(a.size ?? 0);
    });
    return ok;
  }

  /// Below this a "video" is a preview, a thumbnail clip or an ad.
  static const _tiny = 150 * 1000;

  /// Asks for the link's first bytes the way the page would (its address
  /// as referrer). Errors, web pages, tiny files and playlists that aren't
  /// playlists are marked bad; the size is kept for the list.
  Future<void> _check(CaughtMedia m) async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 8)
      ..userAgent = await WebEngine.userAgent() ?? RequestHints.userAgent;
    final cookies = await WebEngine.cookiesFor(m.url);
    var bad = false;
    int? size;
    try {
      final req = await client
          .getUrl(Uri.parse(m.url))
          .timeout(const Duration(seconds: 8));
      if (m.page.startsWith('http')) {
        req.headers.set(HttpHeaders.refererHeader, m.page);
      }
      if (cookies != null) req.headers.set(HttpHeaders.cookieHeader, cookies);
      if (!m.stream) req.headers.set(HttpHeaders.rangeHeader, 'bytes=0-1');
      final res = await req.close().timeout(const Duration(seconds: 8));
      final type = res.headers.contentType?.mimeType ?? '';
      if (res.statusCode >= 400 || type == 'text/html') {
        bad = true;
      } else if (m.stream) {
        final head = await res
            .take(1)
            .map((b) => utf8.decode(b.take(64).toList(), allowMalformed: true))
            .join()
            .timeout(const Duration(seconds: 8));
        bad = !(head.contains('#EXTM3U') || head.contains('<MPD'));
      } else {
        final range = res.headers.value(HttpHeaders.contentRangeHeader);
        final total = range == null
            ? null
            : int.tryParse(range.split('/').last.trim());
        size = total ?? (res.contentLength > 2 ? res.contentLength : null);
        bad = size != null && size < _tiny;
        await res.drain<void>().catchError((_) {});
      }
    } catch (_) {
      // No answer is not proof it's dead (slow site): keep it.
    } finally {
      client.close(force: true);
    }
    if (!caught.contains(m)) return;
    m
      ..bad = bad
      ..size = size;
    _notify();
  }

  /// The page is one video or song of a known site (YouTube...).
  bool get sitePage => isSiteMediaPage(url);

  Future<void> _dispose() async {
    final e = _engine;
    _engine = null;
    if (e != null) await e.dispose();
  }
}

/// The in-app browser (George, 0.4.0): tabs that live as long as the app,
/// so leaving the browser or the app and coming back keeps the pages.
/// Always private: nothing is written to a history, and cookies, cache and
/// site storage are wiped when the app starts again and on "clear now".
class BrowserSession extends ChangeNotifier {
  BrowserSession._() {
    tabs.add(BrowserTab(this));
  }
  static final BrowserSession instance = BrowserSession._();

  static const maxTabs = 8;

  static const _desktopAgent =
      'Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36';

  bool _wiped = false;

  final List<BrowserTab> tabs = [];
  int _index = 0;
  int get index => _index;
  BrowserTab get tab => tabs[_index];

  // The open tab, as the screen sees it.
  String get url => tab.url;
  String get title => tab.title;
  int get progress => tab.progress;
  bool get desktopMode => tab.desktopMode;
  bool get canGoBack => tab.canGoBack;
  List<CaughtMedia> get caught => tab.caught;
  List<String> get frames => tab.frames;
  List<CaughtMedia> get ordered => tab.ordered;
  bool get started => tab.started;
  bool get blank => tab.blank;
  bool get sitePage => tab.sitePage;
  WebEngine get engine => tab.engine;

  /// A page the rest of the app asked the browser to open ("open in Shelf").
  final ValueNotifier<String?> openRequest = ValueNotifier(null);

  /// The person's own full-screen browsing (George, 0.4.7): only the page,
  /// no address bar, toolbar or app navigation. The shell hides its bars
  /// while this is on.
  final ValueNotifier<bool> pageFull = ValueNotifier(false);

  /// How far the page is being pulled down to reload, 0..1 (1 = let go
  /// to reload).
  final ValueNotifier<double> pull = ValueNotifier(0);

  /// Long presses (right clicks on Windows), for the screen to show its sheet.
  final StreamController<HeldTarget> _held = StreamController.broadcast();
  Stream<HeldTarget> get held => _held.stream;

  /// Full-screen video asked by the page. On Android [view] is the player's
  /// own view; on Windows it is null and the window itself goes full screen.
  void Function(Widget? view, void Function()? onHidden)? onShowFullscreen;
  void Function()? onHideFullscreen;

  /// The open tab's page, for the screen.
  Widget view() => tab.engine.view();

  void _changed() => notifyListeners();

  WebEngine _createFor(BrowserTab t) {
    final e = WebEngine.create(t._events());
    if (!_wiped) {
      _wiped = true;
      // A fresh app start: whatever the last run left behind goes.
      unawaited(e.wipe());
    }
    return e;
  }

  /// A new tab on the start page (or with [input] open), and switch to it.
  /// False when [maxTabs] are already open.
  bool newTab([String? input]) {
    if (tabs.length >= maxTabs) return false;
    tabs.add(BrowserTab(this));
    _index = tabs.length - 1;
    notifyListeners();
    if (input != null) unawaited(tab.open(input));
    return true;
  }

  void switchTo(int i) {
    if (i < 0 || i >= tabs.length || i == _index) return;
    _index = i;
    notifyListeners();
  }

  Future<void> closeTab(int i) async {
    if (i < 0 || i >= tabs.length) return;
    final gone = tabs.removeAt(i);
    if (tabs.isEmpty) tabs.add(BrowserTab(this));
    if (_index >= tabs.length || i < _index) {
      _index = (_index - 1).clamp(0, tabs.length - 1);
    }
    notifyListeners();
    await gone._dispose();
  }

  /// Back to the start page in the open tab.
  Future<void> home() => tab.home();

  /// "Clear now": forget cookies, logins, cache and every open page.
  Future<void> clearNow() async {
    final e = tab._engine;
    if (e != null) await e.wipe();
    final old = List.of(tabs);
    tabs
      ..clear()
      ..add(BrowserTab(this));
    _index = 0;
    notifyListeners();
    for (final t in old) {
      await t._dispose();
    }
  }

  /// Turns what was typed into an address: a link as is, a bare host with
  /// https, anything else as a search.
  static Uri resolve(String input) {
    final t = input.trim();
    if (t.startsWith('http://') || t.startsWith('https://')) {
      return Uri.parse(t);
    }
    if (!t.contains(' ') &&
        RegExp(r'^[\w-]+(\.[\w-]+)+(:\d+)?([/?#].*)?$').hasMatch(t)) {
      return Uri.parse('https://$t');
    }
    // Google (George). DuckDuckGo was the private-browsing default before.
    return Uri.https('www.google.com', '/search', {'q': t});
  }

  Future<void> open(String input) => tab.open(input);

  Future<void> reload() async => tab._engine?.reload();

  Future<bool> goBack() async {
    final e = tab._engine;
    if (e == null || !tab.canGoBack) return false;
    return e.goBack();
  }

  Future<bool> goForward() async => await tab._engine?.goForward() ?? false;

  Future<void> setDesktopMode(bool on) async {
    tab.desktopMode = on;
    notifyListeners();
    await tab.engine.setDesktopMode(on, _desktopAgent);
  }
}

/// Runs inside every page. Reports media elements, media requests made by
/// the page's own player, embedded player frames, and long presses.
const _sniffer = r'''
(function(){
  if (window.__shelfSniff) { try { window.__shelfScan(); } catch(e){} return; }
  window.__shelfSniff = 1;
  var AUDIO = /\.(mp3|m4a|aac|ogg|oga|opus|wav|flac)(\?|#|$)/i;
  var MEDIA = /\.(m3u8|mpd|mp4|m4v|webm|mkv|mov|mp3|m4a|aac|ogg|oga|opus|wav|flac)(\?|#|$)/i;
  function abs(u){ try { return new URL(u, location.href).href; } catch(e){ return ''; } }
  function post(o){ try { o.page = location.href; o.t = document.title || ''; ShelfSniff.postMessage(JSON.stringify(o)); } catch(e){} }
  function media(u, audio, playing, kind, h){
    if (!u) return; u = abs(u);
    if (u.indexOf('http') !== 0) return;
    post({k: kind || 'el', u: u, a: !!audio, p: !!playing, h: h || 0});
  }
  function label(el){
    var v = el.getAttribute('size') || el.getAttribute('res') || el.getAttribute('label') ||
      el.getAttribute('data-quality') || el.getAttribute('data-res') || el.getAttribute('title') || '';
    var m = /(\d{3,4})/.exec(v); return m ? parseInt(m[1], 10) : 0;
  }
  var lastHere = '';
  function scan(){
    var here = location.href + '|' + document.title;
    if (here !== lastHere) { lastHere = here; post({k: 'here'}); }
    var els = document.querySelectorAll('video,audio');
    for (var i = 0; i < els.length; i++) {
      (function(m){
        var audio = m.tagName === 'AUDIO';
        var playing = !m.paused && !m.ended && m.readyState > 1;
        var cur = m.currentSrc || m.src;
        media(cur, audio, playing, 'el', audio ? 0 : (m.videoHeight || label(m)));
        var ss = m.querySelectorAll('source');
        for (var j = 0; j < ss.length; j++) {
          var su = abs(ss[j].src);
          media(ss[j].src, audio || AUDIO.test(ss[j].src), playing && su === cur, 'el',
            audio ? 0 : (su === cur && m.videoHeight ? m.videoHeight : label(ss[j])));
        }
        if (!m.__shelf) {
          m.__shelf = 1;
          ['play','playing','pause','ended','loadedmetadata'].forEach(function(ev){ m.addEventListener(ev, scan); });
        }
      })(els[i]);
    }
    var fr = document.querySelectorAll('iframe[src]');
    for (var k = 0; k < fr.length; k++) {
      var s = abs(fr[k].src), r = fr[k].getBoundingClientRect();
      if (s.indexOf('http') === 0 && r.width > 200 && r.height > 110) post({k: 'frame', u: s});
    }
  }
  window.__shelfScan = scan;
  function net(u){ try { u = String(u); if (MEDIA.test(u)) media(u, AUDIO.test(u), false, 'net'); } catch(e){} }
  try {
    var of = window.fetch;
    if (of) window.fetch = function(a){ try { net(a && a.url ? a.url : a); } catch(e){} return of.apply(this, arguments); };
    var oo = XMLHttpRequest.prototype.open;
    XMLHttpRequest.prototype.open = function(m, u){ net(u); return oo.apply(this, arguments); };
  } catch(e){}
  document.addEventListener('contextmenu', function(e){
    try {
      var t = e.target, el = t && t.closest ? t.closest('video,audio') : null;
      if (!el && document.elementsFromPoint) {
        var under = document.elementsFromPoint(e.clientX, e.clientY);
        for (var i = 0; i < under.length; i++) if (under[i].tagName === 'VIDEO' || under[i].tagName === 'AUDIO') { el = under[i]; break; }
      }
      if (el) {
        var src = abs(el.currentSrc || el.src || '');
        post({k: 'hold', type: el.tagName === 'AUDIO' ? 'audio' : 'video', u: src.indexOf('http') === 0 ? src : ''});
        e.preventDefault(); return;
      }
      var a = t && t.closest ? t.closest('a[href]') : null;
      var img = t && t.closest ? t.closest('img') : null;
      if (a && MEDIA.test(a.href)) { post({k: 'hold', type: AUDIO.test(a.href) ? 'audio' : 'video', u: abs(a.href)}); e.preventDefault(); return; }
      if (img && img.src) { post({k: 'hold', type: 'image', u: abs(img.currentSrc || img.src)}); e.preventDefault(); return; }
      if (a) { post({k: 'hold', type: 'link', u: abs(a.href)}); e.preventDefault(); return; }
    } catch(err){}
  }, true);
  if (__DESKTOP__) {
    try {
      var vp = document.querySelector('meta[name=viewport]');
      if (!vp) { vp = document.createElement('meta'); vp.name = 'viewport'; document.head.appendChild(vp); }
      vp.content = 'width=1280';
    } catch(e){}
  }
  scan();
  setInterval(scan, 1500);
})();
''';
