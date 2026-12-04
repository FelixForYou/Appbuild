import 'package:hive_flutter/hive_flutter.dart';

/// Local database (Hive) for complex data: history, bookmarks, sessions,
/// downloads, ad-block allowlist and saved tab state.
/// Simple preferences live in SharedPreferences; secrets in secure storage.
class HiveDb {
  static const historyBox = 'history';
  static const bookmarksBox = 'bookmarks';
  static const sessionsBox = 'sessions';
  static const downloadsBox = 'downloads';
  static const allowlistBox = 'adblock_allowlist';
  static const tabsBox = 'tab_state';

  static Future<void> init() async {
    await Hive.initFlutter();
    await Future.wait([
      Hive.openBox(historyBox),
      Hive.openBox(bookmarksBox),
      Hive.openBox(sessionsBox),
      Hive.openBox(downloadsBox),
      Hive.openBox(allowlistBox),
      Hive.openBox(tabsBox),
    ]);
  }

  static Box box(String name) => Hive.box(name);

  static List<Map<String, dynamic>> allMaps(String name) => Hive.box(name)
      .values
      .whereType<Map>()
      .map((e) => Map<String, dynamic>.from(e))
      .toList();
}
