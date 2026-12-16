import 'dart:async';
import 'dart:collection';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;

import '../core/urls.dart';
import '../data/item_repository.dart';
import '../data/models.dart';
import '../core/save_folders.dart';
import '../data/settings.dart';
import '../extractor/extractor.dart';
import '../extractor/site.dart';
import '../platform/platform_bridge.dart';
import 'errors.dart';
import 'playlist.dart';
import 'schedule.dart';
import 'cover_art.dart';
import 'probe.dart';
import 'segments.dart';
import 'site_transfer.dart';
import 'transfer.dart';

/// Live numbers for a running item. Never persisted.
class LiveStats {
  final _samples = Queue<(DateTime, int)>();
  double speed = 0; // bytes/s, 3 s moving average
  Duration? eta;
  int activeParts = 0;
  List<Segment> parts = const [];
  DateTime? retryAt;
  int? serverLimitedTo;
  final speedHistory = <double>[]; // last 60 s, one point per second
  DateTime? startedAt;
  int startBytes = 0;

  void sample(int downloaded, int? total) {
    final now = DateTime.now();
    _samples.addLast((now, downloaded));
    while (_samples.length > 1 &&
        now.difference(_samples.first.$1) > const Duration(seconds: 3)) {
      _samples.removeFirst();
    }
    if (_samples.length >= 2) {
      final dt = now.difference(_samples.first.$1).inMilliseconds / 1000;
      if (dt > 0) speed = (downloaded - _samples.first.$2) / dt;
    }
    final running = startedAt == null
        ? Duration.zero
        : now.difference(startedAt!);
    eta = total != null && speed > 0 && running > const Duration(seconds: 5)
        ? Duration(seconds: ((total - downloaded) / speed).ceil())
        : null;
  }
}

/// Things the UI reacts to once (animations, snackbars, library refresh).
sealed class EngineEvent {}

class ItemCompleted extends EngineEvent {
  ItemCompleted(this.item);
  final Item item;
}

class ItemFailed extends EngineEvent {
  ItemFailed(this.item);
  final Item item;
}

class ItemAdded extends EngineEvent {
  ItemAdded(this.item);
  final Item item;
}

/// Result of checking a URL before queueing it.
sealed class AddCheck {}

class AddReady extends AddCheck {
  AddReady(this.url, this.probe, {this.duplicateInLibrary});
  final String url;
  final ProbeResult probe;

  /// FR-8: already in the library; the UI asks "open it / download again".
  final Item? duplicateInLibrary;
}

class AddAlreadyQueued extends AddCheck {
  AddAlreadyQueued(this.item);
  final Item item;
}

class AddFailed extends AddCheck {
  AddFailed(this.error);
  final DownloadException error;
}

/// A site link (YouTube, …) resolved by yt-dlp: the sheet shows its
/// qualities and "audio only".
class AddSite extends AddCheck {
  AddSite(this.url, this.extraction, {this.duplicateInLibrary});
  final String url;
  final Extraction extraction;
  final Item? duplicateInLibrary;
}

/// Offline: accepted without a probe (NFR-7).
class AddOffline extends AddCheck {
  AddOffline(this.url, {this.duplicateInLibrary});
  final String url;

  /// Already downloaded: it can play from the phone with no internet.
  final Item? duplicateInLibrary;
}

/// What the add sheet needs. The app's [DownloadEngine] implements it; the
/// Android overlay (a separate Flutter engine) uses [OverlayAdder], which
/// writes to the database and wakes the main engine.
abstract interface class Adder {
  Future<AddCheck> check(String url);

  /// [schedule]: a deferred start (engine/schedule.dart), null = now.
  Future<Item> add(
    AddReady ready, {
    int? parts,
    String? title,
    String? schedule,
  });
  Future<Item> addOffline(String url);
  Future<Item> addSite(
    AddSite site,
    MediaFormat format, {
    String? title,
    String? schedule,
  });

  /// A whole playlist or channel (0.5): [picked] videos, one quality.
  Future<DownloadGroup> addGroup(
    DownloadGroup group,
    List<PlaylistEntry> picked, {
    String? schedule,
  });

  /// Reads a playlist or channel (flat, no formats). Throws
  /// DownloadException.
  Future<PlaylistInfo> readList(String url, {ChannelScope? scope});
  NetworkStatus get network;
}

/// A playlist or channel link: the sheet lists its videos (0.5).
class AddList extends AddCheck {
  AddList(this.url, this.info);
  final String url;
  final PlaylistInfo info;
}

/// Reads [url] as a list through the site engine (shared by both adders).
Future<PlaylistInfo> readPlaylist(
  PlatformBridge bridge,
  String url, {
  ChannelScope? scope,
}) async {
  final uri = Uri.parse(url);
  final channel = isChannelUrl(uri);
  final target = channel ? channelVideosUrl(url) : url;
  final limit = !channel
      ? 1000
      : switch (scope ?? ChannelScope.latest50) {
          ChannelScope.latest50 => 50,
          ChannelScope.lastMonth => 100,
          ChannelScope.all => 1000,
        };
  final String json;
  try {
    json = await bridge.sitePlaylist(
      target,
      limit: limit,
      dates: channel && scope == ChannelScope.lastMonth,
    );
  } on SiteEngineException catch (e) {
    throw siteError(e.message);
  }
  try {
    final info = parsePlaylist(json, url: url, isChannel: channel);
    if (info.entries.isEmpty) {
      throw DownloadException(ErrorCode.notMedia, 'empty list');
    }
    if (channel && scope == ChannelScope.lastMonth) {
      return PlaylistInfo(
        url: info.url,
        title: info.title,
        channel: info.channel,
        isChannel: true,
        entries: lastMonth(info.entries, DateTime.now()),
        count: info.count,
        thumbUrl: info.thumbUrl,
      );
    }
    return info;
  } on FormatException catch (e) {
    throw DownloadException(ErrorCode.siteFailed, 'bad playlist JSON: $e');
  }
}

/// Inserts a group and its items (shared by both adders).
Future<(DownloadGroup, List<Item>)> insertGroup(
  ItemRepository repo,
  PlatformBridge bridge,
  DownloadGroup group,
  List<PlaylistEntry> picked, {
  String? schedule,
}) async {
  final g = await repo.insertGroup(group);
  final canMerge = await bridge.siteCanMerge();
  final items = buildGroupItems(
    g,
    picked,
    selector: selectorFor(
      height: g.height,
      audioOnly: g.audioOnly,
      canMerge: canMerge,
    ),
    canMerge: canMerge,
    firstOrder: await repo.nextQueueOrder(),
    schedule: schedule,
  );
  for (final item in items) {
    await repo.insert(item);
  }
  return (g, items);
}

Item buildSiteItem(
  AddSite site,
  MediaFormat format, {
  required Settings settings,
  required double order,
  String? title,
  String? schedule,
}) {
  final name = (title == null || title.trim().isEmpty)
      ? site.extraction.title
      : title;
  return Item(
    url: site.url,
    normalizedUrl: normalizeUrl(site.url),
    title: sanitizeBaseName(name).isEmpty
        ? defaultTitle(DateTime.now())
        : sanitizeBaseName(name),
    extension: format.extension,
    mime: mimeForExtension(format.extension, format.kind),
    kind: format.kind,
    state: DownloadState.queued,
    totalBytes: format.totalBytes,
    partsRequested: 1,
    createdAt: DateTime.now(),
    queueOrder: order,
    durationMs: site.extraction.durationMs,
    extractor: 'ytdlp',
    formatId: format.id,
    thumbUrl: site.extraction.thumbnailUrl,
    schedule: schedule,
  );
}

/// Builds a queued item from a probe (shared by both adders).
Item buildQueuedItem(
  AddReady ready, {
  required Settings settings,
  required double order,
  int? parts,
  String? title,
  String? schedule,
}) {
  final probe = ready.probe;
  return Item(
    url: ready.url,
    normalizedUrl: normalizeUrl(ready.url),
    finalUrl: probe.finalUrl,
    title: (title == null || title.trim().isEmpty)
        ? probe.title
        : sanitizeBaseName(title),
    extension: probe.extension,
    mime: probe.contentType ?? mimeForExtension(probe.extension, probe.kind),
    kind: probe.kind,
    state: DownloadState.queued,
    totalBytes: probe.totalBytes,
    acceptRanges: probe.acceptRanges,
    etag: probe.etag,
    lastModified: probe.lastModified,
    partsRequested: probe.canSegment ? (parts ?? settings.defaultParts) : 1,
    createdAt: DateTime.now(),
    queueOrder: order,
    schedule: schedule,
  );
}

Item buildOfflineItem(
  String url, {
  required Settings settings,
  required double order,
}) {
  final uri = Uri.parse(url);
  final ext = urlExtension(uri);
  final (base, _) = splitExtension(fileNameFromUrl(uri) ?? '');
  return Item(
    url: url,
    normalizedUrl: normalizeUrl(url),
    title: sanitizeBaseName(base).isEmpty
        ? defaultTitle(DateTime.now())
        : sanitizeBaseName(base),
    extension: ext,
    kind: kindForExtension(ext) ?? MediaKind.video,
    state: DownloadState.waitingForNetwork,
    partsRequested: settings.defaultParts,
    createdAt: DateTime.now(),
    queueOrder: order,
    probed: false,
  );
}

/// Duplicate check + probe (FR-6…FR-8), shared by both adders. Known
/// sites go straight to yt-dlp; any other page that isn't a media file is
/// tried with yt-dlp too.
Future<AddCheck> checkUrl(
  String url, {
  required ItemRepository repo,
  required bool online,
  SiteExtractor? site,
  HttpClientFactory clientFactory = defaultHttpClient,
}) async {
  // A playlist or channel (0.5): list its videos, no duplicate check.
  if (isListUrl(url) &&
      online &&
      site != null &&
      await site.bridge.siteEngineAvailable()) {
    try {
      return AddList(url, await readPlaylist(site.bridge, url));
    } on DownloadException catch (e) {
      return AddFailed(e);
    }
  }
  final ytId = youtubeId(url);
  final existing =
      await repo.findByNormalizedUrl(normalizeUrl(url)) ??
      (ytId == null ? null : await repo.findByYoutubeId(ytId));
  if (existing != null && existing.state.inQueue) {
    return AddAlreadyQueued(existing);
  }
  final dup = existing?.state == DownloadState.completed ? existing : null;
  if (!online) return AddOffline(url, duplicateInLibrary: dup);
  final uri = Uri.parse(url);
  final siteReady = site != null && await site.bridge.siteEngineAvailable();
  Future<AddCheck> trySite(DownloadException? fallback) async {
    try {
      return AddSite(url, await site!.extract(uri), duplicateInLibrary: dup);
    } on DownloadException catch (e) {
      // yt-dlp doesn't know the page either: keep the probe's answer.
      if (fallback != null && e.code == ErrorCode.notMedia) {
        return AddFailed(fallback);
      }
      return AddFailed(e);
    }
  }

  // Stream playlists (caught in the in-app browser) are text files that
  // list the pieces: only yt-dlp can turn them into a video.
  final playlist = RegExp(
    r'\.(m3u8|mpd)$',
    caseSensitive: false,
  ).hasMatch(uri.path);
  if (siteReady && (playlist || SiteExtractor.isKnownSite(uri))) {
    return trySite(null);
  }
  try {
    final result = await probeUrl(url, clientFactory: clientFactory);
    return AddReady(url, result, duplicateInLibrary: dup);
  } on DownloadException catch (e) {
    if (siteReady && e.code == ErrorCode.notMedia) return trySite(e);
    return AddFailed(e);
  }
}

/// The download queue and scheduler (FR-11…FR-31). Shared by Android and
/// desktop; everything OS-specific goes through [PlatformBridge].
class DownloadEngine extends ChangeNotifier implements Adder {
  DownloadEngine({
    required this.repo,
    required this.settings,
    required this.bridge,
    this.clientFactory = defaultHttpClient,
  });

  final ItemRepository repo;
  final Settings settings;
  final PlatformBridge bridge;
  final HttpClientFactory clientFactory;

  final List<Item> _queue = [];
  final Map<int, ActiveTransfer> _transfers = {};
  final Map<int, LiveStats> _live = {};
  final Map<int, Timer> _retryTimers = {};
  final _events = StreamController<EngineEvent>.broadcast();
  NetworkStatus _network = NetworkStatus.unknownOnline;
  Timer? _ticker;
  bool _dirty = false;
  int _tick = 0;
  StreamSubscription<NetworkStatus>? _netSub;
  StreamSubscription<void>? _queueSub;
  StreamSubscription<bool>? _powerSub;
  Timer? _clock;
  bool _charging = true;

  /// Playlists and channels by id (0.5).
  final Map<int, DownloadGroup> _groups = {};

  /// Finished videos per group: count and bytes.
  final Map<int, ({int count, int bytes})> _groupDone = {};

  /// Bytes downloaded today, for the daily cap (0.5).
  String _usageDay = '';
  int _usageBytes = 0;
  final Map<int, int> _lastBytes = {};

  /// Formats the per-item notification line; set by the UI layer so the
  /// engine stays free of localisation.
  ActiveDownload Function(Item item, LiveStats live)? describe;
  NotificationStrings Function()? notificationStrings;

  /// One line for the downloads notification: "45% · 2.8 MB/s · 4 min left".
  String Function(
    ({int count, double speed, double? fraction}) agg,
    Duration? eta,
  )?
  summarize;

  /// The Android notification's totals: "Downloading 2 of 3", the percent
  /// and "4 min left · 2.8 MB/s" ([total] counts every visible item).
  Map<String, String> Function(
    ({int count, double speed, double? fraction}) agg,
    Duration? eta,
    int total,
  )?
  summarizeTotals;

  UnmodifiableListView<Item> get queue => UnmodifiableListView(_queue);
  LiveStats? live(int id) => _live[id];
  Stream<EngineEvent> get events => _events.stream;
  @override
  NetworkStatus get network => _network;

  bool get networkAllowsDownloads =>
      _network.online &&
      !(settings.networkPolicy == NetworkPolicy.unmeteredOnly &&
          _network.metered);

  Future<void> init() async {
    _queue
      ..clear()
      ..addAll(await repo.queue());
    await _loadGroups();
    _usageDay = settings.usageDay;
    _usageBytes = settings.usageBytes;
    _rollDay();
    _charging = await bridge.isCharging();
    _powerSub = bridge.chargingChanges.listen((on) {
      if (on == _charging) return;
      _charging = on;
      _schedule();
      notifyListeners();
    });
    // Scheduled starts and the night window are checked every 30 s.
    _clock = Timer.periodic(const Duration(seconds: 30), (_) {
      if (_rollDay()) notifyListeners();
      _schedule();
    });
    // After process death or reboot, interrupted items continue (FR-16).
    for (final item in _queue) {
      if (item.state == DownloadState.running) {
        item.state = DownloadState.queued;
        await repo.update(item);
      }
    }
    _network = await bridge.currentNetwork();
    _netSub = bridge.networkChanges.listen(_onNetwork);
    _queueSub = bridge.queueChanged.listen((_) => reloadQueue());
    settings.addListener(_schedule);
    _ticker = Timer.periodic(
      const Duration(milliseconds: 250),
      (_) => _onTick(),
    );
    _schedule();
    notifyListeners();
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _netSub?.cancel();
    _queueSub?.cancel();
    _powerSub?.cancel();
    _clock?.cancel();
    settings.removeListener(_schedule);
    for (final t in _transfers.values) {
      t.cancel();
    }
    _events.close();
    super.dispose();
  }

  // ---- adding ------------------------------------------------------------

  /// Probes [url] and checks for duplicates (FR-6…FR-8).
  @override
  Future<AddCheck> check(String url) => checkUrl(
    url,
    repo: repo,
    online: _network.online,
    site: site,
    clientFactory: clientFactory,
  );

  /// yt-dlp for site links.
  late final SiteExtractor site = SiteExtractor(bridge);

  @override
  Future<Item> addSite(
    AddSite r,
    MediaFormat format, {
    String? title,
    String? schedule,
  }) async {
    final item = buildSiteItem(
      r,
      format,
      settings: settings,
      order: await repo.nextQueueOrder(),
      title: title,
      schedule: schedule,
    );
    await repo.insert(item);
    await saveSiteInfo(bridge, item, r.extraction.infoJson);
    return _insert(item, inserted: true);
  }

  @override
  Future<Item> add(
    AddReady ready, {
    int? parts,
    String? title,
    String? schedule,
  }) async => _insert(
    buildQueuedItem(
      ready,
      settings: settings,
      order: await repo.nextQueueOrder(),
      parts: parts,
      title: title,
      schedule: schedule,
    ),
  );

  @override
  Future<PlaylistInfo> readList(String url, {ChannelScope? scope}) =>
      readPlaylist(bridge, url, scope: scope);

  @override
  Future<DownloadGroup> addGroup(
    DownloadGroup group,
    List<PlaylistEntry> picked, {
    String? schedule,
  }) async {
    final (g, items) = await insertGroup(
      repo,
      bridge,
      group,
      picked,
      schedule: schedule,
    );
    _groups[g.id!] = g;
    for (final item in items) {
      item.partialPath = await bridge.partialPathFor(
        item.fileName,
        item.kind,
        item.id!,
      );
      await repo.update(item);
      _queue.add(item);
    }
    if (items.isNotEmpty) _events.add(ItemAdded(items.first));
    _schedule();
    notifyListeners();
    return g;
  }

  /// NFR-7: offline adds skip the probe; it runs when the network returns.
  @override
  Future<Item> addOffline(String url) async => _insert(
    buildOfflineItem(
      url,
      settings: settings,
      order: await repo.nextQueueOrder(),
    ),
  );

  /// Picks up items another engine (the Android overlay) wrote to the
  /// database, then schedules them.
  Future<void> reloadQueue() async {
    await _loadGroups();
    final known = {for (final i in _queue) i.id};
    for (final item in await repo.queue()) {
      if (known.contains(item.id)) continue;
      item.partialPath ??= await bridge.partialPathFor(
        item.fileName,
        item.kind,
        item.id!,
      );
      await repo.update(item);
      _queue.add(item);
      _events.add(ItemAdded(item));
    }
    _schedule();
    notifyListeners();
  }

  Future<Item> _insert(Item item, {bool inserted = false}) async {
    if (!inserted) await repo.insert(item);
    item.partialPath = await bridge.partialPathFor(
      item.fileName,
      item.kind,
      item.id!,
    );
    await repo.update(item);
    _queue.add(item);
    _events.add(ItemAdded(item));
    _schedule();
    notifyListeners();
    return item;
  }

  // ---- user actions ------------------------------------------------------

  Item? _find(int id) => _queue.where((i) => i.id == id).firstOrNull;

  Future<void> pause(int id) async {
    final item = _find(id);
    if (item == null ||
        item.state == DownloadState.paused ||
        item.state == DownloadState.failed) {
      return;
    }
    await _stop(item, DownloadState.paused);
  }

  Future<void> resume(int id) async {
    final item = _find(id);
    if (item == null || item.state != DownloadState.paused) return;
    item.state = DownloadState.queued;
    await repo.update(item);
    _schedule();
    notifyListeners();
  }

  Future<void> retry(int id) async {
    final item = _find(id);
    if (item == null || item.state != DownloadState.failed) return;
    item
      ..state = DownloadState.queued
      ..retryCount =
          0 // FR-26
      ..errorCode = null
      ..errorDetail = null;
    await repo.update(item);
    _schedule();
    notifyListeners();
  }

  /// Cancel = stop and delete partial data (FR-11).
  Future<void> cancel(int id) async {
    final item = _find(id);
    if (item == null) return;
    await _stop(item, DownloadState.cancelled);
    _queue.remove(item);
    await _deletePartial(item);
    await repo.delete(item.id!);
    notifyListeners();
  }

  Future<void> pauseAll() async {
    for (final item in [..._queue]) {
      if (item.state.isActive) await _stop(item, DownloadState.paused);
    }
  }

  Future<void> resumeAll() async {
    for (final item in _queue) {
      if (item.state == DownloadState.paused) {
        item.state = DownloadState.queued;
        await repo.update(item);
      }
    }
    _schedule();
    notifyListeners();
  }

  Future<void> moveToTop(int id) async {
    final item = _find(id);
    if (item == null) return;
    item.queueOrder = await repo.topQueueOrder();
    await repo.update(item);
    _queue.sort((a, b) => a.queueOrder.compareTo(b.queueOrder));
    notifyListeners();
  }

  /// FR-48: change parts while paused; remaining bytes are re-split on resume.
  Future<void> setParts(int id, int parts) async {
    final item = _find(id);
    if (item == null || item.state == DownloadState.running) return;
    item.partsRequested = parts;
    item.partsLimit = null;
    final segs = await repo.segments(id);
    if (segs.isNotEmpty) {
      final replanned = parts == 1 ? segs : replanRemaining(segs, parts: parts);
      await repo.replaceSegments(id, replanned);
    }
    await repo.update(item);
    notifyListeners();
  }

  Future<void> _stop(Item item, DownloadState to) async {
    _retryTimers.remove(item.id)?.cancel();
    item.state = to;
    final transfer = _transfers.remove(item.id);
    transfer?.cancel();
    if (transfer != null) {
      // Let the connections force what they wrote to storage first, so a
      // pause keeps every byte (bounded: a stuck socket can't hold it up).
      await transfer.stopped.timeout(
        const Duration(seconds: 3),
        onTimeout: () {},
      );
      item.downloadedBytes = transfer.downloaded;
      if (to != DownloadState.cancelled) {
        // Only bytes forced to storage: after a reboot the download goes
        // on from data that is really there.
        await repo.saveProgress(item, transfer.durableSegments);
      }
    }
    _live.remove(item.id);
    if (to != DownloadState.cancelled) await repo.update(item);
    _schedule();
    notifyListeners();
  }

  Future<void> _deletePartial(Item item) async {
    if (item.isSite) {
      try {
        final dir = Directory(await _siteDir(item));
        if (await dir.exists()) await dir.delete(recursive: true);
      } catch (_) {}
      return;
    }
    final path = item.partialPath;
    if (path == null) return;
    for (final f in [File(path), File(syncMarkPath(path))]) {
      try {
        if (await f.exists()) await f.delete();
      } catch (_) {}
    }
  }

  // ---- scheduling --------------------------------------------------------

  void _onNetwork(NetworkStatus status) {
    _network = status;
    if (!networkAllowsDownloads) {
      // FR-25: running → waiting, not failed. Doesn't count as a retry.
      for (final item in [..._queue]) {
        if (item.state == DownloadState.running ||
            item.state == DownloadState.queued) {
          _stop(item, DownloadState.waitingForNetwork);
        }
      }
    } else {
      for (final item in _queue) {
        if (item.state == DownloadState.waitingForNetwork) {
          item.state = DownloadState.queued;
          repo.update(item);
        }
      }
    }
    _schedule();
    notifyListeners();
  }

  void _schedule() {
    _applySchedules();
    if (!networkAllowsDownloads) {
      for (final item in _queue) {
        if (item.state == DownloadState.queued) {
          item.state = DownloadState.waitingForNetwork;
          repo.update(item);
        }
      }
      return;
    }
    final running = _queue
        .where((i) => i.state == DownloadState.running)
        .length;
    var slots = settings.maxConcurrent - running;
    if (capReached) return;
    for (final item in _queue) {
      if (slots <= 0) break;
      if (item.state == DownloadState.queued && !isHeld(item)) {
        slots--;
        _start(item);
      }
    }
  }

  int get _connectionsInUse => _transfers.values.fold(0, (s, t) => s + t.parts);

  Future<void> _start(Item item) async {
    item.state = DownloadState.running;
    item.errorCode = null;
    final live = _live[item.id!] = LiveStats()
      ..startedAt = DateTime.now()
      ..startBytes = item.downloadedBytes;
    await repo.update(item);
    notifyListeners();

    // FR-24: three quick retries, counted again from zero whenever the
    // download moved forward since the last failure. A long download over a
    // shaky network (Wi-Fi hand-offs, a train) no longer fails for good
    // after three drops spread over an hour.
    var progressMark = item.downloadedBytes;
    var linkRefreshed = false;

    while (item.state == DownloadState.running) {
      try {
        if (!item.probed) await _lateProbe(item);
        await _checkSpace(item);
        if (item.isSite) {
          await _runSite(item);
          return;
        }
        final segments = await repo.segments(item.id!);
        final parts = effectiveParts(
          requested: item.partsRequested,
          serverLimit: item.partsLimit,
          canSegment:
              item.acceptRanges &&
              item.totalBytes != null &&
              item.totalBytes! >= minSegmentedSize,
          connectionsInUse: _connectionsInUse,
        );
        final transfer = Transfer(
          item: item,
          segments: segments,
          parts: parts,
          clientFactory: clientFactory,
          onSegmentsReplaced: (s) => repo.replaceSegments(item.id!, s),
          onServerLimited: (limit) {
            item.partsLimit = limit;
            live.serverLimitedTo = limit;
            repo.update(item);
          },
        );
        _transfers[item.id!] = transfer;
        await transfer.run();
        _transfers.remove(item.id);
        await _complete(item);
        return;
      } on TransferCancelled {
        return; // state already set by whoever cancelled
      } catch (e) {
        final failed = _transfers.remove(item.id);
        if (failed != null) item.downloadedBytes = failed.downloaded;
        if (item.state != DownloadState.running) return;
        final error = errorForException(e);
        if (item.downloadedBytes > progressMark) {
          progressMark = item.downloadedBytes;
          item.retryCount = 0;
        }
        if (error.code == ErrorCode.linkExpired &&
            !item.isSite &&
            !linkRefreshed) {
          linkRefreshed = true;
          if (await _refreshLink(item)) continue;
        }
        if (error.code == ErrorCode.noNetwork || !networkAllowsDownloads) {
          final now = await bridge.currentNetwork();
          if (!now.online) {
            _network = now;
            await _stop(item, DownloadState.waitingForNetwork);
            return;
          }
        }
        if (error.code.isTransient && item.retryCount < 3) {
          // FR-24: 5 s → 30 s → 2 min, or Retry-After (≤ 10 min).
          const backoff = [
            Duration(seconds: 5),
            Duration(seconds: 30),
            Duration(minutes: 2),
          ];
          final wait = error.retryAfter ?? backoff[item.retryCount];
          item.retryCount++;
          item.errorDetail = error.detail;
          await repo.update(item);
          live.retryAt = DateTime.now().add(wait);
          notifyListeners();
          final completer = Completer<void>();
          _retryTimers[item.id!] = Timer(wait, completer.complete);
          await completer.future;
          _retryTimers.remove(item.id);
          live.retryAt = null;
          continue;
        }
        await _fail(item, error);
        return;
      }
    }
  }

  /// A signed link ran out mid-download (403/410 after data came). The link
  /// the user added often redirects to a fresh one: probe it again. Same
  /// file (size and validators) → keep every byte and continue from the
  /// new address. Different file → start over with the new answer.
  /// Returns false when the original link doesn't answer either.
  Future<bool> _refreshLink(Item item) async {
    final ProbeResult r;
    try {
      r = await probeUrl(item.url, clientFactory: clientFactory);
    } catch (_) {
      return false;
    }
    bool same(String? a, String? b) => a == null || b == null || a == b;
    final unchanged =
        r.totalBytes != null &&
        r.totalBytes == item.totalBytes &&
        same(item.etag, r.etag) &&
        same(item.lastModified, r.lastModified);
    item.finalUrl = r.finalUrl;
    if (unchanged) {
      item
        ..etag = r.etag ?? item.etag
        ..lastModified = r.lastModified ?? item.lastModified;
    } else {
      item
        ..restarted = true
        ..downloadedBytes = 0
        ..totalBytes = r.totalBytes
        ..acceptRanges = r.acceptRanges
        ..etag = r.etag
        ..lastModified = r.lastModified;
      await repo.replaceSegments(item.id!, const []);
      await _deletePartial(item);
    }
    await repo.update(item);
    return true;
  }

  /// Site link: yt-dlp downloads into its own folder, then the file is
  /// published like any other.
  Future<void> _runSite(Item item) async {
    final dir = await _siteDir(item);
    final transfer = SiteTransfer(item: item, bridge: bridge, dir: dir);
    _transfers[item.id!] = transfer;
    await transfer.run();
    _transfers.remove(item.id);
    final path = transfer.resultPath!;
    final file = File(path);
    final ext = p.extension(path).replaceFirst('.', '').toLowerCase();
    item
      ..partialPath = path
      ..extension = ext.isEmpty ? item.extension : ext
      ..mime = mimeForExtension(ext.isEmpty ? item.extension : ext, item.kind)
      ..totalBytes = await file.length()
      ..downloadedBytes = await file.length();
    await repo.update(item);
    await _complete(item);
    try {
      await Directory(dir).delete(recursive: true);
    } catch (_) {}
  }

  Future<String> _siteDir(Item item) async =>
      siteDirFor((await bridge.partialsDir()).path, item.id!);

  Future<void> _lateProbe(Item item) async {
    if (item.groupId != null && item.isSite) return _prepareGroupItem(item);
    // Added offline: a site link gets the best quality, since nobody chose.
    final uri = Uri.parse(item.url);
    if (await bridge.siteEngineAvailable()) {
      DownloadException? probeError;
      if (!SiteExtractor.isKnownSite(uri)) {
        try {
          await _applyProbe(
            item,
            await probeUrl(item.url, clientFactory: clientFactory),
          );
          return;
        } on DownloadException catch (e) {
          if (e.code != ErrorCode.notMedia) rethrow;
          probeError = e;
        }
      }
      try {
        final x = await site.extract(uri);
        final f = x.formats.first;
        item
          ..title = sanitizeBaseName(x.title).isEmpty
              ? item.title
              : sanitizeBaseName(x.title)
          ..extension = f.extension
          ..kind = f.kind
          ..mime = mimeForExtension(f.extension, f.kind)
          ..totalBytes = f.totalBytes
          ..partsRequested = 1
          ..durationMs = x.durationMs
          ..extractor = 'ytdlp'
          ..formatId = f.id
          ..probed = true;
        await repo.update(item);
        return;
      } on DownloadException catch (e) {
        if (probeError != null && e.code == ErrorCode.notMedia) {
          throw probeError;
        }
        rethrow;
      }
    }
    await _applyProbe(
      item,
      await probeUrl(item.url, clientFactory: clientFactory),
    );
  }

  Future<void> _applyProbe(Item item, ProbeResult r) async {
    item
      ..finalUrl = r.finalUrl
      ..title = r.title
      ..extension = r.extension
      ..mime = r.contentType ?? mimeForExtension(r.extension, r.kind)
      ..kind = r.kind
      ..totalBytes = r.totalBytes
      ..acceptRanges = r.acceptRanges
      ..etag = r.etag
      ..lastModified = r.lastModified
      ..partsRequested = r.canSegment ? item.partsRequested : 1
      ..probed = true;
    item.partialPath = await bridge.partialPathFor(
      item.fileName,
      item.kind,
      item.id!,
    );
    await repo.update(item);
  }

  Future<void> _checkSpace(Item item) async {
    if (item.totalBytes == null) return;
    final free = await bridge.freeBytes();
    if (free == null) return;
    final needed = item.totalBytes! - item.downloadedBytes + 50 * 1000 * 1000;
    if (free < needed) {
      throw DownloadException(
        ErrorCode.storageFull,
        'free=$free needed=$needed',
        httpStatus: needed ~/ (1000 * 1000),
      );
    }
  }

  /// The site's thumbnail: saved for the library and written into the file
  /// (MP4/M4A/MP3). Never fails the download.
  Future<void> _addCover(Item item) async {
    final url = item.thumbUrl;
    final partial = item.partialPath;
    if (url == null || partial == null || !item.kind.isMedia) return;
    try {
      final image = await fetchCover(url);
      if (image == null) return;
      await Covers.save(item.id!, image);
      await embedCover(File(partial), item.extension, image);
    } catch (_) {}
  }

  Future<void> _complete(Item item) async {
    await _addCover(item);
    try {
      final ref = await bridge.publish(
        partialPath: item.partialPath!,
        fileName: item.fileName,
        mime: item.mime ?? mimeForExtension(item.extension, item.kind),
        kind: item.kind,
        root: settings.saveRoot,
        platform: _folderFor(item),
      );
      item.mediaRef = ref;
      // The OS may have suffixed the name (" (1)", FR-9).
      // A file path may hold Arabic letters, which Uri.decodeFull rejects.
      final published = ref.startsWith('content://')
          ? ''
          : p.basenameWithoutExtension(ref);
      if (!ref.startsWith('content://') && published.isNotEmpty) {
        item.title = published;
      }
      if (item.kind.isMedia) item.durationMs = await bridge.durationMs(ref);
    } catch (e) {
      await _fail(item, DownloadException(ErrorCode.writeFailed, '$e'));
      return;
    }
    final live = _live.remove(item.id);
    item
      ..state = DownloadState.completed
      ..completedAt = DateTime.now()
      ..downloadedBytes = item.totalBytes ?? item.downloadedBytes
      ..totalBytes = item.totalBytes ?? item.downloadedBytes
      ..partialPath = null;
    await repo.update(item);
    await repo.replaceSegments(item.id!, const []);
    _queue.remove(item);
    final gid = item.groupId;
    if (gid != null) {
      final d = _groupDone[gid] ?? (count: 0, bytes: 0);
      _groupDone[gid] = (
        count: d.count + 1,
        bytes: d.bytes + (item.totalBytes ?? 0),
      );
    }
    _events.add(ItemCompleted(item));
    final avg = live?.startedAt == null
        ? 0.0
        : (item.downloadedBytes - live!.startBytes) /
              (DateTime.now().difference(live.startedAt!).inMilliseconds / 1000)
                  .clamp(0.001, double.infinity);
    _completedAverages[item.id!] = avg;
    final strings = notificationStrings?.call();
    if (strings != null) {
      unawaited(
        bridge.notifyCompleted(
          id: item.id!,
          name: item.fileName,
          detail: completedDetail?.call(item, avg) ?? '',
          ref: item.mediaRef!,
          mime: item.mime ?? '',
          strings: strings,
        ),
      );
    }
    _schedule();
    notifyListeners();
  }

  final Map<int, double> _completedAverages = {};
  String Function(Item item, double averageSpeed)? completedDetail;
  String Function(Item item)? failureMessage;

  Future<void> _fail(Item item, DownloadException error) async {
    final transfer = _transfers.remove(item.id);
    if (transfer != null) item.downloadedBytes = transfer.downloaded;
    item
      ..state = DownloadState.failed
      ..errorCode = error.code
      ..errorDetail = '${error.detail}\n${item.finalUrl ?? item.url}';
    _live.remove(item.id);
    await repo.update(item);
    // Failed items rise to the top of the list (design F7).
    _queue
      ..remove(item)
      ..insert(0, item);
    _events.add(ItemFailed(item));
    final strings = notificationStrings?.call();
    if (strings != null) {
      unawaited(
        bridge.notifyFailed(
          id: item.id!,
          name: item.fileName,
          message: failureMessage?.call(item) ?? error.code.name,
          strings: strings,
        ),
      );
    }
    _schedule();
    notifyListeners();
  }

  // ---- progress ----------------------------------------------------------

  void _onTick() {
    _tick++;
    for (final entry in _transfers.entries) {
      final item = _find(entry.key);
      final live = _live[entry.key];
      if (item == null || live == null) continue;
      final t = entry.value;
      // Daily data use (0.5): what this transfer added since the last tick.
      final before = _lastBytes[entry.key];
      if (before != null && t.downloaded > before) {
        _usageBytes += t.downloaded - before;
      }
      _lastBytes[entry.key] = t.downloaded;
      item.downloadedBytes = t.downloaded;
      live
        ..activeParts = t.activeConnections
        ..parts = t.segments;
      live.sample(item.downloadedBytes, item.totalBytes);
      _dirty = true;
    }
    // FR-15: UI ≤ 4/s; persistence and notifications ≤ 1/s.
    if (_dirty) {
      _dirty = false;
      notifyListeners();
    }
    if (_tick % 4 == 0) {
      for (final entry in _transfers.entries) {
        final item = _find(entry.key);
        final live = _live[entry.key];
        if (item == null) continue;
        repo.saveProgress(item, entry.value.durableSegments);
        if (live != null) {
          live.speedHistory.add(live.speed);
          if (live.speedHistory.length > 60) live.speedHistory.removeAt(0);
        }
      }
      _pushStatus();
      _lastBytes.removeWhere((id, _) => !_transfers.containsKey(id));
      if (_transfers.isNotEmpty) {
        unawaited(settings.saveUsage(_usageDay, _usageBytes));
        if (capReached) _schedule();
      }
    }
  }

  List<int> _lastPushedIds = const [];

  void _pushStatus() {
    final describe = this.describe;
    final strings = notificationStrings?.call();
    if (describe == null || strings == null) return;
    final visible = _queue.where(
      (i) =>
          i.state == DownloadState.running ||
          i.state == DownloadState.paused ||
          i.state == DownloadState.waitingForNetwork ||
          i.state == DownloadState.queued,
    );
    final list = [
      for (final i in visible) describe(i, _live[i.id] ?? LiveStats()),
    ];
    final ids = list.map((a) => a.id).toList();
    if (list.isEmpty && _lastPushedIds.isEmpty) return;
    _lastPushedIds = ids;
    final agg = aggregate;
    var left = 0;
    for (final i in _queue) {
      if (i.state == DownloadState.running && i.totalBytes != null) {
        left += i.totalBytes! - i.downloadedBytes;
      }
    }
    final eta = agg.speed > 0 && left > 0
        ? Duration(seconds: (left / agg.speed).round())
        : null;
    final summary = summarize?.call(agg, eta);
    final totals = summarizeTotals?.call(agg, eta, list.length);
    bridge.updateActiveDownloads(
      list,
      summary == null && totals == null
          ? strings
          : NotificationStrings({
              ...strings.values,
              'summary': ?summary,
              ...?totals,
            }),
    );
  }

  /// Total progress across running items, for the header and taskbar.
  ({int count, double speed, double? fraction}) get aggregate {
    var count = 0;
    var speed = 0.0;
    var done = 0;
    var total = 0;
    var unknown = false;
    for (final i in _queue) {
      if (i.state != DownloadState.running) continue;
      count++;
      speed += _live[i.id]?.speed ?? 0;
      if (i.totalBytes == null) {
        unknown = true;
      } else {
        total += i.totalBytes!;
        done += i.downloadedBytes;
      }
    }
    return (
      count: count,
      speed: speed,
      fraction: unknown || total == 0 ? null : done / total,
    );
  }

  // ---- scheduled downloads, daily cap, playlists (0.5) ---------------------

  bool get charging => _charging;

  ScheduleContext get scheduleContext => ScheduleContext.of(
    settings,
    now: DateTime.now(),
    charging: _charging,
    metered: _network.metered,
  );

  /// A scheduled item that may not run yet (its time, the charger, Wi-Fi).
  bool isHeld(Item item) =>
      item.schedule != null && holdReason(item, scheduleContext) != null;

  HoldReason? holdOf(Item item) => holdReason(item, scheduleContext);

  /// Today's downloaded bytes.
  int get usageToday {
    _rollDay();
    return _usageBytes;
  }

  /// The daily cap is reached and not overridden for today.
  bool get capReached {
    final cap = settings.capBytes;
    if (cap == null) return false;
    _rollDay();
    return _usageBytes >= cap && settings.capOverrideDay != _usageDay;
  }

  /// When downloads go on again after the cap: the next midnight.
  DateTime get capResetAt {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day + 1);
  }

  /// «تجاوز الحد»: no cap for the rest of today.
  void overrideCap() {
    _rollDay();
    settings.capOverrideDay = _usageDay;
    _schedule();
    notifyListeners();
  }

  /// A new day: usage starts again from zero. True when the day changed.
  bool _rollDay() {
    final today = dayKey(DateTime.now());
    if (_usageDay == today) return false;
    // Saved with the next progress write; a stale day on disk rolls over
    // again at the next start.
    _usageDay = today;
    _usageBytes = 0;
    return true;
  }

  /// «ابدأ الآن»: the item becomes an ordinary download.
  Future<void> startNow(int id) async {
    final item = _find(id);
    if (item == null) return;
    item.schedule = null;
    if (item.state == DownloadState.paused) item.state = DownloadState.queued;
    await repo.update(item);
    // Started by hand: it runs even if the cap is reached today.
    if (capReached) settings.capOverrideDay = _usageDay;
    _schedule();
    notifyListeners();
  }

  /// Moves an item to a schedule (or back to "now" with null).
  Future<void> setSchedule(int id, String? schedule) async {
    final item = _find(id);
    if (item == null) return;
    if (item.state == DownloadState.running && schedule != null) {
      await _stop(item, DownloadState.queued);
    }
    item.schedule = schedule;
    await repo.update(item);
    _schedule();
    notifyListeners();
  }

  bool _applying = false;

  /// Fires schedules whose time came, sends running items back to waiting
  /// when a condition or the cap stops them, and tells the OS when to wake
  /// Shelf next.
  void _applySchedules() {
    if (_applying) return;
    _applying = true;
    try {
      final c = scheduleContext;
      final cap = capReached;
      for (final item in [..._queue]) {
        final s = item.schedule;
        if (s != null && !scheduleFired(s) && triggerReached(s, c)) {
          item.schedule = 'go:${scheduleOrigin(s)}';
          unawaited(repo.update(item));
        }
        if (item.state != DownloadState.running) continue;
        final held = item.schedule != null && holdReason(item, c) != null;
        if (held || cap) unawaited(_stop(item, DownloadState.queued));
      }
      _updateWake(c, cap);
    } finally {
      _applying = false;
    }
  }

  ({DateTime? at, bool charging, bool unmetered, bool resume})? _lastWake;

  void _updateWake(ScheduleContext c, bool cap) {
    final waiting = _queue.where((i) => i.state.inQueue).toList();
    final w = nextWake(
      waiting,
      c,
      capResetAt: cap && waiting.isNotEmpty ? capResetAt : null,
    );
    // Downloads that would run now (not paused by the person, not held):
    // after a reboot, Shelf starts again to carry on with them.
    final resume = waiting.any(
      (i) =>
          (i.state == DownloadState.queued ||
              i.state == DownloadState.running ||
              i.state == DownloadState.waitingForNetwork) &&
          (i.schedule == null || holdReason(i, c) == null),
    );
    final next = (
      at: w.at,
      charging: w.charging,
      unmetered: w.unmetered,
      resume: resume,
    );
    if (next == _lastWake) return;
    _lastWake = next;
    unawaited(
      bridge.scheduleWake(
        at: w.at,
        charging: w.charging,
        unmetered: w.unmetered,
        resume: resume,
      ),
    );
  }

  /// The scheduled items still waiting (Home «مجدولة»).
  List<Item> get scheduled => [
    for (final i in _queue)
      if (i.schedule != null &&
          i.state != DownloadState.running &&
          i.state != DownloadState.failed &&
          !scheduleFired(i.schedule))
        i,
  ];

  // Playlists and channels.

  Future<void> _loadGroups() async {
    for (final g in await repo.groups()) {
      _groups[g.id!] = g;
    }
    _groupDone
      ..clear()
      ..addAll(await repo.groupDoneTotals());
  }

  DownloadGroup? group(int id) => _groups[id];

  /// Groups that still have videos in the queue, oldest first.
  List<DownloadGroup> get activeGroups {
    final ids = {
      for (final i in _queue)
        if (i.groupId != null) i.groupId!,
    };
    return [
      for (final g in _groups.values)
        if (ids.contains(g.id)) g,
    ];
  }

  List<Item> groupQueue(int id) => [
    for (final i in _queue)
      if (i.groupId == id) i,
  ];

  /// Overall progress of a group: finished videos count fully.
  ({
    int done,
    int total,
    int bytes,
    int totalBytes,
    double speed,
    Duration? eta,
  })
  groupStats(int id) {
    final g = _groups[id];
    final d = _groupDone[id] ?? (count: 0, bytes: 0);
    final left = groupQueue(id);
    var bytes = d.bytes;
    var totalBytes = d.bytes;
    var speed = 0.0;
    var remaining = 0;
    for (final i in left) {
      final est =
          i.totalBytes ??
          estimateBytes(
            i.durationMs,
            g?.height,
            audioOnly: g?.audioOnly ?? false,
          );
      bytes += i.downloadedBytes;
      totalBytes += est;
      remaining += est - i.downloadedBytes;
      speed += _live[i.id]?.speed ?? 0;
    }
    return (
      done: d.count,
      total: d.count + left.length,
      bytes: bytes,
      totalBytes: totalBytes,
      speed: speed,
      eta: speed > 0 && remaining > 0
          ? Duration(seconds: (remaining / speed).round())
          : null,
    );
  }

  Future<void> pauseGroup(int id) async {
    for (final i in groupQueue(id)) {
      if (i.state.isActive) await _stop(i, DownloadState.paused);
    }
  }

  Future<void> resumeGroup(int id) async {
    for (final i in groupQueue(id)) {
      if (i.state == DownloadState.paused) {
        i.state = DownloadState.queued;
        await repo.update(i);
      }
    }
    _schedule();
    notifyListeners();
  }

  Future<void> cancelGroup(int id) async {
    for (final i in groupQueue(id)) {
      await cancel(i.id!);
    }
  }

  String? _folderFor(Item item) {
    final g = item.groupId == null ? null : _groups[item.groupId!];
    if (g != null) return groupFolder(g, perPlatform: settings.perPlatform);
    return settings.perPlatform ? platformFolder(item.url) : null;
  }

  /// A playlist video is read when its turn comes: its title and sizes, and
  /// the closest quality to the one chosen for the list.
  Future<void> _prepareGroupItem(Item item) async {
    final x = await site.extract(Uri.parse(item.url));
    final g = _groups[item.groupId!];
    final audio = item.kind == MediaKind.audio;
    final videos = [
      for (final f in x.formats)
        if (f.kind == MediaKind.video) f,
    ];
    MediaFormat? pick;
    if (audio) {
      pick = x.formats.where((f) => f.kind == MediaKind.audio).firstOrNull;
    } else {
      final wanted = selectorHeight(item.formatId);
      pick = wanted == null
          ? videos.firstOrNull
          : (videos
                    .where((f) => f.height != null && f.height! <= wanted)
                    .firstOrNull ??
                videos.lastOrNull);
      final got = pick?.height;
      if (wanted != null && got != null && got < wanted) {
        item.note = 'fallback:$wanted:$got';
      }
    }
    if (pick != null) {
      item
        ..formatId = audio ? item.formatId : pick.id
        ..extension = pick.extension
        ..mime = mimeForExtension(pick.extension, pick.kind)
        ..totalBytes = pick.totalBytes;
    }
    item
      ..durationMs = x.durationMs ?? item.durationMs
      ..thumbUrl = item.thumbUrl ?? x.thumbnailUrl
      ..probed = true;
    if (g != null && !g.numbered && item.title.isEmpty) {
      item.title = sanitizeBaseName(x.title);
    }
    item.partialPath = await bridge.partialPathFor(
      item.fileName,
      item.kind,
      item.id!,
    );
    await repo.update(item);
    await saveSiteInfo(bridge, item, x.infoJson);
  }
}
