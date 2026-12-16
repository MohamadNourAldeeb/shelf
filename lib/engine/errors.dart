import 'dart:async';
import 'dart:io';

/// FR-28. Every failure maps to exactly one code.
enum ErrorCode {
  noNetwork,
  timeout,
  serverError,
  forbidden,
  notFound,
  linkExpired,
  notMedia,
  storageFull,
  fileTooLarge,
  writeFailed,

  /// yt-dlp couldn't get the media from the site (private, removed,
  /// region-locked, or the site changed).
  siteFailed,

  /// YouTube wants a signed-in browser ("confirm you're not a bot").
  botCheck,
  unknown;

  /// Transient failures retry automatically (FR-24).
  bool get isTransient =>
      this == timeout || this == serverError || this == noNetwork;

  /// Whether a Retry button makes sense for this error.
  bool get canRetry =>
      this != notFound && this != notMedia && this != fileTooLarge;
}

/// A failure with its code, the raw technical detail (FR-29), and an
/// optional `Retry-After` hint.
class DownloadException implements Exception {
  DownloadException(this.code, this.detail, {this.retryAfter, this.httpStatus});

  final ErrorCode code;
  final String detail;
  final Duration? retryAfter;
  final int? httpStatus;

  @override
  String toString() => 'DownloadException(${code.name}): $detail';
}

/// Thrown internally when the server returns 200 to a ranged request
/// (FR-22, FR-51): the partial data is no longer valid.
class RangeIgnoredException implements Exception {}

/// Thrown internally when a pause or cancel interrupts a transfer.
class TransferCancelled implements Exception {}

const _transientStatuses = {408, 429, 500, 502, 503, 504};

/// Maps an HTTP status to an error (FR-24, FR-28). [resumed] is true when
/// the item already received data earlier, so a 403 means the link expired.
DownloadException errorForStatus(
  int status, {
  required bool resumed,
  String? retryAfter,
  String? url,
}) {
  final detail = 'HTTP $status${url == null ? '' : ' · $url'}';
  Duration? after;
  if (retryAfter != null) {
    final seconds = int.tryParse(retryAfter.trim());
    if (seconds != null) {
      after = Duration(seconds: seconds.clamp(0, 600));
    } else {
      try {
        final date = HttpDate.parse(retryAfter);
        final diff = date.difference(DateTime.now());
        after = diff.isNegative
            ? Duration.zero
            : (diff > const Duration(minutes: 10)
                  ? const Duration(minutes: 10)
                  : diff);
      } catch (_) {}
    }
  }
  if (status == 401 || status == 403) {
    return DownloadException(
      resumed && status == 403 ? ErrorCode.linkExpired : ErrorCode.forbidden,
      detail,
      httpStatus: status,
    );
  }
  // A signed link that ran out mid-download often answers 410 Gone.
  if (status == 410 && resumed) {
    return DownloadException(ErrorCode.linkExpired, detail, httpStatus: status);
  }
  if (status == 404 || status == 410) {
    return DownloadException(ErrorCode.notFound, detail, httpStatus: status);
  }
  if (status == 408 || status == 504) {
    return DownloadException(
      ErrorCode.timeout,
      detail,
      retryAfter: after,
      httpStatus: status,
    );
  }
  if (_transientStatuses.contains(status) || status >= 500) {
    return DownloadException(
      ErrorCode.serverError,
      detail,
      retryAfter: after,
      httpStatus: status,
    );
  }
  return DownloadException(ErrorCode.unknown, detail, httpStatus: status);
}

/// Maps an exception thrown during a transfer to an error.
DownloadException errorForException(Object e) {
  if (e is DownloadException) return e;
  final detail = '${e.runtimeType}: $e';
  if (e is TimeoutException) {
    return DownloadException(ErrorCode.timeout, detail);
  }
  if (e is HandshakeException || e is TlsException) {
    // NFR-14: certificate errors are not bypassable and not retried.
    return DownloadException(ErrorCode.unknown, detail);
  }
  if (e is SocketException) {
    final os = e.osError?.message.toLowerCase() ?? '';
    if (os.contains('no space')) {
      return DownloadException(ErrorCode.storageFull, detail);
    }
    if (e.message.toLowerCase().contains('failed host lookup') ||
        os.contains('network is unreachable') ||
        os.contains('no address associated')) {
      return DownloadException(ErrorCode.noNetwork, detail);
    }
    return DownloadException(ErrorCode.timeout, detail);
  }
  if (e is HttpException) return DownloadException(ErrorCode.timeout, detail);
  if (e is FileSystemException) {
    final os = e.osError?.message.toLowerCase() ?? '';
    if (os.contains('no space') ||
        e.osError?.errorCode == 28 ||
        e.osError?.errorCode == 112) {
      return DownloadException(ErrorCode.storageFull, detail);
    }
    return DownloadException(ErrorCode.writeFailed, detail);
  }
  return DownloadException(ErrorCode.unknown, detail);
}
