import 'dart:async';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../data/db/hive_db.dart';
import '../../data/models/models.dart';
import '../../data/repositories/repositories.dart';

class BrowserState {
  final List<BrowserTabModel> tabs;
  final String activeId;
  final bool privateMode;
  const BrowserState({required this.tabs, required this.activeId, this.privateMode = false});
  BrowserTabModel get active => tabs.firstWhere((t) => t.id == activeId, orElse: () => tabs.first);
  BrowserState copyWith({List<BrowserTabModel>? tabs, String? activeId, bool? privateMode}) =>
      BrowserState(tabs: tabs ?? this.tabs, activeId: activeId ?? this.activeId, privateMode: privateMode ?? this.privateMode);
}

/// Multi-tab controller.
/// - Normal tabs are persisted (Hive) and restored on launch (auto-save session).
/// - Private tabs live only in memory; nothing about them is written to disk.
/// - WebView controllers are registered per tab; inactive WebViews are kept
///   in an IndexedStack so switching does not lose page state, and closed
///   tabs dispose their controller immediately.
class BrowserController extends StateNotifier<BrowserState> {
  BrowserController(this._history) : super(BrowserState(tabs: [BrowserTabModel()], activeId: '')) {
    restored = _restore();
  }
  /// Completes once the saved session has been loaded (or a fresh tab made).
  late final Future<void> restored;
  final HistoryRepository _history;
  final controllers = <String, InAppWebViewController>{};
  Timer? _saveDebounce;

  Future<void> _restore() async {
    final prefs = await SharedPreferences.getInstance();
    final startup = prefs.getString('startup') ?? 'lastSession';
    if (startup == 'blank') {
      final t = BrowserTabModel();
      state = BrowserState(tabs: [t], activeId: t.id);
      return;
    }
    if (startup == 'homepage') {
      final home = prefs.getString('homepage') ?? '';
      final t = BrowserTabModel(url: home);
      state = BrowserState(tabs: [t], activeId: t.id);
      return;
    }
    final saved = HiveDb.allMaps(HiveDb.tabsBox);
    if (saved.isNotEmpty) {
      try {
        final meta = saved.firstWhere((m) => m['_meta'] == true, orElse: () => {});
        final tabs = saved.where((m) => m['_meta'] != true).map(BrowserTabModel.fromMap).toList();
        if (tabs.isNotEmpty) {
          state = BrowserState(tabs: tabs, activeId: (meta['activeId'] as String?) ?? tabs.first.id);
          return;
        }
      } catch (_) {/* fall through to fresh tab */}
    }
    final t = BrowserTabModel();
    state = BrowserState(tabs: [t], activeId: t.id);
  }

  void _persist() {
    if (state.privateMode) return; // never persist private session
    _saveDebounce?.cancel();
    _saveDebounce = Timer(const Duration(milliseconds: 400), () async {
      final box = HiveDb.box(HiveDb.tabsBox);
      await box.clear();
      for (final t in state.tabs.where((t) => !t.isPrivate)) { await box.put(t.id, t.toMap()); }
      await box.put('_meta', {'_meta': true, 'activeId': state.activeId});
    });
  }

  BrowserTabModel newTab({String url = '', bool private = false, bool activate = true}) {
    final t = BrowserTabModel(url: url, isPrivate: private || state.privateMode);
    state = state.copyWith(tabs: [...state.tabs, t], activeId: activate ? t.id : state.activeId);
    _persist();
    return t;
  }

  void closeTab(String id) {
    controllers.remove(id)?.dispose();
    var tabs = state.tabs.where((t) => t.id != id).toList();
    if (tabs.isEmpty) {
      final t = BrowserTabModel(isPrivate: state.privateMode);
      tabs = [t];
      state = BrowserState(tabs: tabs, activeId: t.id, privateMode: state.privateMode);
    } else {
      final newActive = state.activeId == id ? tabs.last.id : state.activeId;
      state = state.copyWith(tabs: tabs, activeId: newActive);
    }
    _persist();
  }

  void closeAllPrivate() {
    for (final t in state.tabs.where((t) => t.isPrivate)) { controllers.remove(t.id)?.dispose(); }
    var tabs = state.tabs.where((t) => !t.isPrivate).toList();
    if (tabs.isEmpty) { final t = BrowserTabModel(); tabs = [t]; }
    state = BrowserState(tabs: tabs, activeId: tabs.first.id, privateMode: false);
    _persist();
  }

  void activate(String id) { state = state.copyWith(activeId: id); _persist(); }

  BrowserTabModel tabById(String id) =>
      state.tabs.firstWhere((t) => t.id == id, orElse: () => state.active);

  void setPrivateMode(bool on) {
    if (on) {
      final t = BrowserTabModel(isPrivate: true);
      state = BrowserState(tabs: [...state.tabs, t], activeId: t.id, privateMode: true);
    } else {
      closeAllPrivate();
    }
  }

  void updateTab(String id, {String? url, String? title}) {
    for (final t in state.tabs) {
      if (t.id == id) {
        if (url != null) t.url = url;
        if (title != null && title.isNotEmpty) t.title = title;
      }
    }
    state = state.copyWith(tabs: [...state.tabs]);
    _persist();
  }

  void recordHistory(BrowserTabModel tab) {
    if (tab.isPrivate || tab.url.isEmpty || tab.url == 'about:blank') return;
    _history.add(HistoryEntry(title: tab.title, url: tab.url));
  }

  /// Session manager support.
  BrowsingSession snapshot(String name) => BrowsingSession(
      name: name, tabs: state.tabs.where((t) => !t.isPrivate).toList(), activeTabId: state.activeId);

  void restoreSession(BrowsingSession s) {
    for (final c in controllers.values) { c.dispose(); }
    controllers.clear();
    final tabs = s.tabs.isEmpty ? [BrowserTabModel()] : s.tabs;
    state = BrowserState(
        tabs: tabs,
        activeId: tabs.any((t) => t.id == s.activeTabId) ? s.activeTabId : tabs.first.id);
    _persist();
  }
}

final browserControllerProvider =
    StateNotifierProvider<BrowserController, BrowserState>((_) => BrowserController(HistoryRepository()));

final loadingProgressProvider = StateProvider<int>((_) => 0);
final canGoBackProvider = StateProvider<bool>((_) => false);
final canGoForwardProvider = StateProvider<bool>((_) => false);

class WebErrorInfo {
  final String title;
  final String message;
  final int? code;
  const WebErrorInfo(this.title, this.message, [this.code]);
}
final webErrorProvider = StateProvider<WebErrorInfo?>((_) => null);
