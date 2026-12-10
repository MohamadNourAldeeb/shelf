import 'dart:async';
import 'dart:convert';

import 'package:flutter/widgets.dart';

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
  });
  final String url;
  final bool audio;
  final String page;
  final String title;
  bool playing;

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
  }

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
        if (existing.playing != playing && kind != 'net') {
          existing.playing = playing;
          _notify();
        }
        return;
      }
      if (caught.length >= 40) return;
      caught.add(
        CaughtMedia(
          url: u,
          audio: m['a'] == true,
          page: page,
          title: t,
          playing: playing,
        ),
      );
      _notify();
    } catch (_) {}
  }

  /// The caught list with what is playing first.
  List<CaughtMedia> get ordered => [
    ...caught.where((m) => m.playing),
    ...caught.where((m) => !m.playing),
  ];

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
    return Uri.https('duckduckgo.com', '/', {'q': t});
  }

  Future<void> open(String input) => tab.open(input);

  Future<void> reload() async => tab._engine?.reload();

  Future<bool> goBack() async {
    final e = tab._engine;
    if (e == null || !tab.canGoBack) return false;
    return e.goBack();
  }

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
  function media(u, audio, playing, kind){
    if (!u) return; u = abs(u);
    if (u.indexOf('http') !== 0) return;
    post({k: kind || 'el', u: u, a: !!audio, p: !!playing});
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
        media(m.currentSrc || m.src, audio, playing);
        var ss = m.querySelectorAll('source');
        for (var j = 0; j < ss.length; j++) media(ss[j].src, audio || AUDIO.test(ss[j].src), playing);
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
