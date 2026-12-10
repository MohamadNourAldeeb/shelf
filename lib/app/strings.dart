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
    final text = [
      if (fraction != null && item.state == DownloadState.running)
        f.percent(fraction),
      downloadMeta(item, live, f, wifiOnly: wifiOnly),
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
    );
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
  });
}
