import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';

import '../engine/cover_art.dart';
import '../data/item_repository.dart';
import '../data/models.dart';
import '../data/settings.dart';
import '../engine/download_engine.dart';
import '../platform/platform_bridge.dart';

/// Library state: search, filter, sort, missing files (FR-32…FR-39).
class LibraryController extends ChangeNotifier {
  LibraryController({
    required this.repo,
    required this.settings,
    required this.bridge,
    required this.engine,
  }) {
    _sub = engine.events.listen((e) {
      if (e is ItemCompleted) refresh();
    });
  }

  final ItemRepository repo;
  final Settings settings;
  final PlatformBridge bridge;
  final DownloadEngine engine;
  late final StreamSubscription<EngineEvent> _sub;

  List<Item> items = [];

  /// Every finished item in the chosen order, whatever the filter and
  /// search: the Library home and its section pages (0.5.8) cut it up.
  List<Item> all = [];
  List<Item> recent = [];
  ({int count, int bytes}) totals = (count: 0, bytes: 0);
  String query = '';
  LibraryFilter filter = LibraryFilter.all;
  final Set<int> missing = {};
  bool loaded = false;
  Object? loadError;
  Timer? _debounce;
  String _locale = 'ar';

  LibrarySort get sort => settings.librarySort;

  set locale(String value) {
    if (_locale == value) return;
    _locale = value;
    if (sort == LibrarySort.name) refresh();
  }

  Future<void> refresh() async {
    try {
      final list = await repo.library(query: query, sort: sort, filter: filter);
      if (sort == LibrarySort.name) {
        // Locale-aware order (FR-34). intl has no collator, so compare the
        // normalised titles, which already folds Arabic letter variants.
        list.sort(
          (a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()),
        );
      }
      items = list;
      all = query.isEmpty && filter == LibraryFilter.all
          ? list
          : await repo.library(sort: sort);
      if (sort == LibrarySort.name && !identical(all, list)) {
        all.sort(
          (a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()),
        );
      }
      recent = await repo.library(limit: 3);
      totals = await repo.libraryTotals();
      loaded = true;
      loadError = null;
    } catch (e) {
      loadError = e;
    }
    notifyListeners();
  }

  /// FR-33: debounced 150 ms.
  void search(String value) {
    query = value;
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 150), refresh);
  }

  void setFilter(LibraryFilter f) {
    filter = f;
    refresh();
  }

  void setSort(LibrarySort s) {
    settings.librarySort = s;
    refresh();
  }

  /// FR-38: check visible files when the library opens.
  Future<void> checkMissing() async {
    var changed = false;
    for (final item in items) {
      final exists = await bridge.exists(item.mediaRef!);
      if (!exists && missing.add(item.id!)) changed = true;
      if (exists && missing.remove(item.id!)) changed = true;
    }
    if (changed) notifyListeners();
  }

  Future<void> rename(Item item, String newTitle) async {
    final ref = await bridge.rename(
      item.mediaRef!,
      '$newTitle.${item.extension}',
    );
    item
      ..title = newTitle
      ..mediaRef = ref;
    await repo.update(item);
    await refresh();
  }

  /// FR-37. [alsoFile] deletes the file from the device too.
  Future<void> delete(List<Item> list, {required bool alsoFile}) async {
    for (final item in list) {
      if (alsoFile && !missing.contains(item.id)) {
        await bridge.deleteMedia(item.mediaRef!);
      }
      await repo.delete(item.id!);
      await Covers.delete(item.id!);
      missing.remove(item.id);
    }
    await refresh();
  }

  String relativeDate(
    DateTime d, {
    required String today,
    required String yesterday,
    required String Function(int) daysAgo,
  }) {
    final now = DateTime.now();
    final days = DateTime(
      now.year,
      now.month,
      now.day,
    ).difference(DateTime(d.year, d.month, d.day)).inDays;
    if (days <= 0) return today;
    if (days == 1) return yesterday;
    if (days < 7) return daysAgo(days);
    return DateFormat.yMMMd(_locale).format(d);
  }

  @override
  void dispose() {
    _sub.cancel();
    _debounce?.cancel();
    super.dispose();
  }
}
