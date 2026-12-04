import 'package:uuid/uuid.dart';

const _uuid = Uuid();

class BrowserTabModel {
  final String id;
  String url;
  String title;
  final bool isPrivate;
  final DateTime createdAt;
  BrowserTabModel({
    String? id,
    this.url = '',
    this.title = 'Tab Baru',
    this.isPrivate = false,
    DateTime? createdAt,
  })  : id = id ?? _uuid.v4(),
        createdAt = createdAt ?? DateTime.now();

  Map<String, dynamic> toMap() => {
        'id': id, 'url': url, 'title': title,
        'isPrivate': isPrivate, 'createdAt': createdAt.toIso8601String(),
      };
  factory BrowserTabModel.fromMap(Map m) => BrowserTabModel(
        id: m['id'] as String,
        url: (m['url'] ?? '') as String,
        title: (m['title'] ?? 'Tab') as String,
        isPrivate: (m['isPrivate'] ?? false) as bool,
        createdAt: DateTime.tryParse((m['createdAt'] ?? '') as String) ?? DateTime.now(),
      );
}

class Bookmark {
  final String id;
  String title;
  String url;
  String folder;
  final DateTime createdAt;
  Bookmark({String? id, required this.title, required this.url, this.folder = 'Umum', DateTime? createdAt})
      : id = id ?? _uuid.v4(), createdAt = createdAt ?? DateTime.now();
  Map<String, dynamic> toMap() => {'id': id, 'title': title, 'url': url, 'folder': folder, 'createdAt': createdAt.toIso8601String()};
  factory Bookmark.fromMap(Map m) => Bookmark(
      id: m['id'] as String, title: (m['title'] ?? '') as String, url: (m['url'] ?? '') as String,
      folder: (m['folder'] ?? 'Umum') as String,
      createdAt: DateTime.tryParse((m['createdAt'] ?? '') as String) ?? DateTime.now());
}

class HistoryEntry {
  final String id;
  final String title;
  final String url;
  final DateTime visitedAt;
  HistoryEntry({String? id, required this.title, required this.url, DateTime? visitedAt})
      : id = id ?? _uuid.v4(), visitedAt = visitedAt ?? DateTime.now();
  Map<String, dynamic> toMap() => {'id': id, 'title': title, 'url': url, 'visitedAt': visitedAt.toIso8601String()};
  factory HistoryEntry.fromMap(Map m) => HistoryEntry(
      id: m['id'] as String, title: (m['title'] ?? '') as String, url: (m['url'] ?? '') as String,
      visitedAt: DateTime.tryParse((m['visitedAt'] ?? '') as String) ?? DateTime.now());
}

class BrowsingSession {
  final String id;
  String name;
  final List<BrowserTabModel> tabs;
  final String activeTabId;
  final DateTime savedAt;
  BrowsingSession({String? id, required this.name, required this.tabs, required this.activeTabId, DateTime? savedAt})
      : id = id ?? _uuid.v4(), savedAt = savedAt ?? DateTime.now();
  Map<String, dynamic> toMap() => {
        'id': id, 'name': name, 'activeTabId': activeTabId, 'savedAt': savedAt.toIso8601String(),
        'tabs': tabs.map((t) => t.toMap()).toList(),
      };
  factory BrowsingSession.fromMap(Map m) => BrowsingSession(
        id: m['id'] as String,
        name: (m['name'] ?? 'Sesi') as String,
        activeTabId: (m['activeTabId'] ?? '') as String,
        savedAt: DateTime.tryParse((m['savedAt'] ?? '') as String) ?? DateTime.now(),
        tabs: ((m['tabs'] ?? []) as List).map((e) => BrowserTabModel.fromMap(Map<String, dynamic>.from(e as Map))).toList(),
      );
}

enum DownloadStatus { downloading, paused, completed, failed, cancelled }

class DownloadItem {
  final String id;
  final String fileName;
  final String url;
  final String path;
  int received;
  int total;
  DownloadStatus status;
  final DateTime startedAt;
  DownloadItem({
    String? id, required this.fileName, required this.url, required this.path,
    this.received = 0, this.total = -1, this.status = DownloadStatus.downloading, DateTime? startedAt,
  })  : id = id ?? _uuid.v4(), startedAt = startedAt ?? DateTime.now();
  double get progress => total > 0 ? (received / total).clamp(0, 1).toDouble() : 0;
  Map<String, dynamic> toMap() => {
        'id': id, 'fileName': fileName, 'url': url, 'path': path, 'received': received,
        'total': total, 'status': status.name, 'startedAt': startedAt.toIso8601String(),
      };
  factory DownloadItem.fromMap(Map m) => DownloadItem(
        id: m['id'] as String, fileName: (m['fileName'] ?? 'file') as String, url: (m['url'] ?? '') as String,
        path: (m['path'] ?? '') as String, received: (m['received'] ?? 0) as int, total: (m['total'] ?? -1) as int,
        status: DownloadStatus.values.firstWhere((e) => e.name == m['status'], orElse: () => DownloadStatus.failed),
        startedAt: DateTime.tryParse((m['startedAt'] ?? '') as String) ?? DateTime.now(),
      );
  DownloadItem copyWith({int? received, int? total, DownloadStatus? status}) => DownloadItem(
      id: id, fileName: fileName, url: url, path: path,
      received: received ?? this.received, total: total ?? this.total,
      status: status ?? this.status, startedAt: startedAt);
}
