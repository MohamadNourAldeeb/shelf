import 'media_tool.dart';

/// Sound formats of the «تحويل إلى صوت» tab.
enum AudioFormat {
  mp3,
  m4a,

  /// The video's own sound, copied as it is (no re-encode).
  original,
}

/// What a trim is saved as.
enum ClipOutput {
  /// Same streams, copied (same quality, starts on a key frame).
  video,
  mp3,

  /// Moving picture, no sound.
  gif,

  /// An audio file's own format, copied (audio items).
  original,
}

const audioBitrates = [128, 192, 320];

/// One ffmpeg job: its arguments, the output's extension and MIME type.
class MediaJob {
  const MediaJob({required this.args, required this.ext, required this.mime});
  final List<String> args;
  final String ext;
  final String mime;
}

const _head = ['-hide_banner', '-y', '-progress', 'pipe:1', '-nostats'];

/// The container for a copied sound, by codec.
({String ext, String mime}) copiedAudioFormat(String? codec) => switch (codec) {
  'aac' => (ext: 'm4a', mime: 'audio/mp4'),
  'opus' => (ext: 'opus', mime: 'audio/ogg'),
  'vorbis' => (ext: 'ogg', mime: 'audio/ogg'),
  'mp3' => (ext: 'mp3', mime: 'audio/mpeg'),
  _ => (ext: 'mka', mime: 'audio/x-matroska'),
};

List<String> _range(int? startMs, int? endMs) => [
  if (startMs != null && startMs > 0) ...['-ss', seconds(startMs)],
];

List<String> _length(int? startMs, int? endMs) => [
  if (endMs != null) ...['-t', seconds(endMs - (startMs ?? 0))],
];

List<String> _meta(String? title) => [
  if (title != null && title.isNotEmpty) ...['-metadata', 'title=$title'],
];

/// Sound only, whole file or a range. [outBase] gets the extension.
MediaJob audioJob({
  required String outBase,
  required AudioFormat format,
  int kbps = 192,
  String? sourceCodec,
  String? title,
  int? startMs,
  int? endMs,
}) {
  final (codec, ext, mime) = switch (format) {
    AudioFormat.mp3 => (
      ['-c:a', 'libmp3lame', '-b:a', '${kbps}k'],
      'mp3',
      'audio/mpeg',
    ),
    AudioFormat.m4a => (
      ['-c:a', 'aac', '-b:a', '${kbps}k', '-movflags', '+faststart'],
      'm4a',
      'audio/mp4',
    ),
    AudioFormat.original => () {
      final f = copiedAudioFormat(sourceCodec);
      return (['-c:a', 'copy'], f.ext, f.mime);
    }(),
  };
  return MediaJob(
    ext: ext,
    mime: mime,
    args: [
      ..._head,
      ..._range(startMs, endMs),
      '-i',
      '{in}',
      ..._length(startMs, endMs),
      '-map',
      '0:a:0',
      '-vn',
      '-sn',
      '-dn',
      ...codec,
      ..._meta(title),
      '$outBase.$ext',
    ],
  );
}

/// A part of a video, its streams copied. The start moves back to the key
/// frame before it (no re-encode keeps the quality and takes seconds).
MediaJob videoClipJob({
  required String outBase,
  required String sourceExt,
  required int startMs,
  required int endMs,
  String? title,
}) {
  final ext = switch (sourceExt.toLowerCase()) {
    'webm' => 'webm',
    'mkv' => 'mkv',
    'mov' => 'mov',
    _ => 'mp4',
  };
  final mime = switch (ext) {
    'webm' => 'video/webm',
    'mkv' => 'video/x-matroska',
    'mov' => 'video/quicktime',
    _ => 'video/mp4',
  };
  return MediaJob(
    ext: ext,
    mime: mime,
    args: [
      ..._head,
      ..._range(startMs, endMs),
      '-i',
      '{in}',
      ..._length(startMs, endMs),
      '-map',
      '0:v:0?',
      '-map',
      '0:a:0?',
      '-c',
      'copy',
      '-avoid_negative_ts',
      'make_zero',
      if (ext == 'mp4' || ext == 'mov') ...['-movflags', '+faststart'],
      ..._meta(title),
      '$outBase.$ext',
    ],
  );
}

/// GIF frame rate and widest width.
const gifFps = 12;
const gifMaxWidth = 480;

MediaJob gifJob({
  required String outBase,
  required int startMs,
  required int endMs,
  int? sourceWidth,
}) {
  final w = sourceWidth == null || sourceWidth > gifMaxWidth
      ? gifMaxWidth
      : sourceWidth;
  return MediaJob(
    ext: 'gif',
    mime: 'image/gif',
    args: [
      ..._head,
      ..._range(startMs, endMs),
      '-i',
      '{in}',
      ..._length(startMs, endMs),
      '-an',
      '-sn',
      '-filter_complex',
      'fps=$gifFps,scale=$w:-2:flags=lanczos,split[a][b];'
          '[a]palettegen=max_colors=128:stats_mode=diff[p];'
          '[b][p]paletteuse=dither=bayer:bayer_scale=4',
      '-loop',
      '0',
      '$outBase.gif',
    ],
  );
}

// ---- size estimates for the buttons (≈) ----------------------------------

int? audioEstimate(int? durationMs, int kbps) =>
    durationMs == null ? null : (durationMs / 1000 * kbps * 1000 / 8).round();

/// The copied sound: from its bit rate, else null.
int? originalAudioEstimate(MediaInfo info, int? durationMs) {
  final br = info.audioBitrate;
  if (br == null || durationMs == null) return null;
  return (durationMs / 1000 * br / 8).round();
}

/// A copied video part: the file's share of its length.
int? clipEstimate(MediaInfo info, int lengthMs) {
  final total = info.durationMs, bytes = info.bytes;
  if (total == null || total <= 0 || bytes == null) return null;
  return (bytes * lengthMs / total).round();
}

/// GIFs vary a lot with the picture; about 40 KB per second at 480 px.
int gifEstimate(int lengthMs, int? sourceWidth) {
  final w = sourceWidth == null || sourceWidth > gifMaxWidth
      ? gifMaxWidth
      : sourceWidth;
  final perSecond = 40000 * (w * w) / (gifMaxWidth * gifMaxWidth);
  return (lengthMs / 1000 * perSecond).round();
}

/// mm:ss.s for the time fields (hh:mm:ss.s past an hour).
String clipClock(int ms) {
  final tenths = (ms % 1000) ~/ 100;
  final total = ms ~/ 1000;
  final h = total ~/ 3600, m = (total % 3600) ~/ 60, s = total % 60;
  final mm = m.toString().padLeft(2, '0'), ss = s.toString().padLeft(2, '0');
  return h > 0 ? '$h:$mm:$ss.$tenths' : '$mm:$ss.$tenths';
}

/// Reads "mm:ss.s", "h:mm:ss.s" or plain seconds; null if malformed.
int? parseClipClock(String text) {
  final t = text.trim().replaceAll(',', '.');
  // Arabic-Indic digits typed on an Arabic keyboard.
  final latin = t.replaceAllMapped(
    RegExp('[٠-٩]'),
    (m) => (m[0]!.codeUnitAt(0) - 0x0660).toString(),
  );
  final parts = latin.split(':');
  if (parts.isEmpty || parts.length > 3) return null;
  final sec = double.tryParse(parts.last);
  if (sec == null || sec < 0) return null;
  var ms = (sec * 1000).round();
  if (parts.length >= 2) {
    final m = int.tryParse(parts[parts.length - 2]);
    if (m == null || m < 0) return null;
    ms += m * 60000;
  }
  if (parts.length == 3) {
    final h = int.tryParse(parts[0]);
    if (h == null || h < 0) return null;
    ms += h * 3600000;
  }
  return ms;
}
