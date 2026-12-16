// window_manager 0.7 keeps the 0.5 API under legacy.dart (docs/DECISIONS.md
// C12), like main.dart.
// ignore_for_file: deprecated_member_use

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:window_manager/legacy.dart';

import '../core/theme/theme.dart';
import '../core/theme/tokens.dart';
import 'hadith_book.dart';
import 'widget_hub.dart';

/// `shelf.exe --widget hadith|player`: one desktop widget in its own small
/// frameless window (see DesktopWidgets). Returns false when [args] ask for
/// no widget, so main() goes on as the app.
Future<bool> runDesktopWidget(List<String> args) async {
  final i = args.indexOf('--widget');
  if (!Platform.isWindows || i < 0 || i + 1 >= args.length) return false;
  final kind = DeskWidget.values.asNameMap()[args[i + 1]];
  if (kind == null) exit(0);

  WidgetsFlutterBinding.ensureInitialized();
  final hub = await _Hub.connect(kind);
  if (hub == null) exit(0); // Shelf is not running: nothing to show.
  final look = await hub.firstLook;
  if (look == null) exit(0);

  await windowManager.ensureInitialized();
  final size = kind == DeskWidget.hadith
      ? const Size(_hadithWidth, 260)
      : (look.mini ? _miniSize : _playerSize);
  await windowManager.waitUntilReadyToShow(
    WindowOptions(
      size: size,
      minimumSize: const Size(200, 56),
      skipTaskbar: true,
      titleBarStyle: TitleBarStyle.hidden,
      backgroundColor: Colors.transparent,
      alwaysOnTop: look.pinned,
      title: kind == DeskWidget.hadith ? 'حديث اليوم' : 'يُشغَّل الآن',
    ),
    () async {
      await windowManager.setAsFrameless();
      await windowManager.setResizable(false);
      if (look.x != null && look.y != null) {
        await windowManager.setPosition(
          Offset(look.x!.toDouble(), look.y!.toDouble()),
        );
      } else {
        await windowManager.setAlignment(
          kind == DeskWidget.hadith
              ? Alignment.topRight
              : Alignment.bottomRight,
        );
      }
      await windowManager.show(inactive: true);
    },
  );
  runApp(_DeskApp(kind: kind, hub: hub, look: look));
  return true;
}

const _hadithWidth = 440.0;
const _playerSize = Size(400, 156);
const _miniSize = Size(290, 68);

/// What the main window last said about language, theme and placement.
class _Look {
  _Look(Map<String, dynamic> m)
    : ar = m['ar'] != false,
      theme = m['theme'] as String? ?? 'system',
      pinned = m['pinned'] == true,
      mini = m['mini'] == true,
      x = (m['x'] as num?)?.toInt(),
      y = (m['y'] as num?)?.toInt();
  final bool ar, pinned, mini;
  final String theme;
  final int? x, y;
}

/// The socket to the main window.
class _Hub {
  _Hub(this._socket, this.kind) {
    _socket
        .cast<List<int>>()
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .listen(
          (line) {
            try {
              final m = jsonDecode(line) as Map<String, dynamic>;
              if (m['type'] == 'look' && !_first.isCompleted) {
                _first.complete(_Look(m));
              }
              _messages.add(m);
            } catch (_) {}
          },
          onDone: _gone,
          onError: (_) => _gone(),
          cancelOnError: true,
        );
  }

  final Socket _socket;
  final DeskWidget kind;
  final _messages = StreamController<Map<String, dynamic>>.broadcast();
  final _first = Completer<_Look?>();

  Stream<Map<String, dynamic>> get messages => _messages.stream;

  Future<_Look?> get firstLook => _first.future.timeout(
    const Duration(seconds: 8),
    onTimeout: () => null,
  );

  static Future<_Hub?> connect(DeskWidget kind) async {
    try {
      final info = File(
        p.join((await getApplicationSupportDirectory()).path, 'widgets.json'),
      );
      final j = jsonDecode(await info.readAsString()) as Map<String, dynamic>;
      final s = await Socket.connect(
        InternetAddress.loopbackIPv4,
        j['port'] as int,
        timeout: const Duration(seconds: 2),
      );
      s.write('${jsonEncode({'hello': kind.name, 'token': j['token']})}\n');
      return _Hub(s, kind);
    } catch (_) {
      return null;
    }
  }

  void send(String cmd, [Map<String, Object?> extra = const {}]) {
    try {
      _socket.write('${jsonEncode({'cmd': cmd, ...extra})}\n');
    } catch (_) {}
  }

  /// Shelf quit (or asked us to close): leave with it.
  void _gone() {
    if (!_first.isCompleted) _first.complete(null);
    unawaited(_quit());
  }

  static Future<void> _quit() async {
    try {
      await windowManager.destroy();
    } catch (_) {}
    exit(0);
  }
}

class _DeskApp extends StatefulWidget {
  const _DeskApp({required this.kind, required this.hub, required this.look});
  final DeskWidget kind;
  final _Hub hub;
  final _Look look;

  @override
  State<_DeskApp> createState() => _DeskAppState();
}

class _DeskAppState extends State<_DeskApp> with WindowListener {
  late _Look look = widget.look;
  StreamSubscription<Map<String, dynamic>>? _sub;

  @override
  void initState() {
    super.initState();
    windowManager.addListener(this);
    _sub = widget.hub.messages.listen((m) {
      switch (m['type']) {
        case 'look':
          final next = _Look(m);
          if (next.pinned != look.pinned) {
            unawaited(windowManager.setAlwaysOnTop(next.pinned));
          }
          setState(() => look = next);
        case 'close':
          unawaited(_Hub._quit());
      }
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    _moved?.cancel();
    windowManager.removeListener(this);
    super.dispose();
  }

  /// Remember where it was left, once the drag settles (moves arrive many
  /// times a second while dragging).
  Timer? _moved;
  @override
  void onWindowMoved() {
    _moved?.cancel();
    _moved = Timer(const Duration(milliseconds: 700), () async {
      final o = await windowManager.getPosition();
      widget.hub.send('moved', {'x': o.dx, 'y': o.dy});
    });
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      themeMode: ThemeMode.values.asNameMap()[look.theme] ?? ThemeMode.system,
      theme: buildTheme(ShelfColors.light),
      darkTheme: buildTheme(ShelfColors.dark),
      color: Colors.transparent,
      builder: (context, child) => Directionality(
        textDirection: look.ar ? TextDirection.rtl : TextDirection.ltr,
        child: child!,
      ),
      home: Scaffold(
        backgroundColor: Colors.transparent,
        body: widget.kind == DeskWidget.hadith
            ? _HadithCard(hub: widget.hub, look: look)
            : _PlayerCard(hub: widget.hub, look: look),
      ),
    );
  }
}

// ---------------------------------------------------------------- frame

/// The rounded card every widget sits in; drag it anywhere to move it.
class _Frame extends StatelessWidget {
  const _Frame({required this.child, this.padding = 16, this.onDoubleTap});
  final Widget child;
  final double padding;
  final VoidCallback? onDoubleTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onPanStart: (_) => windowManager.startDragging(),
      onDoubleTap: onDoubleTap,
      child: Container(
        padding: EdgeInsets.all(padding),
        decoration: BoxDecoration(
          color: c.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: c.divider),
        ),
        child: child,
      ),
    );
  }
}

/// ✕ and 📌 in the corner (the board's top start in RTL is the right; these
/// sit at the end, on the left).
class _Corner extends StatelessWidget {
  const _Corner({required this.hub, required this.look});
  final _Hub hub;
  final _Look look;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    Widget button(IconData icon, String tip, VoidCallback onTap, bool on) =>
        Tooltip(
          message: tip,
          child: InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: onTap,
            child: Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                color: on ? c.primaryTint : c.raised,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(
                icon,
                size: 14,
                color: on ? c.primaryStrong : c.textMuted,
              ),
            ),
          ),
        );
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        button(
          look.pinned ? Icons.push_pin : Icons.push_pin_outlined,
          look.ar ? 'تثبيت فوق النوافذ' : 'Keep on top',
          () => hub.send('pin'),
          look.pinned,
        ),
        const SizedBox(width: 6),
        button(Icons.close_rounded, look.ar ? 'إخفاء' : 'Hide', () {
          hub.send('closed');
          Timer(const Duration(milliseconds: 150), _Hub._quit);
        }, false),
      ],
    );
  }
}

/// Grows or shrinks the window to fit [child] (the hadith length varies).
class _FitWindow extends StatefulWidget {
  const _FitWindow({required this.width, required this.child});
  final double width;
  final Widget child;

  @override
  State<_FitWindow> createState() => _FitWindowState();
}

class _FitWindowState extends State<_FitWindow> {
  final _key = GlobalKey();
  double _height = 0;

  void _measure() {
    final h = _key.currentContext?.size?.height;
    if (h == null || (h - _height).abs() < 1) return;
    _height = h;
    unawaited(windowManager.setSize(Size(widget.width, h.ceilToDouble())));
  }

  @override
  Widget build(BuildContext context) {
    WidgetsBinding.instance.addPostFrameCallback((_) => _measure());
    return OverflowBox(
      alignment: Alignment.topCenter,
      minHeight: 0,
      maxHeight: double.infinity,
      child: KeyedSubtree(key: _key, child: widget.child),
    );
  }
}

// --------------------------------------------------------------- hadith

class _HadithCard extends StatefulWidget {
  const _HadithCard({required this.hub, required this.look});
  final _Hub hub;
  final _Look look;

  @override
  State<_HadithCard> createState() => _HadithCardState();
}

class _HadithCardState extends State<_HadithCard> {
  HadithBook? _book;
  int _day = HadithBook.today();
  int _today = HadithBook.today();
  Timer? _midnight;
  bool _copied = false;

  @override
  void initState() {
    super.initState();
    unawaited(
      HadithBook.load().then((b) {
        if (mounted) setState(() => _book = b);
      }),
    );
    // A new hadith when the day changes (checked each minute; cheap).
    _midnight = Timer.periodic(const Duration(minutes: 1), (_) {
      final t = HadithBook.today();
      if (t != _today && mounted) {
        setState(() => _today = _day = t);
      }
    });
  }

  @override
  void dispose() {
    _midnight?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final ar = widget.look.ar;
    final book = _book;
    final h = book?.forDay(_day);
    final pill = OutlinedButton.styleFrom(
      foregroundColor: c.textPrimary,
      side: BorderSide(color: c.divider),
      shape: const StadiumBorder(),
      padding: const EdgeInsets.symmetric(horizontal: 18),
      minimumSize: const Size(0, 34),
      textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
    );
    return _FitWindow(
      width: _hadithWidth,
      child: _Frame(
        padding: 18,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: c.primaryTint,
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Icon(
                    Icons.nightlight_round,
                    size: 16,
                    color: c.primaryStrong,
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  ar ? 'حديث اليوم' : 'Hadith of the day',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: c.textPrimary,
                  ),
                ),
                if (_day == _today) ...[
                  Text(
                    '  ·  ${_dateLine(DateTime.now(), ar)}',
                    style: TextStyle(fontSize: 12, color: c.textMuted),
                  ),
                ],
                const Spacer(),
                _Corner(hub: widget.hub, look: widget.look),
              ],
            ),
            const SizedBox(height: 14),
            if (h == null)
              const SizedBox(height: 80)
            else ...[
              Text(
                HadithBook.quoted(h),
                textAlign: TextAlign.center,
                textDirection: TextDirection.rtl,
                style: TextStyle(
                  fontFamily: 'Amiri',
                  fontSize: 24,
                  height: 1.75,
                  fontWeight: FontWeight.w700,
                  color: c.textPrimary,
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                alignment: WrapAlignment.center,
                children: [
                  if (h.narrator != null)
                    Text(
                      '${h.narrator}  ·  ',
                      textDirection: TextDirection.rtl,
                      style: TextStyle(fontSize: 12.5, color: c.primaryStrong),
                    ),
                  Text(
                    HadithBook.source(h, ar: ar),
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: c.primaryStrong,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  OutlinedButton(
                    style: pill,
                    onPressed: () async {
                      await Clipboard.setData(
                        ClipboardData(text: HadithBook.shareText(h, ar: ar)),
                      );
                      if (!mounted) return;
                      setState(() => _copied = true);
                      Timer(const Duration(seconds: 2), () {
                        if (mounted) setState(() => _copied = false);
                      });
                    },
                    child: Text(
                      _copied
                          ? (ar ? 'نُسخ ✓' : 'Copied ✓')
                          : (ar ? 'نسخ' : 'Copy'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton(
                    style: pill,
                    onPressed: () => setState(() => _day++),
                    child: Text(ar ? 'حديث آخر' : 'Another hadith'),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// "الثلاثاء ١٥ ديسمبر" (Windows has no Umm al-Qura calendar to hand, so
  /// the phone's hijri date becomes the ordinary one here).
  static String _dateLine(DateTime d, bool ar) {
    const arDays = [
      'الاثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت', 'الأحد',
    ];
    const arMonths = [
      'يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو', 'يوليو',
      'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر',
    ];
    const enDays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    const enMonths = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    return ar
        ? '${arDays[d.weekday - 1]} ${HadithBook.arabicDigits('${d.day}')} ${arMonths[d.month - 1]}'
        : '${enDays[d.weekday - 1]} ${d.day} ${enMonths[d.month - 1]}';
  }
}

// ---------------------------------------------------------------- player

class _PlayerCard extends StatefulWidget {
  const _PlayerCard({required this.hub, required this.look});
  final _Hub hub;
  final _Look look;

  @override
  State<_PlayerCard> createState() => _PlayerCardState();
}

class _PlayerCardState extends State<_PlayerCard> {
  Map<String, dynamic> _now = const {};
  DateTime _at = DateTime.now();
  StreamSubscription<Map<String, dynamic>>? _sub;
  Timer? _tick;
  late bool _mini = widget.look.mini;
  bool _hover = false;

  @override
  void initState() {
    super.initState();
    _sub = widget.hub.messages.listen((m) {
      if (m['type'] != 'now') return;
      setState(() {
        _now = m;
        _at = DateTime.now();
      });
    });
    // Smooth progress between the hub's once-a-second updates.
    _tick = Timer.periodic(const Duration(milliseconds: 500), (_) {
      if (_now['playing'] == true && mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    _tick?.cancel();
    super.dispose();
  }

  double? get _fraction {
    final dur = (_now['duration'] as num?)?.toDouble();
    var pos = (_now['position'] as num?)?.toDouble();
    if (dur == null || dur <= 0 || pos == null) return null;
    if (_now['playing'] == true) {
      pos += DateTime.now().difference(_at).inMilliseconds;
    }
    return (pos / dur).clamp(0.0, 1.0);
  }

  Future<void> _setMini(bool v) async {
    setState(() => _mini = v);
    widget.hub.send('mini', {'value': v});
    await windowManager.setSize(v ? _miniSize : _playerSize);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final ar = widget.look.ar;
    final title = _now['title'] as String?;
    final artist = _now['artist'] as String?;
    final playing = _now['playing'] == true;
    final empty = title == null;
    final send = widget.hub.send;

    Widget round(IconData icon, VoidCallback? onTap, {bool big = false}) {
      final size = big ? 42.0 : 34.0;
      return Material(
        color: big ? c.primary : c.raised,
        shape: CircleBorder(
          side: big ? BorderSide.none : BorderSide(color: c.divider),
        ),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
            width: size,
            height: size,
            child: Icon(
              icon,
              size: big ? 24 : 18,
              color: big ? c.onPrimary : c.textPrimary,
            ),
          ),
        ),
      );
    }

    final bar = ClipRRect(
      borderRadius: BorderRadius.circular(3),
      child: LinearProgressIndicator(
        value: _fraction ?? 0,
        minHeight: 4,
        color: c.progress,
        backgroundColor: c.progressTrack,
      ),
    );
    final playIcon = playing ? Icons.pause_rounded : Icons.play_arrow_rounded;
    final emptyText = ar ? 'لا شيء يُشغَّل' : 'Nothing playing';

    final Widget body;
    if (_mini) {
      body = Row(
        children: [
          _Cover(art: _now['art'] as String?, size: 44),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title ?? emptyText,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: c.textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                bar,
              ],
            ),
          ),
          const SizedBox(width: 10),
          if (_hover)
            IconButton(
              tooltip: ar ? 'الحجم الكامل' : 'Full size',
              visualDensity: VisualDensity.compact,
              iconSize: 16,
              onPressed: () => _setMini(false),
              icon: Icon(Icons.open_in_full_rounded, color: c.textMuted),
            ),
          round(playIcon, empty ? null : () => send('playPause'), big: true),
        ],
      );
    } else {
      body = Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Cover(art: _now['art'] as String?, size: 92),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        ar ? 'يُشغَّل الآن' : 'Now playing',
                        style: TextStyle(fontSize: 11.5, color: c.textMuted),
                      ),
                    ),
                    if (_hover) ...[
                      InkWell(
                        borderRadius: BorderRadius.circular(8),
                        onTap: () => _setMini(true),
                        child: Tooltip(
                          message: ar ? 'تصغير' : 'Smaller',
                          child: Padding(
                            padding: const EdgeInsets.all(4),
                            child: Icon(
                              Icons.close_fullscreen_rounded,
                              size: 14,
                              color: c.textMuted,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                    ],
                    _Corner(hub: widget.hub, look: widget.look),
                  ],
                ),
                Text(
                  title ?? emptyText,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: c.textPrimary,
                  ),
                ),
                if (artist != null && artist.isNotEmpty)
                  Text(
                    artist,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12, color: c.textMuted),
                  ),
                const Spacer(),
                bar,
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    // Fixed left-to-right like every media control.
                    Directionality(
                      textDirection: TextDirection.ltr,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          round(
                            Icons.skip_previous_rounded,
                            empty ? null : () => send('previous'),
                          ),
                          const SizedBox(width: 10),
                          round(
                            playIcon,
                            empty ? null : () => send('playPause'),
                            big: true,
                          ),
                          const SizedBox(width: 10),
                          round(
                            Icons.skip_next_rounded,
                            empty || _now['hasNext'] == false
                                ? null
                                : () => send('next'),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      );
    }

    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: _Frame(
        padding: _mini ? 12 : 14,
        // Double-click: Shelf opens on the player.
        onDoubleTap: () => send('open'),
        child: body,
      ),
    );
  }
}

class _Cover extends StatelessWidget {
  const _Cover({required this.art, required this.size});
  final String? art;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final a = art;
    final fallback = Container(
      color: c.primaryTint,
      child: Icon(
        Icons.music_note_rounded,
        color: c.primaryStrong,
        size: size * 0.45,
      ),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(size > 60 ? 14 : 10),
      child: SizedBox(
        width: size,
        height: size,
        child: a == null
            ? fallback
            : a.startsWith('http')
            ? Image.network(
                a,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => fallback,
              )
            : Image.file(
                File(a),
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => fallback,
              ),
      ),
    );
  }
}
