import 'package:flutter/foundation.dart';

import '../core/text.dart';
import '../data/playlists.dart';
import '../platform/platform_bridge.dart';

/// «أغاني على جهازك» (0.5.8): songs that were on the phone or PC before
/// رف. Read once when asked and kept in memory; nothing is copied.
class DeviceMusic extends ChangeNotifier {
  DeviceMusic(this.bridge);

  final PlatformBridge bridge;

  List<DeviceSong> songs = [];

  /// null until the first look; false when the OS said no.
  bool? allowed;
  bool loading = false;
  Object? error;
  DateTime? _at;

  /// Reads the songs, asking for the permission first when [ask].
  Future<void> load({bool ask = false, bool force = false}) async {
    if (loading) return;
    if (!force &&
        _at != null &&
        DateTime.now().difference(_at!).inMinutes < 2) {
      return;
    }
    loading = true;
    error = null;
    notifyListeners();
    try {
      var ok = await bridge.deviceAudioAllowed();
      if (!ok && ask) ok = await bridge.requestDeviceAudio();
      allowed = ok;
      if (ok) {
        songs = await bridge.deviceSongs();
        songs.sort(
          (a, b) =>
              normalizeForSearch(a.title)
                  .compareTo(normalizeForSearch(b.title)),
        );
        _at = DateTime.now();
      }
    } catch (e) {
      error = e;
    }
    loading = false;
    notifyListeners();
  }

  int get totalMs => songs.fold(0, (a, s) => a + (s.durationMs ?? 0));

  /// Folders with their song counts, biggest first.
  List<({String name, int count})> get folders {
    final m = <String, int>{};
    for (final s in songs) {
      final f = s.folder;
      if (f == null) continue;
      m[f] = (m[f] ?? 0) + 1;
    }
    final l = [for (final e in m.entries) (name: e.key, count: e.value)];
    l.sort((a, b) => b.count.compareTo(a.count));
    return l;
  }

  /// Artists with their song counts, biggest first.
  List<({String name, int count})> get artists {
    final m = <String, int>{};
    for (final s in songs) {
      final a = s.artist;
      if (a == null) continue;
      m[a] = (m[a] ?? 0) + 1;
    }
    final l = [for (final e in m.entries) (name: e.key, count: e.value)];
    l.sort((a, b) => b.count.compareTo(a.count));
    return l;
  }

  List<({String name, int count})> get albums {
    final m = <String, int>{};
    for (final s in songs) {
      final a = s.album;
      if (a == null) continue;
      m[a] = (m[a] ?? 0) + 1;
    }
    final l = [for (final e in m.entries) (name: e.key, count: e.value)];
    l.sort((a, b) => b.count.compareTo(a.count));
    return l;
  }
}
