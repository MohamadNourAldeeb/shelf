import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../core/net_proxy.dart';
import 'platform_bridge.dart';

// yt-dlp on Windows may write in the console's code page (George's 0.4.1
// crash report: a UTF-8 decode error). Ask Python for UTF-8, and never let
// a stray byte throw.
const _utf8 = Utf8Codec(allowMalformed: true);
const _baseEnv = {'PYTHONIOENCODING': 'utf-8', 'PYTHONUTF8': '1'};

/// Plus the proxy (for yt-dlp's ffmpeg), read fresh for every run.
Map<String, String> get _env => {..._baseEnv, ...NetProxy.env};

/// yt-dlp on Windows: `yt-dlp.exe` from the app folder, the app data
/// folder (downloaded from Settings) or PATH. ffmpeg (for merging video and
/// audio, and audio extraction) is used if found next to it or on PATH;
/// without it only single-file qualities are offered.
class DesktopSiteEngine {
  final _progress = StreamController<SiteProgress>.broadcast();
  final _running = <int, Process>{};
  final _cancelled = <int>{};

  Stream<SiteProgress> get progress => _progress.stream;

  static String get _exeName => Platform.isWindows ? 'yt-dlp.exe' : 'yt-dlp';
  static String get _ffmpegName => Platform.isWindows ? 'ffmpeg.exe' : 'ffmpeg';

  Future<String> get _dataCopy async =>
      p.join((await getApplicationSupportDirectory()).path, _exeName);

  Future<String?> _find(String name, {String? extra}) async {
    final candidates = [
      ?extra,
      p.join(p.dirname(Platform.resolvedExecutable), name),
    ];
    for (final c in candidates) {
      if (await File(c).exists()) return c;
    }
    try {
      final r = await Process.run(Platform.isWindows ? 'where' : 'which', [
        name,
      ]);
      if (r.exitCode == 0) {
        return (r.stdout as String).split(RegExp(r'\r?\n')).first.trim();
      }
    } catch (_) {}
    return null;
  }

  Future<String?> ytdlp() async => _find(_exeName, extra: await _dataCopy);
  Future<String?> ffmpeg() async => _find(_ffmpegName);

  Future<String> _require() async {
    final exe = await ytdlp();
    if (exe == null) throw SiteEngineException('yt-dlp not installed');
    return exe;
  }

  // ---- YouTube's "confirm you're not a bot" (George, 0.4.2) -------------
  //
  // YouTube asks some networks to sign in. yt-dlp then needs the user's
  // own YouTube cookies: a cookies.txt (sent by the browser extension, or
  // picked in Settings) or, failing that, a browser it can read them from.

  static Future<File> get _cookiesFile async => File(
    p.join((await getApplicationSupportDirectory()).path, 'yt-cookies.txt'),
  );
  static Future<File> get _browserFile async => File(
    p.join((await getApplicationSupportDirectory()).path, 'yt-browser.txt'),
  );

  /// Whether a cookies file is in use.
  static Future<bool> hasCookies() async => (await _cookiesFile).exists();

  /// Keeps [netscape] (cookies.txt text) for every later yt-dlp run.
  static Future<void> saveCookies(String netscape) async {
    if (!netscape.contains('youtube.com')) return;
    final f = await _cookiesFile;
    await f.parent.create(recursive: true);
    final text = netscape.startsWith('# Netscape')
        ? netscape
        : '# Netscape HTTP Cookie File\n$netscape';
    await f.writeAsString(text);
  }

  static Future<void> useCookiesFrom(String path) async =>
      saveCookies(await File(path).readAsString());

  static Future<void> clearCookies() async {
    for (final f in [await _cookiesFile, await _browserFile]) {
      if (await f.exists()) await f.delete();
    }
  }

  Future<List<String>> _auth() async {
    final f = await _cookiesFile;
    if (await f.exists()) return ['--cookies', f.path];
    final b = await _browserFile;
    if (await b.exists()) {
      final name = (await b.readAsString()).trim();
      if (name.isNotEmpty) return ['--cookies-from-browser', name];
    }
    return const [];
  }

  static bool isBotCheck(String text) {
    final t = text.toLowerCase();
    return t.contains('not a bot') || t.contains('confirm you');
  }

  /// Runs yt-dlp; on the bot check with no cookies set, tries the browsers
  /// yt-dlp can read and remembers the first that works.
  Future<String> _json(List<String> args) async {
    final exe = await _require();
    Future<ProcessResult> run(List<String> extra) => Process.run(
      exe,
      ['--encoding', 'utf-8', ...NetProxy.ytdlpArgs, ...extra, ...args],
      stdoutEncoding: _utf8,
      stderrEncoding: _utf8,
      environment: _env,
    );
    final auth = await _auth();
    var r = await run(auth);
    if (r.exitCode == 0) return r.stdout as String;
    final err = r.stderr as String;
    if (auth.isEmpty && isBotCheck(err)) {
      for (final browser in const ['firefox', 'edge', 'chrome', 'brave']) {
        r = await run(['--cookies-from-browser', browser]);
        if (r.exitCode == 0) {
          final b = await _browserFile;
          await b.parent.create(recursive: true);
          await b.writeAsString(browser);
          return r.stdout as String;
        }
      }
    }
    throw SiteEngineException(err);
  }

  Future<String> info(String url) =>
      _json(['-J', '--no-playlist', '--no-warnings', url]);

  /// A playlist or channel without formats (0.5).
  Future<String> playlist(String url, {int? limit, bool dates = false}) =>
      _json([
        '-J',
        '--flat-playlist',
        '--no-warnings',
        if (limit != null) ...['--playlist-end', '$limit'],
        if (dates) ...['--extractor-args', 'youtubetab:approximate_date'],
        url,
      ]);

  /// YouTube search for the Listen tab.
  Future<String> search(String query, {int count = 20}) => _json([
    '-J',
    '--flat-playlist',
    '--no-warnings',
    'ytsearch$count:$query',
  ]);

  Future<String> download({
    required int id,
    required String url,
    required String format,
    required String dir,
    required bool merge,
    String? infoJsonPath,
  }) async {
    final exe = await _require();
    final ff = await ffmpeg();
    final extract = format.startsWith('x:');
    final args = [
      '--encoding',
      'utf-8',
      ...NetProxy.ytdlpArgs,
      ...await _auth(),
      '-f',
      extract ? format.substring(2) : format,
      '-o',
      p.join(dir, '%(id)s.%(ext)s'),
      '--no-playlist',
      '--no-mtime',
      '--continue',
      '--newline',
      '--no-warnings',
      '-N',
      '4',
      '--progress-template',
      'download:SHELF %(progress.downloaded_bytes)s %(progress.total_bytes)s %(progress.total_bytes_estimate)s %(progress.eta)s',
      if (ff != null) ...['--ffmpeg-location', ff],
      if (merge && !extract) ...['--merge-output-format', 'mp4'],
      if (extract) ...['-x', '--audio-format', 'm4a'],
      if (infoJsonPath != null) ...['--load-info-json', infoJsonPath] else url,
    ];
    _cancelled.remove(id);
    final proc = await Process.start(
      exe,
      args,
      workingDirectory: dir,
      environment: _env,
    );
    _running[id] = proc;
    final err = StringBuffer();
    final outDone = proc.stdout
        .transform(_utf8.decoder)
        .transform(const LineSplitter())
        .forEach((line) {
          if (!line.startsWith('SHELF ')) return;
          final f = line.split(' ');
          final done = num.tryParse(f[1]);
          final total = num.tryParse(f[2]) ?? num.tryParse(f[3]);
          if (done != null && total != null && total > 0) {
            _progress.add((
              id: id,
              fraction: done / total,
              etaSeconds: int.tryParse(f[4]),
            ));
          }
        });
    final errDone = proc.stderr.transform(_utf8.decoder).forEach(err.write);
    final code = await proc.exitCode;
    await Future.wait([outDone, errDone]);
    _running.remove(id);
    if (_cancelled.remove(id)) throw SiteCancelled();
    if (code != 0) throw SiteEngineException(err.toString());
    final file = await finishedFile(dir);
    if (file == null) throw SiteEngineException('no output file');
    return file;
  }

  Future<void> cancel(int id) async {
    final proc = _running[id];
    if (proc == null) return;
    _cancelled.add(id);
    if (Platform.isWindows) {
      // The one-file yt-dlp.exe starts a child process: kill the tree.
      await Process.run('taskkill', ['/PID', '${proc.pid}', '/T', '/F']);
    } else {
      proc.kill();
    }
  }

  Future<String?> version() async {
    final exe = await ytdlp();
    if (exe == null) return null;
    final r = await Process.run(
      exe,
      ['--version'],
      stdoutEncoding: _utf8,
      stderrEncoding: _utf8,
    );
    return r.exitCode == 0 ? (r.stdout as String).trim() : null;
  }

  /// Self-update when installed; first install downloads the official
  /// release from GitHub into the app data folder.
  Future<SiteUpdate> update() async {
    try {
      final exe = await ytdlp();
      if (exe != null) {
        final r = await Process.run(
          exe,
          ['-U', ...NetProxy.ytdlpArgs],
          stdoutEncoding: _utf8,
          environment: _env,
          stderrEncoding: _utf8,
        );
        final out = '${r.stdout}';
        if (r.exitCode != 0) {
          throw SiteEngineException(
            '${r.stderr}'.trim().isEmpty ? out : '${r.stderr}',
          );
        }
        return out.contains('up to date')
            ? SiteUpdate.upToDate
            : SiteUpdate.updated;
      }
      final target = File(await _dataCopy);
      await target.parent.create(recursive: true);
      final client = HttpClient();
      try {
        final req = await client.getUrl(
          Uri.parse(
            'https://github.com/yt-dlp/yt-dlp/releases/latest/download/$_exeName',
          ),
        );
        final res = await req.close();
        if (res.statusCode != 200) {
          throw SiteEngineException('HTTP ${res.statusCode} from GitHub');
        }
        final tmp = File('${target.path}.download');
        await res.pipe(tmp.openWrite());
        await tmp.rename(target.path);
      } finally {
        client.close();
      }
      return SiteUpdate.updated;
    } on SiteEngineException {
      rethrow;
    } catch (e) {
      throw SiteEngineException('$e');
    }
  }
}

/// The finished file yt-dlp left in [dir]: the largest file that isn't a
/// partial or a fragment.
Future<String?> finishedFile(String dir) async {
  final files = <File>[];
  await for (final e in Directory(dir).list()) {
    if (e is! File) continue;
    final name = p.basename(e.path);
    if (name.endsWith('.part') ||
        name.endsWith('.ytdl') ||
        name.contains('.part-Frag') ||
        name.endsWith('.temp')) {
      continue;
    }
    files.add(e);
  }
  if (files.isEmpty) return null;
  final sizes = {for (final f in files) f.path: await f.length()};
  files.sort((a, b) => sizes[b.path]!.compareTo(sizes[a.path]!));
  return files.first.path;
}
