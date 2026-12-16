import '../core/format.dart';
import '../core/text.dart';
import '../data/models.dart';
import '../engine/download_engine.dart';
import '../engine/errors.dart';
import '../l10n/app_localizations.dart';
import '../platform/platform_bridge.dart';

/// Strings that combine several values: error messages (FR-28) and the
/// status line of a download.
extension ShelfStrings on S {
  String errorMessage(ErrorCode code) => switch (code) {
    ErrorCode.noNetwork => err_noNetwork,
    ErrorCode.timeout => err_timeout,
    ErrorCode.serverError => err_serverError,
    ErrorCode.forbidden => err_forbidden,
    ErrorCode.notFound => err_notFound,
    ErrorCode.linkExpired => err_linkExpired,
    ErrorCode.notMedia => err_notMedia,
    ErrorCode.storageFull => err_storageFull,
    ErrorCode.fileTooLarge => err_fileTooLarge,
    ErrorCode.writeFailed => err_writeFailed,
    ErrorCode.siteFailed => err_siteFailed,
    ErrorCode.botCheck => err_botCheck,
    ErrorCode.unknown => err_unknown,
  };

  String errorAction(ErrorCode code) => switch (code) {
    ErrorCode.noNetwork => act_noNetwork,
    ErrorCode.timeout => act_timeout,
    ErrorCode.serverError => act_serverError,
    ErrorCode.forbidden => act_forbidden,
    ErrorCode.notFound => act_notFound,
    ErrorCode.linkExpired => act_linkExpired,
    ErrorCode.notMedia => act_notMedia,
    ErrorCode.storageFull => act_storageFull,
    ErrorCode.fileTooLarge => act_fileTooLarge,
    ErrorCode.writeFailed => act_writeFailed,
    ErrorCode.siteFailed => act_siteFailed,
    ErrorCode.botCheck => act_botCheck,
    ErrorCode.unknown => act_unknown,
  };

  /// "12.4 of 27 MB · 1.2 MB/s · 3 min left", or the state text.
  String downloadMeta(
    Item item,
    LiveStats? live,
    ShelfFormat f, {
    required bool wifiOnly,
  }) {
    switch (item.state) {
      case DownloadState.failed:
        return errorMessage(item.errorCode ?? ErrorCode.unknown);
      case DownloadState.paused:
        return paused;
      case DownloadState.waitingForNetwork:
        return wifiOnly ? waitingWifi : waitingNetwork;
      case DownloadState.queued:
        return queued;
      default:
    }
    if (live?.retryAt != null) {
      final left = live!.retryAt!.difference(DateTime.now());
      return retrying(
        f.integer(item.retryCount),
        f.eta(left.isNegative ? Duration.zero : left),
      );
    }
    final parts = <String>[
      item.totalBytes == null
          ? f.bytes(item.downloadedBytes)
          : progressOf(
              f.bytes(item.downloadedBytes).split(' ').first,
              f.bytes(item.totalBytes),
            ),
      if (live != null && live.speed > 0) f.speed(live.speed),
      if (live?.eta != null) remaining(f.eta(live!.eta!)),
    ];
    return parts.join(' · ');
  }

  ActiveDownload describe(
    Item item,
    LiveStats live,
    ShelfFormat f, {
    required bool wifiOnly,
  }) {
    final fraction = item.fraction;
    final meta = downloadMeta(item, live, f, wifiOnly: wifiOnly);
    final text = [
      if (fraction != null && item.state == DownloadState.running)
        f.percent(fraction),
      meta,
    ].join(' · ');
    return ActiveDownload(
      id: item.id!,
      name: isolate(item.fileName),
      state: item.state,
      fraction: fraction,
      downloaded: item.downloadedBytes,
      total: item.totalBytes,
      speed: live.speed,
      parts: live.activeParts,
      statusText: text,
      kind: item.kind.name,
      percentText: fraction == null ? null : f.percent(fraction),
      metaText: meta,
      title: isolate(cleanTitle(item.title)),
      label: _notifLabel(item, fraction, f, wifiOnly),
      shortText: _notifLine(item, live, fraction, f, wifiOnly),
      speedText:
          item.state == DownloadState.running && live.speed > 0
              ? f.speed(live.speed)
              : null,
    );
  }

  /// The notification header's short word: the percent while it runs,
  /// otherwise what it is waiting on.
  String? _notifLabel(
    Item item,
    double? fraction,
    ShelfFormat f,
    bool wifiOnly,
  ) => switch (item.state) {
    DownloadState.running => fraction == null ? null : f.percent(fraction),
    DownloadState.paused => n_pausedShort,
    DownloadState.waitingForNetwork =>
      wifiOnly ? n_waitWifiShort : n_waitNetShort,
    DownloadState.queued => queued,
    _ => null,
  };

  /// One line under the name: "20 of 45 MB · 3 min left", or what happens
  /// next when it is not running.
  String _notifLine(
    Item item,
    LiveStats live,
    double? fraction,
    ShelfFormat f,
    bool wifiOnly,
  ) {
    switch (item.state) {
      case DownloadState.paused:
        return fraction == null ? paused : n_pausedAt(f.percent(fraction));
      case DownloadState.waitingForNetwork:
        return wifiOnly ? n_waitWifiHint : n_waitNetHint;
      case DownloadState.queued:
        return n_queuedHint;
      default:
    }
    if (live.retryAt != null) {
      final left = live.retryAt!.difference(DateTime.now());
      return retrying(
        f.integer(item.retryCount),
        f.eta(left.isNegative ? Duration.zero : left),
      );
    }
    return [
      item.totalBytes == null
          ? f.bytes(item.downloadedBytes)
          : progressOf(
              f.bytes(item.downloadedBytes).split(' ').first,
              f.bytes(item.totalBytes),
            ),
      if (live.eta != null) remaining(f.eta(live.eta!)),
    ].join(' · ');
  }

  /// The notification's per-download strings that depend on counts.
  Map<String, String> notificationTotals(
    ({int count, double speed, double? fraction}) agg,
    Duration? eta,
    int total,
    ShelfFormat f,
  ) => {
    'aggTitle': n_downloadingOf(f.integer(agg.count), f.integer(total)),
    'aggPercent': agg.fraction == null ? '' : f.percent(agg.fraction!),
    'aggLine': [
      if (eta != null) remaining(f.eta(eta)),
      if (agg.speed > 0) f.speed(agg.speed),
    ].join(' · '),
  };

  /// Underscores and repeated spaces out of a file's title.
  static String cleanTitle(String title) {
    final t = title.replaceAll('_', ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
    return t.isEmpty ? title : t;
  }

  NotificationStrings notificationStrings() => NotificationStrings({
    'channelActive': n_active,
    'channelDone': n_done,
    'channelFailed': n_failed,
    'completedTitle': n_completedTitle,
    'failedTitle': n_failedTitle,
    'allPaused': n_allPaused,
    'pause': pause,
    'pauseAll': pauseAll,
    'resumeAll': resumeAll,
    'cancel': cancel,
    'retry': retry,
    'share': share,
    'open': open,
    'showInFolder': showInFolder,
    'downloadingMany': n_downloading('%d'),
    'resume': resume,
    'play': play,
    'pausedShort': n_pausedShort,
    'doneShort': n_doneShort,
    'failedShort': n_failedShort,
    'doneMany': n_doneMany('%d'),
    'inLibrary': n_inLibrary,
    'openApp': n_openApp,
    'openLibrary': n_openLibrary,
  });
}
