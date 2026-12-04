import '../db/hive_db.dart';
import '../models/models.dart';

class HistoryRepository {
  List<HistoryEntry> all() {
    final list = HiveDb.allMaps(HiveDb.historyBox).map(HistoryEntry.fromMap).toList()
      ..sort((a, b) => b.visitedAt.compareTo(a.visitedAt));
    return list;
  }

  Future<void> add(HistoryEntry e) async {
    // Collapse rapid duplicate visits of the same URL.
    final box = HiveDb.box(HiveDb.historyBox);
    final dup = box.values.whereType<Map>().where((m) => m['url'] == e.url).map((m) => m['id']).toList();
    for (final id in dup) { await box.delete(id); }
    await box.put(e.id, e.toMap());
    // Cap history at 5000 entries to bound storage on entry-level devices.
    if (box.length > 5000) {
      final sorted = all();
      for (final old in sorted.skip(5000)) { await box.delete(old.id); }
    }
  }

  Future<void> delete(String id) => HiveDb.box(HiveDb.historyBox).delete(id);
  Future<void> clearAll() => HiveDb.box(HiveDb.historyBox).clear();
  Future<void> clearRange(DateTime from, DateTime to) async {
    final box = HiveDb.box(HiveDb.historyBox);
    for (final e in all().where((e) => e.visitedAt.isAfter(from) && e.visitedAt.isBefore(to))) {
      await box.delete(e.id);
    }
  }
}

class BookmarkRepository {
  List<Bookmark> all() {
    final list = HiveDb.allMaps(HiveDb.bookmarksBox).map(Bookmark.fromMap).toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return list;
  }
  bool isBookmarked(String url) => all().any((b) => b.url == url);
  Future<void> save(Bookmark b) => HiveDb.box(HiveDb.bookmarksBox).put(b.id, b.toMap());
  Future<void> delete(String id) => HiveDb.box(HiveDb.bookmarksBox).delete(id);
  Future<void> removeByUrl(String url) async {
    for (final b in all().where((b) => b.url == url)) { await delete(b.id); }
  }
}

class SessionRepository {
  List<BrowsingSession> all() {
    final list = HiveDb.allMaps(HiveDb.sessionsBox).map(BrowsingSession.fromMap).toList()
      ..sort((a, b) => b.savedAt.compareTo(a.savedAt));
    return list;
  }
  Future<void> save(BrowsingSession s) => HiveDb.box(HiveDb.sessionsBox).put(s.id, s.toMap());
  Future<void> delete(String id) => HiveDb.box(HiveDb.sessionsBox).delete(id);
}

class DownloadRepository {
  List<DownloadItem> all() {
    final list = HiveDb.allMaps(HiveDb.downloadsBox).map(DownloadItem.fromMap).toList()
      ..sort((a, b) => b.startedAt.compareTo(a.startedAt));
    return list;
  }
  Future<void> save(DownloadItem d) => HiveDb.box(HiveDb.downloadsBox).put(d.id, d.toMap());
  Future<void> delete(String id) => HiveDb.box(HiveDb.downloadsBox).delete(id);
}
