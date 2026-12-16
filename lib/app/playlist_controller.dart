import 'package:flutter/foundation.dart';

import '../data/models.dart';
import '../data/playlists.dart';

/// «قوائمي» (0.5.8): the user's own playlists of library and device songs.
class PlaylistController extends ChangeNotifier {
  PlaylistController(this.repo);

  final PlaylistRepository repo;

  List<Playlist> lists = [];
  bool loaded = false;

  Future<void> refresh() async {
    try {
      lists = await repo.all();
    } catch (_) {
      // The Library still works without its playlists.
    }
    loaded = true;
    notifyListeners();
  }

  Playlist? byId(int id) => lists.where((p) => p.id == id).firstOrNull;

  Future<int> create(String name) async {
    final id = await repo.create(name);
    await refresh();
    return id;
  }

  Future<void> rename(int id, String name) async {
    await repo.rename(id, name);
    await refresh();
  }

  Future<void> delete(int id) async {
    await repo.delete(id);
    await refresh();
  }

  Future<List<PlaylistEntry>> entries(int id) => repo.entries(id);

  Future<Set<int>> listsWith(Item item) => item.id != null
      ? repo.listsWith(itemId: item.id)
      : repo.listsWith(uri: item.mediaRef);

  /// Puts [items] in or out of each list as [want] says.
  Future<void> setMembership(List<Item> items, Map<int, bool> want) async {
    for (final e in want.entries) {
      for (final item in items) {
        if (e.value) {
          await repo.add(e.key, item);
        } else {
          await repo.remove(e.key, item);
        }
      }
    }
    await refresh();
  }

  Future<void> remove(int id, Item item) async {
    await repo.remove(id, item);
    await refresh();
  }

  Future<void> reorder(int id, List<int> entryIds) async {
    await repo.reorder(id, entryIds);
    await refresh();
  }
}
