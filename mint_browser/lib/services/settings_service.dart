import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SearchEngine {
  final String name;
  final String template;
  const SearchEngine(this.name, this.template);
}

const searchEngines = [
  SearchEngine('Google', 'https://www.google.com/search?q=%s'),
  SearchEngine('DuckDuckGo', 'https://duckduckgo.com/?q=%s'),
  SearchEngine('Bing', 'https://www.bing.com/search?q=%s'),
  SearchEngine('Brave Search', 'https://search.brave.com/search?q=%s'),
  SearchEngine('Startpage', 'https://www.startpage.com/sp/search?query=%s'),
];

class MintSettings {
  final String homepage;
  final String searchEngineName;
  final String startup; // 'homepage' | 'lastSession' | 'blank'
  final String language;
  final bool adBlockEnabled;
  final bool cookiesEnabled;
  final bool javaScriptEnabled;
  final bool animationsEnabled;
  final bool toolbarAtBottom;
  final Color accent;
  final String downloadDirLabel;
  const MintSettings({
    this.homepage = '',
    this.searchEngineName = 'Google',
    this.startup = 'lastSession',
    this.language = 'id',
    this.adBlockEnabled = true,
    this.cookiesEnabled = true,
    this.javaScriptEnabled = true,
    this.animationsEnabled = true,
    this.toolbarAtBottom = true,
    this.accent = const Color(0xFF55DDC0),
    this.downloadDirLabel = 'Download/MintBrowser',
  });

  SearchEngine get engine =>
      searchEngines.firstWhere((e) => e.name == searchEngineName, orElse: () => searchEngines.first);

  MintSettings copyWith({
    String? homepage, String? searchEngineName, String? startup, String? language,
    bool? adBlockEnabled, bool? cookiesEnabled, bool? javaScriptEnabled,
    bool? animationsEnabled, bool? toolbarAtBottom, Color? accent, String? downloadDirLabel,
  }) => MintSettings(
        homepage: homepage ?? this.homepage,
        searchEngineName: searchEngineName ?? this.searchEngineName,
        startup: startup ?? this.startup,
        language: language ?? this.language,
        adBlockEnabled: adBlockEnabled ?? this.adBlockEnabled,
        cookiesEnabled: cookiesEnabled ?? this.cookiesEnabled,
        javaScriptEnabled: javaScriptEnabled ?? this.javaScriptEnabled,
        animationsEnabled: animationsEnabled ?? this.animationsEnabled,
        toolbarAtBottom: toolbarAtBottom ?? this.toolbarAtBottom,
        accent: accent ?? this.accent,
        downloadDirLabel: downloadDirLabel ?? this.downloadDirLabel,
      );
}

class SettingsNotifier extends StateNotifier<MintSettings> {
  SettingsNotifier() : super(const MintSettings()) { _load(); }
  SharedPreferences? _prefs;

  Future<void> _load() async {
    _prefs = await SharedPreferences.getInstance();
    final p = _prefs!;
    state = MintSettings(
      homepage: p.getString('homepage') ?? '',
      searchEngineName: p.getString('engine') ?? 'Google',
      startup: p.getString('startup') ?? 'lastSession',
      language: p.getString('language') ?? 'id',
      adBlockEnabled: p.getBool('adblock') ?? true,
      cookiesEnabled: p.getBool('cookies') ?? true,
      javaScriptEnabled: p.getBool('js') ?? true,
      animationsEnabled: p.getBool('animations') ?? true,
      toolbarAtBottom: p.getBool('toolbarBottom') ?? true,
      accent: Color(p.getInt('accent') ?? 0xFF55DDC0),
      downloadDirLabel: p.getString('dlDir') ?? 'Download/MintBrowser',
    );
  }

  Future<void> _save() async {
    final p = _prefs ?? await SharedPreferences.getInstance();
    _prefs = p;
    await p.setString('homepage', state.homepage);
    await p.setString('engine', state.searchEngineName);
    await p.setString('startup', state.startup);
    await p.setString('language', state.language);
    await p.setBool('adblock', state.adBlockEnabled);
    await p.setBool('cookies', state.cookiesEnabled);
    await p.setBool('js', state.javaScriptEnabled);
    await p.setBool('animations', state.animationsEnabled);
    await p.setBool('toolbarBottom', state.toolbarAtBottom);
    await p.setInt('accent', state.accent.value);
    await p.setString('dlDir', state.downloadDirLabel);
  }

  void update(MintSettings Function(MintSettings) f) { state = f(state); _save(); }
}

final settingsProvider = StateNotifierProvider<SettingsNotifier, MintSettings>((_) => SettingsNotifier());
