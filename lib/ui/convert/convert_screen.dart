import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:video_player/video_player.dart';

import '../../app/services.dart';
import '../../convert/convert_jobs.dart';
import '../../convert/convert_runner.dart';
import '../../convert/convert_strings.dart';
import '../../convert/media_tool.dart';
import '../../core/text.dart';
import '../../core/theme/background.dart';
import '../../core/theme/tokens.dart';
import '../../data/models.dart';
import '../widgets/common.dart';

/// «تحويل وقص» (George, 0.4.6; design: new-features/ConvertAudio, ConvertTrim):
/// a library video or song as MP3/M4A/its own sound, or a part of it as a
/// video, MP3 or GIF. The result is always a new library item.
Future<void> openConvert(
  BuildContext context,
  Item item, {
  bool trim = false,
}) => Navigator.of(context).push(
  MaterialPageRoute<void>(
    builder: (_) => ConvertScreen(item: item, startOnTrim: trim),
  ),
);

class ConvertScreen extends StatefulWidget {
  const ConvertScreen({
    super.key,
    required this.item,
    this.startOnTrim = false,
  });
  final Item item;
  final bool startOnTrim;

  @override
  State<ConvertScreen> createState() => _ConvertScreenState();
}

class _ConvertScreenState extends State<ConvertScreen> {
  static int _nextJob = 1;
  final MediaTool tool = MediaTool.instance;

  Item get item => widget.item;
  bool get isVideo => item.kind == MediaKind.video;

  MediaInfo? info;
  bool loading = true;
  bool toolMissing = false;

  late int tab = widget.startOnTrim ? 1 : 0;

  // Convert tab
  AudioFormat format = AudioFormat.mp3;
  int kbps = 192;
  bool addCover = true;
  bool deleteSource = false;

  // Trim tab
  int startMs = 0;
  int endMs = 0;
  late ClipOutput output = isVideo ? ClipOutput.video : ClipOutput.mp3;
  VideoPlayerController? preview;
  bool previewReady = false;
  List<Uint8List?> frames = const [];
  static const frameCount = 10;

  // Running job
  int? jobId;
  double? fraction;

  int get durationMs => info?.durationMs ?? item.durationMs ?? 0;
  int get clipMs => math.max(0, endMs - startMs);

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final ok = await tool.available();
    final i = ok ? await tool.info(item.mediaRef!) : null;
    if (!mounted) return;
    setState(() {
      toolMissing = !ok;
      info = i;
      loading = false;
      endMs = durationMs;
      if (!(i?.hasAudio ?? true) && tab == 0) tab = 1;
    });
    if (tab == 1) _startTrim();
  }

  @override
  void dispose() {
    preview?.dispose();
    final id = jobId;
    if (id != null) tool.cancel(id);
    super.dispose();
  }

  /// The trim tab's preview and filmstrip, made the first time it shows.
  void _startTrim() {
    if (preview != null || info == null) return;
    final ref = item.mediaRef!;
    final c = ref.startsWith('content://')
        ? VideoPlayerController.contentUri(Uri.parse(ref))
        : VideoPlayerController.file(
            File(ref.startsWith('file://') ? Uri.parse(ref).toFilePath() : ref),
          );
    preview = c;
    c.initialize().then((_) {
      if (!mounted) return;
      c.addListener(_onPreviewTick);
      setState(() => previewReady = true);
    }, onError: (_) {});
    if (isVideo && durationMs > 0) {
      final at = [
        for (var i = 0; i < frameCount; i++)
          (durationMs * (i + 0.5) / frameCount).round(),
      ];
      tool.frames(ref, at, width: 160).then((f) {
        if (mounted) setState(() => frames = f);
      });
    }
  }

  void _onPreviewTick() {
    final c = preview;
    if (c == null) return;
    // Plays only the chosen part.
    if (c.value.isPlaying && c.value.position.inMilliseconds >= endMs) {
      c.pause();
      c.seekTo(Duration(milliseconds: startMs));
    }
    if (mounted) setState(() {});
  }

  Future<void> _togglePreview() async {
    final c = preview;
    if (c == null || !previewReady) return;
    if (c.value.isPlaying) {
      await c.pause();
      return;
    }
    final pos = c.value.position.inMilliseconds;
    if (pos < startMs || pos >= endMs - 100) {
      await c.seekTo(Duration(milliseconds: startMs));
    }
    await c.play();
  }

  void _setRange(int start, int end, {bool seekToStart = true}) {
    final d = durationMs;
    start = start.clamp(0, math.max(0, d - 500));
    end = end.clamp(start + 500, math.max(start + 500, d));
    final startMoved = start != startMs;
    setState(() {
      startMs = start;
      endMs = end;
    });
    final c = preview;
    if (c != null && previewReady) {
      c.seekTo(
        Duration(milliseconds: startMoved || !seekToStart ? start : end),
      );
    }
  }

  // ---- estimates -----------------------------------------------------------

  int? convertEstimate(AudioFormat f, int rate) => switch (f) {
    AudioFormat.original =>
      info == null ? null : originalAudioEstimate(info!, durationMs),
    _ => audioEstimate(durationMs, rate),
  };

  int? trimEstimate(ClipOutput o) => switch (o) {
    ClipOutput.video => info == null ? null : clipEstimate(info!, clipMs),
    ClipOutput.mp3 => audioEstimate(clipMs, 192),
    ClipOutput.gif => gifEstimate(clipMs, info?.width),
    ClipOutput.original => info == null ? null : clipEstimate(info!, clipMs),
  };

  String get _originalLabel =>
      (info?.audioCodec ?? 'AAC').toUpperCase().replaceAll('VORBIS', 'OGG');

  String _formatName(AudioFormat f) => switch (f) {
    AudioFormat.mp3 => 'MP3',
    AudioFormat.m4a => 'M4A',
    AudioFormat.original => _originalLabel,
  };

  // ---- run -------------------------------------------------------------------

  Future<void> _run() async {
    final s = context.services;
    final t = ConvertStrings.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final nav = Navigator.of(context);
    final id = _nextJob++;
    preview?.pause();
    setState(() {
      jobId = id;
      fraction = 0;
    });
    final total = tab == 0 ? durationMs : clipMs;
    void progress(Duration done) {
      if (!mounted || total <= 0) return;
      setState(() => fraction = (done.inMilliseconds / total).clamp(0.0, 1.0));
    }

    String clock(int ms) => clipClock(ms).replaceAll(':', '.');
    try {
      if (tab == 0) {
        final source = info;
        await convertAndSave(
          services: s,
          tool: tool,
          source: item,
          jobId: id,
          title: t.audioFileTitle(item.title),
          kind: MediaKind.audio,
          key: format == AudioFormat.original
              ? 'audio'
              : 'audio-${format.name}-$kbps',
          durationMs: durationMs,
          embedCoverArt: addCover,
          onProgress: progress,
          build: (out) => audioJob(
            outBase: out,
            format: format,
            kbps: kbps,
            sourceCodec: source?.audioCodec,
            title: addCover ? item.title : null,
          ),
        );
        if (deleteSource && isVideo) {
          await s.library.delete([item], alsoFile: true);
          s.player.onItemRemoved(item.id!);
        }
      } else {
        final title = t.clipTitle(item.title, clock(startMs), clock(endMs));
        final key = 'clip-$startMs-$endMs-${output.name}';
        final (kind, build) = switch (output) {
          ClipOutput.video => (
            MediaKind.video,
            (String out) => videoClipJob(
              outBase: out,
              sourceExt: item.extension,
              startMs: startMs,
              endMs: endMs,
              title: title,
            ),
          ),
          ClipOutput.gif => (
            MediaKind.image,
            (String out) => gifJob(
              outBase: out,
              startMs: startMs,
              endMs: endMs,
              sourceWidth: info?.width,
            ),
          ),
          ClipOutput.mp3 || ClipOutput.original => (
            MediaKind.audio,
            (String out) => audioJob(
              outBase: out,
              format: output == ClipOutput.mp3
                  ? AudioFormat.mp3
                  : AudioFormat.original,
              kbps: 192,
              sourceCodec: info?.audioCodec,
              title: title,
              startMs: startMs,
              endMs: endMs,
            ),
          ),
        };
        await convertAndSave(
          services: s,
          tool: tool,
          source: item,
          jobId: id,
          title: title,
          kind: kind,
          key: key,
          durationMs: clipMs,
          onProgress: progress,
          build: build,
        );
      }
      if (!mounted) return;
      jobId = null;
      nav.pop();
      messenger.showSnackBar(SnackBar(content: Text(t.done)));
    } on MediaCancelled {
      if (mounted) {
        setState(() => jobId = null);
        messenger.showSnackBar(SnackBar(content: Text(t.cancelled)));
      }
    } catch (e) {
      if (mounted) {
        setState(() => jobId = null);
        messenger.showSnackBar(
          SnackBar(
            content: Text(t.failed),
            action: SnackBarAction(
              label: t.details,
              onPressed: () => showDialog<void>(
                context: nav.context,
                builder: (ctx) => AlertDialog(
                  title: Text(t.failed),
                  content: SingleChildScrollView(
                    child: SelectableText(
                      '$e',
                      textDirection: TextDirection.ltr,
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      }
    }
  }

  Future<void> _cancel() async {
    final id = jobId;
    if (id != null) await tool.cancel(id);
  }

  // ---- build -----------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final t = ConvertStrings.of(context);
    final c = context.colors;
    final running = jobId != null;
    return PopScope(
      canPop: !running,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final stop = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: Text(t.leaveTitle),
            content: Text(t.leaveBody),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: Text(t.keepGoing),
              ),
              FilledButton(
                onPressed: () => Navigator.of(ctx).pop(true),
                child: Text(t.stop),
              ),
            ],
          ),
        );
        if (stop == true) {
          await _cancel();
          if (context.mounted) Navigator.of(context).pop();
        }
      },
      child: ShelfBackground(
        child: Scaffold(
          backgroundColor: Colors.transparent,
          body: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640),
                child: Column(
                  children: [
                    Expanded(
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                        children: [
                          _header(context, t),
                          const SizedBox(height: Tok.s16),
                          _itemRow(context),
                          const SizedBox(height: Tok.s16),
                          if (loading)
                            Padding(
                              padding: const EdgeInsets.all(32),
                              child: Column(
                                children: [
                                  const CircularProgressIndicator(),
                                  const SizedBox(height: 12),
                                  Text(t.reading),
                                ],
                              ),
                            )
                          else if (toolMissing || info == null)
                            _notice(
                              context,
                              toolMissing ? t.noTool : t.unreadable,
                            )
                          else ...[
                            _Tabs(
                              index: tab,
                              labels: [t.tabConvert, t.tabTrim],
                              icons: const [
                                Icons.music_note_rounded,
                                Icons.content_cut_rounded,
                              ],
                              enabled: !running,
                              onChanged: (i) {
                                setState(() => tab = i);
                                if (i == 1) {
                                  _startTrim();
                                } else {
                                  preview?.pause();
                                }
                              },
                            ),
                            const SizedBox(height: Tok.s16),
                            if (tab == 0)
                              ..._convertTab(context, t)
                            else
                              ..._trimTab(context, t),
                          ],
                        ],
                      ),
                    ),
                    if (!loading && !toolMissing && info != null)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                        child: _bottomButton(context, t, c),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _header(BuildContext context, ConvertStrings t) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(t.title, style: context.text.headlineSmall),
            const SizedBox(height: 2),
            Text(
              t.subtitle,
              style: context.text.bodySmall!.copyWith(
                color: context.colors.textSoft,
              ),
            ),
          ],
        ),
      ),
      RoundButton(
        icon: Icons.arrow_back_rounded, // points right in Arabic
        tooltip: t.back,
        onPressed: () => Navigator.of(context).maybePop(),
      ),
    ],
  );

  Widget _itemRow(BuildContext context) {
    final f = context.fmt;
    final i = info;
    final meta = [
      item.extension.toUpperCase(),
      if (i?.height != null && isVideo) '${i!.height}p',
      if (durationMs > 0) f.clock(Duration(milliseconds: durationMs)),
      f.bytes(i?.bytes ?? item.totalBytes),
    ];
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                item.title,
                style: context.text.titleMedium,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              Text(
                meta.map(ltrIsolate).join(' · '),
                style: context.text.bodySmall!.copyWith(
                  color: context.colors.textSoft,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        MediaTile(
          kind: item.kind,
          host: item.host,
          coverId: item.id,
          size: 64,
          wide: isVideo,
        ),
      ],
    );
  }

  Widget _notice(BuildContext context, String text) => ShelfCard(
    child: Row(
      children: [
        Icon(Icons.info_outline_rounded, color: context.colors.warning),
        const SizedBox(width: 12),
        Expanded(child: Text(text)),
      ],
    ),
  );

  // ---- convert tab -----------------------------------------------------------

  List<Widget> _convertTab(BuildContext context, ConvertStrings t) {
    final c = context.colors;
    final f = context.fmt;
    final running = jobId != null;
    final ext = format == AudioFormat.original
        ? copiedAudioFormat(info?.audioCodec).ext
        : format.name;
    if (!(info?.hasAudio ?? false)) return [_notice(context, t.noAudioTrack)];
    String? approx(int? b) => b == null ? null : '≈ ${f.bytes(b)}';
    return [
      // Cover and waveform card.
      Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: c.primaryTint.withValues(alpha: 0.35),
          borderRadius: BorderRadius.circular(Tok.rCard),
          border: Border.all(color: c.primaryStrong.withValues(alpha: 0.25)),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.music_note_rounded,
                        size: 18,
                        color: c.primaryStrong,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          '${item.title}.$ext',
                          style: context.text.titleSmall,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 44,
                    child: CustomPaint(
                      size: Size.infinite,
                      painter: _WavePainter(
                        seed: item.title.hashCode,
                        active: c.primary,
                        idle: c.textMuted.withValues(alpha: 0.5),
                        progress: running ? fraction : null,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            SizedBox.square(
              dimension: 88,
              child: CoverImage(
                id: item.id ?? -1,
                radius: Tok.rRow,
                fallback: MediaTile(
                  kind: MediaKind.audio,
                  host: item.host,
                  size: 88,
                ),
              ),
            ),
          ],
        ),
      ),
      _label(context, t.format),
      _ChoiceRow(
        enabled: !running,
        selected: format.index,
        onChanged: (i) => setState(() => format = AudioFormat.values[i]),
        choices: [
          ('MP3', t.mp3Hint),
          ('M4A', t.m4aHint),
          (_originalLabel, t.originalHint),
        ],
      ),
      _label(context, t.quality),
      _ChoiceRow(
        enabled: !running && format != AudioFormat.original,
        selected: format == AudioFormat.original
            ? -1
            : audioBitrates.indexOf(kbps),
        onChanged: (i) => setState(() => kbps = audioBitrates[i]),
        choices: [
          for (final r in audioBitrates)
            ('${r}k', approx(convertEstimate(format, r)) ?? ''),
        ],
      ),
      const SizedBox(height: Tok.s16),
      ShelfCard(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        child: Column(
          children: [
            _toggle(
              context,
              icon: Icons.image_outlined,
              title: t.addCover,
              subtitle: t.addCoverHint,
              value: addCover,
              onChanged: running ? null : (v) => setState(() => addCover = v),
            ),
            if (isVideo) ...[
              Divider(height: 1, color: c.divider),
              _toggle(
                context,
                icon: Icons.delete_outline_rounded,
                title: t.deleteVideo,
                subtitle: t.deleteVideoHint(
                  f.bytes(info?.bytes ?? item.totalBytes),
                ),
                value: deleteSource,
                onChanged: running
                    ? null
                    : (v) => setState(() => deleteSource = v),
              ),
            ],
          ],
        ),
      ),
    ];
  }

  Widget _toggle(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool>? onChanged,
  }) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: c.raised,
              borderRadius: BorderRadius.circular(Tok.rTile),
            ),
            child: Icon(icon, color: c.primaryStrong),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: context.text.titleSmall),
                Text(
                  subtitle,
                  style: context.text.bodySmall!.copyWith(color: c.textSoft),
                ),
              ],
            ),
          ),
          Switch(value: value, onChanged: onChanged),
        ],
      ),
    );
  }

  Widget _label(BuildContext context, String text) => Padding(
    padding: const EdgeInsets.only(top: 20, bottom: 10),
    child: Text(
      text,
      style: context.text.labelLarge!.copyWith(color: context.colors.textSoft),
    ),
  );

  // ---- trim tab --------------------------------------------------------------

  List<Widget> _trimTab(BuildContext context, ConvertStrings t) {
    final c = context.colors;
    final f = context.fmt;
    final running = jobId != null;
    final pc = preview;
    final playing = pc?.value.isPlaying ?? false;
    final position = pc?.value.position.inMilliseconds ?? startMs;
    final outputs = isVideo
        ? [
            ClipOutput.video,
            if (info?.hasAudio ?? false) ClipOutput.mp3,
            ClipOutput.gif,
          ]
        : [ClipOutput.mp3, ClipOutput.original];
    if (!outputs.contains(output)) output = outputs.first;
    String sub(ClipOutput o) => switch (o) {
      ClipOutput.video => [
        item.extension.toUpperCase(),
        if (info?.height != null) '${info!.height}p',
      ].join(' · '),
      ClipOutput.mp3 => 'MP3 · 192k',
      ClipOutput.gif => t.noSound,
      ClipOutput.original => _originalLabel,
    };
    String title(ClipOutput o) => switch (o) {
      ClipOutput.video => t.outVideo,
      ClipOutput.mp3 => t.outAudio,
      ClipOutput.gif => t.outGif,
      ClipOutput.original => t.outOriginal,
    };
    return [
      // Preview.
      ClipRRect(
        borderRadius: BorderRadius.circular(Tok.rCard),
        child: AspectRatio(
          aspectRatio: 16 / 9,
          child: Stack(
            fit: StackFit.expand,
            children: [
              Container(color: Colors.black),
              if (isVideo && pc != null && previewReady)
                FittedBox(
                  fit: BoxFit.contain,
                  child: SizedBox(
                    width: pc.value.size.width,
                    height: pc.value.size.height,
                    child: VideoPlayer(pc),
                  ),
                )
              else
                CoverImage(
                  id: item.id ?? -1,
                  radius: 0,
                  fallback: Center(
                    child: Icon(
                      kindIcon(item.kind),
                      size: 48,
                      color: c.textMuted,
                    ),
                  ),
                ),
              Center(
                child: Material(
                  color: c.primary.withValues(alpha: playing ? 0.5 : 0.95),
                  shape: const CircleBorder(),
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: previewReady && !running ? _togglePreview : null,
                    child: SizedBox.square(
                      dimension: 72,
                      child: previewReady
                          ? Icon(
                              playing
                                  ? Icons.pause_rounded
                                  : Icons.play_arrow_rounded,
                              size: 36,
                              color: c.onPrimary,
                            )
                          : Padding(
                              padding: const EdgeInsets.all(24),
                              child: CircularProgressIndicator(
                                strokeWidth: 2.5,
                                color: c.onPrimary,
                              ),
                            ),
                    ),
                  ),
                ),
              ),
              PositionedDirectional(
                start: 16,
                bottom: 12,
                child: Text(
                  t.preview,
                  style: context.text.labelLarge!.copyWith(color: Colors.white),
                ),
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: Tok.s16),
      _Filmstrip(
        durationMs: durationMs,
        startMs: startMs,
        endMs: endMs,
        playheadMs: position,
        frames: isVideo ? frames : null,
        seed: item.title.hashCode,
        enabled: !running,
        onRange: (s, e) => _setRange(s, e),
        onSeek: (ms) => preview?.seekTo(Duration(milliseconds: ms)),
      ),
      const SizedBox(height: Tok.s16),
      Row(
        children: [
          Expanded(
            child: _TimeField(
              label: t.start,
              ms: startMs,
              enabled: !running,
              invalid: t.badTime,
              onSubmitted: (v) => _setRange(v, endMs),
            ),
          ),
          const SizedBox(width: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: c.primaryTint,
              borderRadius: BorderRadius.circular(40),
            ),
            child: Text(
              t.duration(f.clock(Duration(milliseconds: clipMs))),
              style: context.text.labelLarge!.copyWith(color: c.primaryStrong),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _TimeField(
              label: t.end,
              ms: endMs,
              enabled: !running,
              invalid: t.badTime,
              onSubmitted: (v) => _setRange(startMs, v, seekToStart: false),
            ),
          ),
        ],
      ),
      _label(context, t.saveAs),
      _ChoiceRow(
        enabled: !running,
        selected: outputs.indexOf(output),
        onChanged: (i) => setState(() => output = outputs[i]),
        choices: [for (final o in outputs) (title(o), sub(o))],
      ),
      if (output == ClipOutput.video) ...[
        const SizedBox(height: 10),
        Text(
          t.keyframeNote,
          style: context.text.bodySmall!.copyWith(color: c.textMuted),
        ),
      ],
    ];
  }

  // ---- bottom button -----------------------------------------------------------

  Widget _bottomButton(BuildContext context, ConvertStrings t, ShelfColors c) {
    final f = context.fmt;
    if (jobId != null) {
      final pct = ((fraction ?? 0) * 100).round();
      return SizedBox(
        height: 56,
        child: Row(
          children: [
            Expanded(
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Positioned.fill(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(28),
                      child: LinearProgressIndicator(
                        value: fraction == 0 ? null : fraction,
                        backgroundColor: c.primaryTint,
                        color: c.primary,
                      ),
                    ),
                  ),
                  Text(
                    '${t.working} ${f.percent(pct / 100)}',
                    style: context.text.titleSmall!.copyWith(
                      color: c.onPrimary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            OutlinedButton(onPressed: _cancel, child: Text(t.cancel)),
          ],
        ),
      );
    }
    final hasAudio = info?.hasAudio ?? false;
    final String label;
    final int? size;
    final IconData icon;
    final bool enabled;
    if (tab == 0) {
      label = t.convertButton(_formatName(format));
      size = convertEstimate(format, kbps);
      icon = Icons.music_note_rounded;
      enabled = hasAudio;
    } else {
      label = t.saveClip;
      size = trimEstimate(output);
      icon = Icons.content_cut_rounded;
      enabled = clipMs >= 500;
    }
    return SizedBox(
      height: 56,
      width: double.infinity,
      child: FilledButton.icon(
        icon: Icon(icon),
        onPressed: enabled ? _run : null,
        label: Text(
          size == null ? label : '$label · ≈ ${f.bytes(size)}',
          style: context.text.titleSmall!.copyWith(color: c.onPrimary),
        ),
      ),
    );
  }
}

// ---- pieces ------------------------------------------------------------------

/// Two-way pill switch under the item row.
class _Tabs extends StatelessWidget {
  const _Tabs({
    required this.index,
    required this.labels,
    required this.icons,
    required this.onChanged,
    required this.enabled,
  });
  final int index;
  final List<String> labels;
  final List<IconData> icons;
  final ValueChanged<int> onChanged;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(40),
        border: Border.all(color: c.divider),
      ),
      child: Row(
        children: [
          for (var i = 0; i < labels.length; i++)
            Expanded(
              child: Material(
                color: i == index ? c.primary : Colors.transparent,
                borderRadius: BorderRadius.circular(34),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: enabled && i != index ? () => onChanged(i) : null,
                  child: SizedBox(
                    height: 48,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          icons[i],
                          size: 20,
                          color: i == index ? c.onPrimary : c.textSoft,
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            labels[i],
                            overflow: TextOverflow.ellipsis,
                            style: context.text.titleSmall!.copyWith(
                              color: i == index ? c.onPrimary : c.textSoft,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// A row of option boxes, each with a title and a small line.
class _ChoiceRow extends StatelessWidget {
  const _ChoiceRow({
    required this.choices,
    required this.selected,
    required this.onChanged,
    this.enabled = true,
  });
  final List<(String, String)> choices;
  final int selected;
  final ValueChanged<int> onChanged;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Opacity(
      opacity: enabled ? 1 : 0.5,
      child: Row(
        children: [
          for (var i = 0; i < choices.length; i++) ...[
            if (i > 0) const SizedBox(width: 10),
            Expanded(
              child: Material(
                color: i == selected ? c.primary : Colors.transparent,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(Tok.rRow),
                  side: BorderSide(
                    color: i == selected ? c.primary : c.divider,
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: enabled ? () => onChanged(i) : null,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: 12,
                      horizontal: 6,
                    ),
                    child: Column(
                      children: [
                        Text(
                          choices[i].$1,
                          style: context.text.titleSmall!.copyWith(
                            color: i == selected ? c.onPrimary : c.textPrimary,
                          ),
                        ),
                        if (choices[i].$2.isNotEmpty)
                          Text(
                            choices[i].$2,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: context.text.bodySmall!.copyWith(
                              color: i == selected
                                  ? c.onPrimary.withValues(alpha: 0.8)
                                  : c.textSoft,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// mm:ss.s field; applies on submit or when focus leaves.
class _TimeField extends StatefulWidget {
  const _TimeField({
    required this.label,
    required this.ms,
    required this.onSubmitted,
    required this.enabled,
    required this.invalid,
  });
  final String label;
  final int ms;
  final ValueChanged<int> onSubmitted;
  final bool enabled;
  final String invalid;

  @override
  State<_TimeField> createState() => _TimeFieldState();
}

class _TimeFieldState extends State<_TimeField> {
  late final controller = TextEditingController(text: clipClock(widget.ms));
  final focus = FocusNode();
  String? error;

  @override
  void initState() {
    super.initState();
    focus.addListener(() {
      if (!focus.hasFocus) _apply();
    });
  }

  @override
  void didUpdateWidget(_TimeField old) {
    super.didUpdateWidget(old);
    // A drag on the strip, or this field's value after clamping.
    if (old.ms != widget.ms) controller.text = clipClock(widget.ms);
  }

  @override
  void dispose() {
    controller.dispose();
    focus.dispose();
    super.dispose();
  }

  void _apply() {
    if (controller.text == clipClock(widget.ms)) {
      if (error != null) setState(() => error = null);
      return;
    }
    final v = parseClipClock(controller.text);
    if (v == null) {
      setState(() => error = widget.invalid);
      return;
    }
    setState(() => error = null);
    widget.onSubmitted(v);
    // Clamped to the value it already had: show that value again.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && parseClipClock(controller.text) != widget.ms) {
        controller.text = clipClock(widget.ms);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(Tok.rRow),
        border: Border.all(color: error != null ? c.error : c.divider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            error ?? widget.label,
            style: context.text.bodySmall!.copyWith(
              color: error != null ? c.error : c.textSoft,
            ),
          ),
          TextField(
            controller: controller,
            focusNode: focus,
            enabled: widget.enabled,
            textDirection: TextDirection.ltr,
            textAlign: TextAlign.end,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'[0-9٠-٩:.,٫]')),
            ],
            style: context.text.titleLarge!.copyWith(
              fontWeight: FontWeight.w700,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
            decoration: const InputDecoration(
              isDense: true,
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              filled: false,
              contentPadding: EdgeInsets.symmetric(vertical: 4),
            ),
            onSubmitted: (_) => _apply(),
          ),
        ],
      ),
    );
  }
}

/// Left-to-right strip of frames (a wave for songs) with two green handles
/// for the start and end and a white playhead. Time runs left to right in
/// both languages, like every video timeline.
class _Filmstrip extends StatefulWidget {
  const _Filmstrip({
    required this.durationMs,
    required this.startMs,
    required this.endMs,
    required this.playheadMs,
    required this.frames,
    required this.seed,
    required this.onRange,
    required this.onSeek,
    required this.enabled,
  });
  final int durationMs, startMs, endMs, playheadMs, seed;
  final List<Uint8List?>? frames;
  final void Function(int start, int end) onRange;
  final ValueChanged<int> onSeek;
  final bool enabled;

  @override
  State<_Filmstrip> createState() => _FilmstripState();
}

class _FilmstripState extends State<_Filmstrip> {
  static const handle = 18.0;
  static const height = 64.0;
  int? dragging; // 0 start, 1 end

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Directionality(
      textDirection: TextDirection.ltr,
      child: LayoutBuilder(
        builder: (context, box) {
          final w = box.maxWidth - handle * 2;
          final d = math.max(1, widget.durationMs);
          double x(int ms) => handle + w * ms / d;
          int msAt(double px) => ((px - handle) / w * d).round().clamp(0, d);
          final sx = x(widget.startMs), ex = x(widget.endMs);
          final px = x(widget.playheadMs.clamp(0, d));

          void drag(DragUpdateDetails e) {
            final ms = msAt(e.localPosition.dx);
            if (dragging == 0) {
              widget.onRange(math.min(ms, widget.endMs - 500), widget.endMs);
            } else if (dragging == 1) {
              widget.onRange(
                widget.startMs,
                math.max(ms, widget.startMs + 500),
              );
            }
          }

          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onHorizontalDragStart: widget.enabled
                ? (e) {
                    final dx = e.localPosition.dx;
                    // The nearer handle; the end wins when they touch.
                    dragging = (dx - ex).abs() <= (dx - sx).abs() ? 1 : 0;
                  }
                : null,
            onHorizontalDragUpdate: widget.enabled ? drag : null,
            onHorizontalDragEnd: (_) => dragging = null,
            onTapUp: widget.enabled
                ? (e) {
                    final ms = msAt(e.localPosition.dx);
                    if (ms >= widget.startMs && ms <= widget.endMs) {
                      widget.onSeek(ms);
                    }
                  }
                : null,
            child: SizedBox(
              height: height + 8,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  // Frames.
                  Positioned(
                    left: handle,
                    right: handle,
                    top: 4,
                    height: height,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: widget.frames == null
                          ? CustomPaint(
                              painter: _WavePainter(
                                seed: widget.seed,
                                active: c.textSoft,
                                idle: c.textSoft,
                                bars: 72,
                              ),
                              child: Container(
                                color: c.surface.withValues(alpha: 0.6),
                              ),
                            )
                          : Row(
                              children: [
                                for (
                                  var i = 0;
                                  i < _ConvertScreenState.frameCount;
                                  i++
                                )
                                  Expanded(
                                    child:
                                        i < widget.frames!.length &&
                                            widget.frames![i] != null
                                        ? Image.memory(
                                            widget.frames![i]!,
                                            fit: BoxFit.cover,
                                            height: height,
                                            gaplessPlayback: true,
                                          )
                                        : Container(color: c.raised),
                                  ),
                              ],
                            ),
                    ),
                  ),
                  // Dim outside the range.
                  Positioned(
                    left: handle,
                    width: math.max(0, sx - handle),
                    top: 4,
                    height: height,
                    child: Container(
                      color: Colors.black.withValues(alpha: 0.55),
                    ),
                  ),
                  Positioned(
                    left: ex,
                    right: handle,
                    top: 4,
                    height: height,
                    child: Container(
                      color: Colors.black.withValues(alpha: 0.55),
                    ),
                  ),
                  // Range frame.
                  Positioned(
                    left: sx,
                    width: math.max(0, ex - sx),
                    top: 0,
                    height: height + 8,
                    child: IgnorePointer(
                      child: Container(
                        decoration: BoxDecoration(
                          border: Border.symmetric(
                            horizontal: BorderSide(color: c.primary, width: 4),
                          ),
                        ),
                      ),
                    ),
                  ),
                  _handle(c, sx - handle, left: true),
                  _handle(c, ex, left: false),
                  // Playhead.
                  if (px >= sx && px <= ex)
                    Positioned(
                      left: px - 1.5,
                      top: 0,
                      width: 3,
                      height: height + 8,
                      child: IgnorePointer(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _handle(ShelfColors c, double x, {required bool left}) => Positioned(
    left: x,
    top: 0,
    width: handle,
    height: height + 8,
    child: IgnorePointer(
      child: Container(
        decoration: BoxDecoration(
          color: c.primary,
          borderRadius: BorderRadius.horizontal(
            left: Radius.circular(left ? 10 : 0),
            right: Radius.circular(left ? 0 : 10),
          ),
        ),
        alignment: Alignment.center,
        child: Container(
          width: 3,
          height: 18,
          decoration: BoxDecoration(
            color: c.onPrimary,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
      ),
    ),
  );
}

/// Decorative sound bars: green where [progress] reached (or the middle
/// third when idle), muted elsewhere.
class _WavePainter extends CustomPainter {
  _WavePainter({
    required this.seed,
    required this.active,
    required this.idle,
    this.progress,
    this.bars = 40,
  });
  final int seed;
  final Color active, idle;
  final double? progress;
  final int bars;

  @override
  void paint(Canvas canvas, Size size) {
    final r = math.Random(seed);
    final step = size.width / bars;
    final paint = Paint()
      ..strokeCap = StrokeCap.round
      ..strokeWidth = math.max(2, step * 0.45);
    for (var i = 0; i < bars; i++) {
      final f = i / bars;
      final env = math.sin(math.pi * f) * 0.6 + 0.4;
      final h = size.height * (0.2 + 0.8 * r.nextDouble() * env);
      final on = progress != null ? f <= progress! : f > 0.3 && f < 0.7;
      paint.color = on ? active : idle;
      final xx = step * (i + 0.5);
      canvas.drawLine(
        Offset(xx, (size.height - h) / 2),
        Offset(xx, (size.height + h) / 2),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_WavePainter o) =>
      o.progress != progress || o.active != active || o.seed != seed;
}
