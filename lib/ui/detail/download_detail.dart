import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/services.dart';
import '../../app/strings.dart';
import '../../core/theme/background.dart';
import '../../core/theme/tokens.dart';
import '../../data/models.dart';
import '../../engine/errors.dart';
import '../../l10n/app_localizations.dart';
import '../add/add_sheet.dart';
import '../widgets/common.dart';

void openDownloadDetail(BuildContext context, Item item) {
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => DownloadDetailScreen(itemId: item.id!),
    ),
  );
}

/// S4: one in-progress or failed item (design §2 S4, §3.5 lanes).
class DownloadDetailScreen extends StatelessWidget {
  const DownloadDetailScreen({super.key, required this.itemId});
  final int itemId;

  @override
  Widget build(BuildContext context) {
    final s = context.services;
    final l = S.of(context);
    return ShelfBackground(
      child: Scaffold(
        appBar: AppBar(leading: const BackButton()),
        body: ListenableBuilder(
          listenable: s.engine,
          builder: (context, _) {
            final item = s.engine.queue
                .where((i) => i.id == itemId)
                .firstOrNull;
            if (item == null) {
              // Finished or removed while open.
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (context.mounted) Navigator.of(context).maybePop();
              });
              return const SizedBox.shrink();
            }
            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
              children: [
                Text(
                  item.fileName,
                  style: context.text.titleMedium,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 24),
                if (item.state == DownloadState.failed)
                  _FailedPanel(item: item)
                else
                  _ProgressPanel(item: item),
                const SizedBox(height: 24),
                _InfoCard(item: item),
                const SizedBox(height: 24),
                if (item.state != DownloadState.failed)
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: () => item.state == DownloadState.paused
                              ? s.engine.resume(item.id!)
                              : s.engine.pause(item.id!),
                          icon: Icon(
                            item.state == DownloadState.paused
                                ? Icons.play_arrow_rounded
                                : Icons.pause_rounded,
                          ),
                          label: Text(
                            item.state == DownloadState.paused
                                ? l.resume
                                : l.pause,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      TextButton(
                        onPressed: () async {
                          await s.engine.cancel(item.id!);
                        },
                        child: Text(l.cancel),
                      ),
                    ],
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _ProgressPanel extends StatelessWidget {
  const _ProgressPanel({required this.item});
  final Item item;

  @override
  Widget build(BuildContext context) {
    final s = context.services;
    final l = S.of(context);
    final c = context.colors;
    final f = context.fmt;
    final live = s.engine.live(item.id!);
    final fraction = item.fraction;
    final color = item.state == DownloadState.paused ? c.info : c.progress;
    return Column(
      children: [
        SizedBox.square(
          dimension: 160,
          child: Stack(
            alignment: Alignment.center,
            children: [
              TweenAnimationBuilder<double>(
                tween: Tween(end: fraction ?? 0),
                duration: const Duration(milliseconds: 250),
                builder: (context, v, _) => CustomPaint(
                  size: const Size.square(160),
                  painter: _Ring(
                    value: fraction == null ? null : v,
                    color: color,
                    track: c.progressTrack == c.bg ? c.raised : c.progressTrack,
                    rtl: Directionality.of(context) == TextDirection.rtl,
                  ),
                ),
              ),
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    fraction == null ? '—' : f.percent(fraction),
                    style: context.text.headlineSmall!.copyWith(
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  Text(
                    item.totalBytes == null
                        ? f.bytes(item.downloadedBytes)
                        : l.progressOf(
                            f.bytes(item.downloadedBytes),
                            f.bytes(item.totalBytes),
                          ),
                    style: context.text.bodySmall,
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Semantics(
          label: l.speedLabel,
          value: live == null ? null : f.speed(live.speed),
          child: Text(
            l.downloadMeta(item, live, f, wifiOnly: false),
            style: context.text.bodyMedium!.copyWith(color: c.textSoft),
            textAlign: TextAlign.center,
          ),
        ),
        if (live != null && live.speedHistory.length > 1) ...[
          const SizedBox(height: 12),
          SizedBox(
            height: 48,
            width: double.infinity,
            child: CustomPaint(
              painter: _Sparkline(live.speedHistory, c.secondary),
            ),
          ),
        ],
        if (live?.serverLimitedTo != null || item.partsLimit != null) ...[
          const SizedBox(height: 8),
          Text(
            l.serverLimited(
              f.integer(live?.serverLimitedTo ?? item.partsLimit!),
            ),
            style: context.text.bodySmall!.copyWith(color: c.warning),
          ),
        ],
        if (item.restarted) ...[
          const SizedBox(height: 8),
          Text(l.restartedNote, style: context.text.bodySmall),
        ],
        if (live != null && live.parts.length > 1) ...[
          const SizedBox(height: 16),
          _PartLanes(parts: live.parts),
        ],
        if (item.acceptRanges &&
            item.totalBytes != null &&
            item.totalBytes! >= 4000000) ...[
          const SizedBox(height: 16),
          PartsSelector(
            value: item.partsRequested,
            onChanged: item.state == DownloadState.running
                ? null
                : (v) => s.engine.setParts(item.id!, v),
          ),
          if (item.state == DownloadState.running)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(l.partsPausedHint, style: context.text.bodySmall),
            ),
        ],
      ],
    );
  }
}

class _PartLanes extends StatelessWidget {
  const _PartLanes({required this.parts});
  final List<dynamic> parts;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final f = context.fmt;
    final l = S.of(context);
    final done = parts.where((p) => p.done as bool).length;
    return Semantics(
      label: l.partsDone(f.integer(parts.length), f.integer(done)),
      child: ExcludeSemantics(
        child: Column(
          children: [
            for (var i = 0; i < parts.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(
                  children: [
                    SizedBox(
                      width: 20,
                      child: Text(
                        f.integer(i + 1),
                        style: context.text.labelSmall,
                      ),
                    ),
                    Expanded(
                      child: ShelfProgressBar(
                        height: 4,
                        value: parts[i].length == 0
                            ? 1
                            : parts[i].downloaded / parts[i].length,
                        color: parts[i].done as bool
                            ? c.primaryTint
                            : c.progress,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _FailedPanel extends StatelessWidget {
  const _FailedPanel({required this.item});
  final Item item;

  @override
  Widget build(BuildContext context) {
    final s = context.services;
    final l = S.of(context);
    final c = context.colors;
    final code = item.errorCode ?? ErrorCode.unknown;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              color: c.errorTint,
              shape: BoxShape.circle,
            ),
            child: Icon(Icons.error_rounded, color: c.error, size: 32),
          ),
        ),
        const SizedBox(height: 16),
        Text(
          l.errorMessage(code),
          style: context.text.titleMedium,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 4),
        Text(
          l.errorAction(code),
          style: context.text.bodyMedium!.copyWith(color: c.textMuted),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 20),
        if (code.canRetry)
          FilledButton(
            onPressed: () => s.engine.retry(item.id!),
            child: Text(l.retry),
          ),
        const SizedBox(height: 8),
        OutlinedButton(
          onPressed: () => s.engine.cancel(item.id!),
          child: Text(l.remove),
        ),
        const SizedBox(height: 16),
        Theme(
          data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
          child: Container(
            decoration: BoxDecoration(
              color: c.raised,
              borderRadius: BorderRadius.circular(Tok.rField),
            ),
            child: ExpansionTile(
              title: Text(l.technicalDetails, style: context.text.titleSmall),
              childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              children: [
                SelectableText(
                  item.errorDetail ?? '',
                  textDirection: TextDirection.ltr,
                  style: context.text.bodySmall,
                ),
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: TextButton.icon(
                    icon: const Icon(Icons.copy_rounded, size: 18),
                    label: Text(l.copy),
                    onPressed: () => Clipboard.setData(
                      ClipboardData(text: item.errorDetail ?? ''),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({required this.item});
  final Item item;

  @override
  Widget build(BuildContext context) {
    final l = S.of(context);
    final f = context.fmt;
    Widget row(String k, String v, {bool ltr = false}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 120, child: Text(k, style: context.text.bodySmall)),
          Expanded(
            child: Text(
              v,
              textDirection: ltr ? TextDirection.ltr : null,
              style: context.text.bodyMedium,
            ),
          ),
        ],
      ),
    );
    return ShelfCard(
      radius: Tok.rCard,
      child: Column(
        children: [
          row(l.detailHost, item.host, ltr: true),
          row(l.detailFormat, item.extension.toUpperCase()),
          row(l.detailSize, f.bytes(item.totalBytes)),
          row(l.detailResumable, item.acceptRanges ? l.yes : l.cantResume),
          row(l.detailRetries, f.integer(item.retryCount)),
          if (item.isInsecure) row('HTTP', l.insecure),
        ],
      ),
    );
  }
}

class _Ring extends CustomPainter {
  _Ring({
    required this.value,
    required this.color,
    required this.track,
    required this.rtl,
  });
  final double? value;
  final Color color, track;
  final bool rtl;

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 8.0;
    final rect = (Offset.zero & size).deflate(stroke / 2);
    final base = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect, 0, math.pi * 2, false, base..color = track);
    final v = value ?? 0.25;
    // Counter-clockwise from the top in Arabic (§9).
    final sweep = math.pi * 2 * v * (rtl ? -1 : 1);
    canvas.drawArc(rect, -math.pi / 2, sweep, false, base..color = color);
  }

  @override
  bool shouldRepaint(_Ring o) => o.value != value || o.color != color;
}

class _Sparkline extends CustomPainter {
  _Sparkline(this.points, this.color);
  final List<double> points;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final maxV = points.reduce(math.max);
    if (maxV <= 0) return;
    final path = Path();
    for (var i = 0; i < points.length; i++) {
      final x = size.width * i / (points.length - 1);
      final y = size.height - size.height * points[i] / maxV;
      i == 0 ? path.moveTo(x, y) : path.lineTo(x, y);
    }
    final fill = Path.from(path)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(fill, Paint()..color = color.withValues(alpha: 0.1));
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(_Sparkline o) => true;
}
