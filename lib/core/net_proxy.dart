import 'dart:async';
import 'dart:convert';
import 'dart:ffi';
import 'dart:io';

import 'package:ffi/ffi.dart';
import 'package:flutter/foundation.dart';

/// Proxy support for the desktop build (George, 0.4.6).
///
/// Dart's [HttpClient] never looks at the Windows proxy settings: it only
/// reads the `http_proxy` / `https_proxy` environment variables, which proxy
/// apps (v2rayN, Clash, Psiphon, …) don't set. Android worked because its
/// downloads run in Kotlin (system proxy aware) or the proxy app is a VPN.
/// So on Windows, with the proxy on and the direct route blocked, every
/// probe, download and cover fetch failed.
///
/// This reads the proxy the way Windows apps do (Internet Settings in the
/// registry, a PAC file, else the environment), or the one typed in
/// Settings, and hands it to everything that talks to the network:
/// - every [HttpClient] in the app, through [HttpOverrides.global];
/// - yt-dlp (`--proxy`) and its ffmpeg (`http_proxy`);
/// - the player (libmpv's ffmpeg reads `http_proxy` from this process);
/// - the in-app browser (WebView2 follows Windows by itself; a typed proxy
///   is passed with `--proxy-server`).
class NetProxy {
  NetProxy._();

  /// Bumped when the proxy in use changes, for the Settings tile.
  static final changes = ValueNotifier<int>(0);

  static ProxyAddress? _manual;
  static _Detected _auto = const _Detected.none();
  static Timer? _timer;
  static String? _pacUrl;
  static ProxyAddress? _pacProxy;
  static DateTime? _pacRead;

  /// Starts detection and routes every [HttpClient] through [findProxy].
  /// [manual] is the Settings value ('' = automatic).
  static Future<void> init({String manual = ''}) async {
    HttpOverrides.global = _ProxyOverrides();
    _manual = ProxyAddress.parse(manual);
    try {
      await refresh().timeout(const Duration(seconds: 5));
    } catch (_) {}
    _apply();
    // Proxy apps get switched on and off while Shelf is open.
    _timer ??= Timer.periodic(
      const Duration(seconds: 20),
      (_) => unawaited(refresh().catchError((_) {})),
    );
  }

  /// Settings: a typed proxy (`127.0.0.1:10809`, `http://…`, `socks5://…`),
  /// or '' to go back to automatic.
  static void setManual(String raw) {
    _manual = ProxyAddress.parse(raw);
    _apply();
    changes.value++;
  }

  /// The proxy in use (typed first, else the detected one), or null.
  static ProxyAddress? get current => _manual ?? _auto.tools;

  static bool get isManual => _manual != null;

  /// Where the automatic proxy came from: 'Windows', 'PAC', 'env' or null.
  static String? get autoSource => _auto.source;
  static ProxyAddress? get autoProxy => _auto.tools;

  /// Re-reads the system settings; cheap (one `reg query`).
  static Future<void> refresh() async {
    final next = await _detect();
    if (next != _auto) {
      _auto = next;
      _apply();
      changes.value++;
    }
  }

  // ---- HttpClient ---------------------------------------------------------

  /// [HttpClient.findProxy] for the whole app.
  static String findProxy(Uri url) {
    if (_bypassed(url.host)) return 'DIRECT';
    final a = _manual != null
        ? (_manual!.isHttp ? _manual : null)
        : _auto.httpFor(url.scheme);
    // DIRECT after: a stopped proxy app shouldn't cut Shelf off.
    return a == null ? 'DIRECT' : 'PROXY ${a.hostPort}; DIRECT';
  }

  static bool _bypassed(String host) {
    final h = host.toLowerCase();
    if (h == 'localhost' || h == '::1' || h.startsWith('127.')) return true;
    if (_manual != null) return false;
    for (final rule in _auto.bypass) {
      if (rule == '<local>') {
        if (!h.contains('.')) return true;
        continue;
      }
      final pattern = RegExp(
        '^${RegExp.escape(rule).replaceAll(r'\*', '.*')}\$',
        caseSensitive: false,
      );
      if (pattern.hasMatch(h)) return true;
    }
    return false;
  }

  // ---- Child processes ----------------------------------------------------

  /// `--proxy …` for yt-dlp (it speaks http and socks5).
  static List<String> get ytdlpArgs {
    final a = current;
    return a == null ? const [] : ['--proxy', a.url];
  }

  /// Variables for child processes (yt-dlp's ffmpeg reads `http_proxy`).
  static Map<String, String> get env {
    final a = current;
    if (a == null || !a.isHttp) return const {};
    final u = a.url;
    const local = 'localhost,127.0.0.1,::1';
    return {
      'http_proxy': u,
      'https_proxy': u,
      'HTTP_PROXY': u,
      'HTTPS_PROXY': u,
      'no_proxy': local,
      'NO_PROXY': local,
    };
  }

  /// WebView2 argument when a proxy was typed (Windows' own is used else).
  static String? get webViewArgs {
    final a = _manual;
    return a == null ? null : '--proxy-server=${a.url}';
  }

  /// libmpv (the player) reads `http_proxy` from this process: set it in
  /// the Windows and C runtime copies of the environment.
  static String? _applied;
  static void _apply() {
    if (!Platform.isWindows) return;
    final e = env;
    final key = e['http_proxy'] ?? '';
    if (key == _applied) return;
    _applied = key;
    for (final name in const ['http_proxy', 'https_proxy', 'no_proxy']) {
      _WinEnv.set(name, e[name] ?? '');
    }
  }

  // ---- Detection ----------------------------------------------------------

  static Future<_Detected> _detect() async {
    if (Platform.isWindows) {
      final reg = await _readRegistry();
      if (reg['ProxyEnable'] == '0x1' &&
          (reg['ProxyServer'] ?? '').trim().isNotEmpty) {
        final d = _Detected.fromWindows(
          reg['ProxyServer']!,
          reg['ProxyOverride'] ?? '',
        );
        if (d.tools != null) return d;
      }
      final pac = (reg['AutoConfigURL'] ?? '').trim();
      if (pac.isNotEmpty) {
        final a = await _readPac(pac);
        if (a != null) {
          return _Detected(
            source: 'PAC',
            http: a.isHttp ? a : null,
            https: a.isHttp ? a : null,
            socks: a.isHttp ? null : a,
            bypass: _splitBypass(reg['ProxyOverride'] ?? ''),
          );
        }
      }
    }
    return _Detected.fromEnv(Platform.environment);
  }

  static Future<Map<String, String>> _readRegistry() async {
    try {
      final r = await Process.run('reg', [
        'query',
        r'HKCU\Software\Microsoft\Windows\CurrentVersion\Internet Settings',
      ], stdoutEncoding: const Utf8Codec(allowMalformed: true));
      if (r.exitCode != 0) return const {};
      final out = <String, String>{};
      final line = RegExp(r'^\s+(\S+)\s+REG_\w+\s*(.*)$');
      for (final l in (r.stdout as String).split(RegExp(r'\r?\n'))) {
        final m = line.firstMatch(l);
        if (m != null) out[m[1]!] = m[2]!.trim();
      }
      return out;
    } catch (_) {
      return const {};
    }
  }

  /// A PAC file can't be run here; the first proxy it names is what proxy
  /// apps put there (they send everything, or everything blocked, to it).
  static Future<ProxyAddress?> _readPac(String url) async {
    final fresh =
        _pacRead != null &&
        DateTime.now().difference(_pacRead!) < const Duration(minutes: 5);
    if (url == _pacUrl && fresh) return _pacProxy;
    String? text;
    try {
      final uri = Uri.parse(url);
      if (uri.scheme == 'file') {
        text = await File(uri.toFilePath()).readAsString();
      } else {
        final c = HttpClient()
          ..findProxy = ((_) => 'DIRECT')
          ..connectionTimeout = const Duration(seconds: 3);
        try {
          final res = await (await c.getUrl(uri))
              .close()
              .timeout(const Duration(seconds: 4));
          text = await res
              .transform(const Utf8Decoder(allowMalformed: true))
              .join()
              .timeout(const Duration(seconds: 4));
        } finally {
          c.close(force: true);
        }
      }
    } catch (_) {}
    _pacUrl = url;
    _pacRead = DateTime.now();
    _pacProxy = text == null ? null : pacProxy(text);
    return _pacProxy;
  }

  /// The first `PROXY host:port` (else `SOCKS5`/`SOCKS host:port`) in a PAC.
  @visibleForTesting
  static ProxyAddress? pacProxy(String pac) {
    final m = RegExp(r'\b(PROXY|HTTPS|SOCKS5|SOCKS)\s+([\w.\-\[\]:]+:\d+)')
        .allMatches(pac)
        .toList();
    for (final want in const ['PROXY', 'HTTPS', 'SOCKS5', 'SOCKS']) {
      for (final x in m) {
        if (x[1] == want) {
          return ProxyAddress.parse(
            x[2]!,
            defaultScheme: want.startsWith('SOCKS') ? 'socks5' : 'http',
          );
        }
      }
    }
    return null;
  }

  static List<String> _splitBypass(String raw) => [
    for (final s in raw.split(RegExp('[;,]')))
      if (s.trim().isNotEmpty) s.trim(),
  ];
}

/// One proxy: `http` (CONNECT) or `socks5`.
@immutable
class ProxyAddress {
  const ProxyAddress(this.scheme, this.host, this.port, {this.userInfo});

  final String scheme;
  final String host;
  final int port;

  /// `user:password`, when the proxy asks for one.
  final String? userInfo;

  bool get isHttp => scheme == 'http';
  String get hostPort => host.contains(':') ? '[$host]:$port' : '$host:$port';
  String get url =>
      '$scheme://${userInfo != null ? '$userInfo@' : ''}$hostPort';

  /// Without the password, for the screen.
  String get label => '$scheme://$hostPort';

  /// `host:port`, `http://host:port`, `socks5://user:pass@host:port`, …
  static ProxyAddress? parse(String raw, {String defaultScheme = 'http'}) {
    var s = raw.trim();
    if (s.isEmpty) return null;
    var scheme = defaultScheme;
    final m = RegExp(r'^([a-zA-Z][a-zA-Z0-9]*)://').firstMatch(s);
    if (m != null) {
      scheme = m[1]!.toLowerCase();
      s = s.substring(m.end);
    }
    scheme = switch (scheme) {
      'http' || 'https' => 'http',
      'socks' || 'socks5' || 'socks5h' => 'socks5',
      'socks4' || 'socks4a' => scheme,
      _ => '',
    };
    if (scheme.isEmpty) return null;
    s = s.split('/').first;
    String? user;
    final at = s.lastIndexOf('@');
    if (at >= 0) {
      user = s.substring(0, at);
      s = s.substring(at + 1);
    }
    final colon = s.lastIndexOf(':');
    if (colon <= 0) return null;
    final port = int.tryParse(s.substring(colon + 1));
    if (port == null || port <= 0 || port > 65535) return null;
    var host = s.substring(0, colon);
    if (host.startsWith('[') && host.endsWith(']')) {
      host = host.substring(1, host.length - 1);
    }
    if (!RegExp(r'^[\w.\-:]+$').hasMatch(host)) return null;
    return ProxyAddress(
      scheme,
      host,
      port,
      userInfo: user == null || user.isEmpty ? null : user,
    );
  }

  @override
  bool operator ==(Object other) => other is ProxyAddress && other.url == url;

  @override
  int get hashCode => url.hashCode;

  @override
  String toString() => label;
}

@immutable
class _Detected {
  const _Detected({
    required this.source,
    this.http,
    this.https,
    this.socks,
    this.bypass = const [],
  });

  const _Detected.none()
    : source = null,
      http = null,
      https = null,
      socks = null,
      bypass = const [];

  /// `ProxyServer` is either `host:port` (every protocol) or
  /// `http=h:p;https=h:p;socks=h:p`.
  factory _Detected.fromWindows(String server, String override) {
    ProxyAddress? http, https, socks;
    if (server.contains('=')) {
      for (final part in server.split(';')) {
        final i = part.indexOf('=');
        if (i <= 0) continue;
        final k = part.substring(0, i).trim().toLowerCase();
        final v = part.substring(i + 1).trim();
        switch (k) {
          case 'http':
            http = ProxyAddress.parse(v);
          case 'https':
            https = ProxyAddress.parse(v);
          case 'socks':
            socks = ProxyAddress.parse(v, defaultScheme: 'socks5');
        }
      }
    } else {
      http = https = ProxyAddress.parse(server);
    }
    return _Detected(
      source: 'Windows',
      http: http != null && http.isHttp ? http : null,
      https: https != null && https.isHttp ? https : null,
      socks: socks ?? (http != null && !http.isHttp ? http : null),
      bypass: NetProxy._splitBypass(override),
    );
  }

  factory _Detected.fromEnv(Map<String, String> env) {
    String? read(String k) {
      final v = env[k] ?? env[k.toUpperCase()];
      return v == null || v.trim().isEmpty ? null : v;
    }

    final http = ProxyAddress.parse(read('http_proxy') ?? '');
    final https = ProxyAddress.parse(read('https_proxy') ?? '');
    final all = ProxyAddress.parse(read('all_proxy') ?? '');
    if (http == null && https == null && all == null) {
      return const _Detected.none();
    }
    return _Detected(
      source: 'env',
      http: http != null && http.isHttp ? http : null,
      https: https != null && https.isHttp ? https : null,
      socks: all,
      bypass: NetProxy._splitBypass(read('no_proxy') ?? ''),
    );
  }

  final String? source;
  final ProxyAddress? http;
  final ProxyAddress? https;
  final ProxyAddress? socks;
  final List<String> bypass;

  ProxyAddress? httpFor(String scheme) =>
      scheme == 'https' ? (https ?? http) : (http ?? https);

  /// For yt-dlp: http first (also what ffmpeg can use), else socks.
  ProxyAddress? get tools => https ?? http ?? socks;

  @override
  bool operator ==(Object other) =>
      other is _Detected &&
      other.source == source &&
      other.http == http &&
      other.https == https &&
      other.socks == socks &&
      listEquals(other.bypass, bypass);

  @override
  int get hashCode =>
      Object.hash(source, http, https, socks, Object.hashAll(bypass));
}

class _ProxyOverrides extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) {
    final c = super.createHttpClient(context)..findProxy = NetProxy.findProxy;
    final a = NetProxy.current;
    final user = a?.userInfo;
    if (a != null && a.isHttp && user != null) {
      final i = user.indexOf(':');
      c.addProxyCredentials(
        a.host,
        a.port,
        '',
        HttpClientBasicCredentials(
          Uri.decodeComponent(i < 0 ? user : user.substring(0, i)),
          Uri.decodeComponent(i < 0 ? '' : user.substring(i + 1)),
        ),
      );
    }
    return c;
  }
}

/// Sets a variable in this process for native code that reads it later:
/// Windows' block (SetEnvironmentVariableW) and the C runtimes' copies
/// (`_wputenv_s` in ucrtbase and msvcrt), which `getenv` reads. Empty
/// [value] removes it. Best effort: nothing here may stop the app.
class _WinEnv {
  static void set(String name, String value) {
    final n = name.toNativeUtf16();
    final v = value.toNativeUtf16();
    try {
      try {
        final k32 = DynamicLibrary.open('kernel32.dll');
        final f = k32
            .lookupFunction<
              Int32 Function(Pointer<Utf16>, Pointer<Utf16>),
              int Function(Pointer<Utf16>, Pointer<Utf16>)
            >('SetEnvironmentVariableW');
        f(n, value.isEmpty ? nullptr : v);
      } catch (_) {}
      for (final lib in const ['ucrtbase.dll', 'msvcrt.dll']) {
        try {
          final f = DynamicLibrary.open(lib)
              .lookupFunction<
                Int32 Function(Pointer<Utf16>, Pointer<Utf16>),
                int Function(Pointer<Utf16>, Pointer<Utf16>)
              >('_wputenv_s');
          f(n, v);
        } catch (_) {}
      }
    } finally {
      malloc.free(n);
      malloc.free(v);
    }
  }
}
