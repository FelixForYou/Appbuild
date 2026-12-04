import 'dart:async';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';
import '../../core/theme/mint_theme.dart';
import '../../core/utils/url_utils.dart';
import '../../core/widgets/glass.dart';
import '../../data/models/models.dart';
import '../../data/repositories/repositories.dart';
import '../../services/native_bridge.dart';
import '../../services/settings_service.dart';
import '../home/home_page.dart';
import 'browser_controller.dart';
import 'widgets/error_page.dart';
import 'widgets/mint_webview.dart';

/// At most this many tab WebViews stay alive; older ones are released and
/// reloaded from their URL when opened again. Keeps memory and CPU low.
const _maxLiveWebViews = 4;

class BrowserScreen extends ConsumerStatefulWidget {
  const BrowserScreen({super.key});
  @override
  ConsumerState<BrowserScreen> createState() => _BrowserScreenState();
}

class _BrowserScreenState extends ConsumerState<BrowserScreen> {
  static final _dio = Dio();
  final _addrCtrl = TextEditingController();
  final _addrFocus = FocusNode();
  bool _editing = false;
  List<String> _suggestions = [];
  Timer? _debounce;
  final _lru = <String>[]; // most recently used tab ids first

  BrowserController get _ctrl => ref.read(browserControllerProvider.notifier);

  @override
  void initState() {
    super.initState();
    _addrFocus.addListener(_onFocus);
    NativeBridge.listen(_openExternal);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      _syncAddr(ref.read(browserControllerProvider).active.url);
      await _ctrl.restored;
      final pending = await NativeBridge.takePendingUrl();
      if (pending != null && mounted) _openExternal(pending);
    });
  }

  @override
  void dispose() {
    _addrFocus.removeListener(_onFocus);
    _addrCtrl.dispose();
    _addrFocus.dispose();
    _debounce?.cancel();
    super.dispose();
  }

  void _onFocus() {
    final f = _addrFocus.hasFocus;
    if (f) {
      _addrCtrl.selection = TextSelection(baseOffset: 0, extentOffset: _addrCtrl.text.length);
    } else {
      _syncAddr(ref.read(browserControllerProvider).active.url);
    }
    if (f != _editing) setState(() { _editing = f; if (!f) _suggestions = []; });
  }

  void _syncAddr(String url) {
    final text = url.isEmpty ? '' : UrlUtils.prettyUrl(url);
    if (_addrCtrl.text != text) _addrCtrl.text = text;
  }

  void _openExternal(String url) {
    final safe = UrlUtils.normalize(url);
    if (safe == null || !mounted) return;
    _ctrl.newTab(url: safe);
  }

  void _load(String raw) {
    final settings = ref.read(settingsProvider);
    final input = raw.trim();
    if (input.isEmpty) return;
    String? target;
    if (UrlUtils.looksLikeUrl(input)) {
      target = UrlUtils.normalize(input);
      if (target == null) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Skema URL ini diblokir demi keamanan.')));
        return;
      }
    } else {
      target = UrlUtils.searchUrl(settings.engine.template, input);
    }
    final tab = ref.read(browserControllerProvider).active;
    _ctrl.updateTab(tab.id, url: target);
    final web = _ctrl.controllers[tab.id];
    if (web != null) {
      web.loadUrl(urlRequest: URLRequest(url: WebUri(target)));
    }
    // else: the tab was on the homepage; its URL just became non-empty, which
    // mounts a MintWebView that loads it through initialUrlRequest.
    _addrFocus.unfocus();
  }

  void _fetchSuggestions(String q) {
    _debounce?.cancel();
    if (q.trim().isEmpty) { setState(() => _suggestions = []); return; }
    _debounce = Timer(const Duration(milliseconds: 220), () async {
      final ql = q.toLowerCase();
      final history = HistoryRepository().all()
          .where((h) => h.url.toLowerCase().contains(ql) || h.title.toLowerCase().contains(ql))
          .map((h) => h.url).take(3).toList();
      try {
        final res = await _dio.get('https://ac.duckduckgo.com/ac/',
            queryParameters: {'q': q, 'type': 'list'});
        final list = (res.data is List && (res.data as List).length > 1)
            ? ((res.data as List)[1] as List).map((e) => e.toString()).take(5).toList()
            : <String>[];
        if (mounted) setState(() => _suggestions = [...history, ...list]);
      } catch (_) {
        if (mounted) setState(() => _suggestions = history);
      }
    });
  }

  Future<void> _openFloating(String url) async {
    final res = await NativeBridge.startFloating(url.isEmpty ? 'https://www.google.com' : url);
    if (!mounted) return;
    if (res == 'needs_permission') {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Aktifkan "Tampil di atas aplikasi lain" untuk MINT, lalu pilih Floating Browser lagi.'),
        duration: Duration(seconds: 5),
      ));
    } else if (res != 'ok') {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Floating Browser gagal dibuka.')));
    }
  }

  void _touchLru(String activeId, Set<String> existing) {
    _lru.removeWhere((id) => !existing.contains(id) || id == activeId);
    _lru.insert(0, activeId);
  }

  bool _isLive(String id) {
    final i = _lru.indexOf(id);
    return i >= 0 && i < _maxLiveWebViews;
  }

  Future<void> _onBack() async {
    if (_editing) { _addrFocus.unfocus(); return; }
    final active = ref.read(browserControllerProvider).active;
    final c = _ctrl.controllers[active.id];
    if (c != null && await c.canGoBack()) { await c.goBack(); return; }
    final tabs = ref.read(browserControllerProvider).tabs;
    if (active.url.isNotEmpty && tabs.length > 1) { _ctrl.closeTab(active.id); return; }
    SystemNavigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    // Narrow subscriptions: the screen only rebuilds when the *set* of tabs,
    // the active tab, private mode, or toolbar position changes — not on every
    // progress tick or title update.
    final sig = ref.watch(browserControllerProvider.select(
        (s) => '${s.active.id}|${s.tabs.map((t) => '${t.id}:${t.url.isEmpty ? 0 : 1}').join(',')}'));
    final privateMode = ref.watch(browserControllerProvider.select((s) => s.privateMode));
    final toolbarAtBottom = ref.watch(settingsProvider.select((s) => s.toolbarAtBottom));
    final accentSetting = ref.watch(settingsProvider.select((s) => s.accent));
    final accent = privateMode ? MintColors.privateAccent : accentSetting;
    ref.listen<(String, String)>(
      browserControllerProvider.select((s) => (s.active.id, s.active.url)),
      (_, n) { if (!_editing) _syncAddr(n.$2); },
    );
    assert(sig.isNotEmpty);

    final st = ref.read(browserControllerProvider);
    final active = st.active;
    _touchLru(active.id, st.tabs.map((t) => t.id).toSet());
    final index = st.tabs.indexWhere((t) => t.id == active.id).clamp(0, st.tabs.length - 1);

    final toolbar = _Toolbar(
      accent: accent,
      addrCtrl: _addrCtrl,
      addrFocus: _addrFocus,
      editing: _editing,
      onChanged: _fetchSuggestions,
      onSubmit: _load,
      onCancel: () => _addrFocus.unfocus(),
      onMenu: () => _showMenu(context, accent),
    );

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) { if (!didPop) _onBack(); },
      child: Scaffold(
        backgroundColor: privateMode ? MintColors.privateBg : MintColors.background,
        resizeToAvoidBottomInset: true,
        body: SafeArea(
          child: Column(children: [
            if (!toolbarAtBottom) toolbar,
            Expanded(
              child: Stack(children: [
                RepaintBoundary(
                  child: IndexedStack(
                    index: index,
                    children: st.tabs.map<Widget>((t) {
                      final isAct = t.id == active.id;
                      if (t.url.isEmpty) {
                        if (!isAct) return SizedBox.shrink(key: ValueKey('e-${t.id}'));
                        return HomePage(
                          key: ValueKey('home-${t.id}'),
                          isPrivate: t.isPrivate,
                          onSearchTap: () => _addrFocus.requestFocus(),
                          onOpen: (url) => _ctrl.updateTab(t.id, url: url),
                        );
                      }
                      if (!isAct && !_isLive(t.id)) return SizedBox.shrink(key: ValueKey('e-${t.id}'));
                      return MintWebView(key: ValueKey(t.id), tab: t);
                    }).toList(),
                  ),
                ),
                Positioned(top: 0, left: 0, right: 0, child: _ProgressLine(accent: accent)),
                Consumer(builder: (ctx, ref, _) {
                  final error = ref.watch(webErrorProvider);
                  final a = ref.read(browserControllerProvider).active;
                  if (error == null || a.url.isEmpty) return const SizedBox.shrink();
                  return MintErrorPage(
                    error: error,
                    onRetry: () { ref.read(webErrorProvider.notifier).state = null; _ctrl.controllers[a.id]?.reload(); },
                    onBack: () async {
                      ref.read(webErrorProvider.notifier).state = null;
                      final c = _ctrl.controllers[a.id];
                      if (c != null && await c.canGoBack()) { await c.goBack(); } else { _ctrl.updateTab(a.id, url: ''); }
                    },
                  );
                }),
                if (_editing) _buildSuggestions(accent),
              ]),
            ),
            if (toolbarAtBottom) toolbar,
          ]),
        ),
      ),
    );
  }

  Widget _buildSuggestions(Color accent) {
    return Positioned.fill(
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: MintMotion.fast,
        curve: Curves.easeOut,
        builder: (_, v, child) => Opacity(
          opacity: v,
          child: Transform.translate(offset: Offset(0, (1 - v) * 10), child: child),
        ),
        child: Container(
          color: MintColors.background,
          child: ListView(padding: const EdgeInsets.only(top: 6), children: [
            if (_addrCtrl.text.isNotEmpty)
              ListTile(
                leading: Icon(Icons.search_rounded, color: accent),
                title: Text('Cari "${_addrCtrl.text}"'),
                onTap: () => _load(_addrCtrl.text),
              ),
            ..._suggestions.map((s) => ListTile(
                  leading: Icon(UrlUtils.looksLikeUrl(s) ? Icons.language_rounded : Icons.north_west_rounded,
                      color: MintColors.textSecondary, size: 19),
                  title: Text(s, maxLines: 1, overflow: TextOverflow.ellipsis),
                  onTap: () => _load(s),
                )),
            ListTile(
              leading: const Icon(Icons.content_paste_rounded, color: MintColors.textSecondary, size: 19),
              title: const Text('Tempel dari clipboard'),
              onTap: () async {
                final data = await Clipboard.getData('text/plain');
                if (data?.text != null) _load(data!.text!);
              },
            ),
          ]),
        ),
      ),
    );
  }

  void _showMenu(BuildContext context, Color accent) {
    final active = ref.read(browserControllerProvider).active;
    final privateMode = ref.read(browserControllerProvider).privateMode;
    final adBlock = ref.read(settingsProvider).adBlockEnabled;
    final hasPage = active.url.isNotEmpty;
    final bookmarked = hasPage && BookmarkRepository().isBookmarked(active.url);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      sheetAnimationStyle: AnimationStyle(
        duration: const Duration(milliseconds: 300),
        reverseDuration: const Duration(milliseconds: 200),
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeIn,
      ),
      builder: (ctx) {
        void close() => Navigator.pop(ctx);
        final tiles = <_MenuTile>[
          _MenuTile(Icons.add_rounded, 'Tab baru', () { close(); _ctrl.newTab(); }),
          _MenuTile(Icons.lock_rounded, privateMode ? 'Keluar private' : 'Tab private', () {
            close(); _ctrl.setPrivateMode(!privateMode);
          }),
          _MenuTile(Icons.picture_in_picture_alt_rounded, 'Floating', () { close(); _openFloating(active.url); }),
          if (hasPage)
            _MenuTile(bookmarked ? Icons.bookmark_rounded : Icons.bookmark_add_outlined,
                bookmarked ? 'Hapus bookmark' : 'Bookmark', () async {
              close();
              final repo = BookmarkRepository();
              if (bookmarked) { await repo.removeByUrl(active.url); } else {
                await repo.save(Bookmark(title: active.title, url: active.url));
              }
            }, highlight: bookmarked),
          _MenuTile(Icons.bookmarks_rounded, 'Bookmark', () { close(); context.push('/bookmarks'); }),
          _MenuTile(Icons.history_rounded, 'Riwayat', () { close(); context.push('/history'); }),
          _MenuTile(Icons.download_rounded, 'Unduhan', () { close(); context.push('/downloads'); }),
          _MenuTile(Icons.layers_rounded, 'Sesi', () { close(); context.push('/sessions'); }),
          if (hasPage)
            _MenuTile(Icons.copy_rounded, 'Salin URL', () {
              close();
              Clipboard.setData(ClipboardData(text: active.url));
              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('URL disalin')));
            }),
          if (hasPage) _MenuTile(Icons.share_rounded, 'Bagikan', () { close(); Share.share(active.url); }),
          _MenuTile(Icons.shield_rounded, adBlock ? 'Ad Block aktif' : 'Ad Block mati',
              () { close(); context.push('/settings'); }, highlight: adBlock),
          _MenuTile(Icons.settings_rounded, 'Pengaturan', () { close(); context.push('/settings'); }),
        ];
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
            child: GlassPanel(
              radius: 30,
              strength: 1.2,
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Container(
                  width: 36, height: 4,
                  decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(2)),
                ),
                const SizedBox(height: 14),
                GridView.count(
                  crossAxisCount: 4,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 4,
                  childAspectRatio: 0.92,
                  children: [
                    for (var i = 0; i < tiles.length; i++)
                      Reveal(index: i ~/ 2, dy: 12, child: _MenuTileView(tile: tiles[i], accent: accent)),
                  ],
                ),
              ]),
            ),
          ),
        );
      },
    );
  }
}

// ───────────────────────── Toolbar ─────────────────────────

class _Toolbar extends ConsumerWidget {
  final Color accent;
  final TextEditingController addrCtrl;
  final FocusNode addrFocus;
  final bool editing;
  final ValueChanged<String> onChanged;
  final ValueChanged<String> onSubmit;
  final VoidCallback onCancel;
  final VoidCallback onMenu;
  const _Toolbar({
    required this.accent, required this.addrCtrl, required this.addrFocus, required this.editing,
    required this.onChanged, required this.onSubmit, required this.onCancel, required this.onMenu,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final info = ref.watch(browserControllerProvider.select(
        (s) => (s.active.url, s.tabs.length, s.privateMode)));
    final url = info.$1;
    final count = info.$2;
    final privateMode = info.$3;
    final ctrl = ref.read(browserControllerProvider.notifier);
    String? activeId() => ref.read(browserControllerProvider).active.id;

    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 6, 10, 8),
      child: GlassPanel(
        radius: 28,
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 5),
        child: Row(children: [
          AnimatedSize(
            duration: MintMotion.fast, curve: Curves.easeOutCubic,
            child: editing
                ? const SizedBox(width: 6)
                : Row(mainAxisSize: MainAxisSize.min, children: [
                    Consumer(builder: (_, ref, __) => _IconBtn(
                          icon: Icons.arrow_back_rounded,
                          enabled: ref.watch(canGoBackProvider),
                          onTap: () => ctrl.controllers[activeId()]?.goBack(),
                        )),
                    Consumer(builder: (_, ref, __) => _IconBtn(
                          icon: Icons.arrow_forward_rounded,
                          enabled: ref.watch(canGoForwardProvider),
                          onTap: () => ctrl.controllers[activeId()]?.goForward(),
                        )),
                  ]),
          ),
          Expanded(
            child: AnimatedContainer(
              duration: MintMotion.fast, curve: MintMotion.standard,
              height: 42,
              decoration: BoxDecoration(
                color: Colors.black.withOpacity(0.30),
                borderRadius: BorderRadius.circular(21),
                border: Border.all(
                  color: editing ? accent : Colors.white.withOpacity(0.10),
                  width: editing ? 1.2 : 0.8,
                ),
              ),
              child: Row(children: [
                const SizedBox(width: 12),
                AnimatedSwitcher(
                  duration: MintMotion.fast,
                  child: Icon(
                    privateMode
                        ? Icons.lock_rounded
                        : (UrlUtils.isSecure(url) ? Icons.lock_outline_rounded : Icons.public_rounded),
                    key: ValueKey('$privateMode${UrlUtils.isSecure(url)}'),
                    size: 16,
                    color: privateMode ? MintColors.privateAccent : MintColors.textSecondary,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: addrCtrl,
                    focusNode: addrFocus,
                    style: const TextStyle(fontSize: 13.5),
                    cursorColor: accent,
                    decoration: const InputDecoration(
                        hintText: 'Cari atau masukkan URL', border: InputBorder.none, isDense: true),
                    keyboardType: TextInputType.url,
                    textInputAction: TextInputAction.go,
                    onChanged: onChanged,
                    onSubmitted: onSubmit,
                  ),
                ),
                if (!editing && url.isNotEmpty)
                  Consumer(builder: (_, ref, __) {
                    final p = ref.watch(loadingProgressProvider);
                    final loading = p > 0 && p < 100;
                    return _IconBtn(
                      icon: loading ? Icons.close_rounded : Icons.refresh_rounded,
                      size: 19, box: 38,
                      onTap: () {
                        final c = ctrl.controllers[activeId()];
                        loading ? c?.stopLoading() : c?.reload();
                      },
                    );
                  })
                else
                  const SizedBox(width: 6),
              ]),
            ),
          ),
          AnimatedSize(
            duration: MintMotion.fast, curve: Curves.easeOutCubic,
            child: editing
                ? TextButton(
                    onPressed: onCancel,
                    style: TextButton.styleFrom(foregroundColor: accent, padding: const EdgeInsets.symmetric(horizontal: 10)),
                    child: const Text('Batal'),
                  )
                : Row(mainAxisSize: MainAxisSize.min, children: [
                    const SizedBox(width: 2),
                    Pressable(
                      onTap: () => context.push('/tabs'),
                      child: Container(
                        width: 36, height: 36,
                        decoration: BoxDecoration(
                          border: Border.all(color: Colors.white.withOpacity(0.55), width: 1.4),
                          borderRadius: BorderRadius.circular(11),
                        ),
                        child: Center(
                          child: AnimatedSwitcher(
                            duration: MintMotion.fast,
                            transitionBuilder: (c, a) => ScaleTransition(scale: a, child: FadeTransition(opacity: a, child: c)),
                            child: Text('$count',
                                key: ValueKey(count),
                                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                          ),
                        ),
                      ),
                    ),
                    _IconBtn(icon: Icons.more_vert_rounded, onTap: onMenu),
                  ]),
          ),
        ]),
      ),
    );
  }
}

class _IconBtn extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onTap;
  final bool enabled;
  final double size;
  final double box;
  const _IconBtn({required this.icon, this.onTap, this.enabled = true, this.size = 21, this.box = 40});
  @override
  Widget build(BuildContext context) => Pressable(
        onTap: enabled ? onTap : null,
        child: SizedBox(
          width: box, height: box,
          child: Icon(icon, size: size, color: enabled ? MintColors.textPrimary : Colors.white24),
        ),
      );
}

class _ProgressLine extends ConsumerWidget {
  final Color accent;
  const _ProgressLine({required this.accent});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(loadingProgressProvider);
    final show = p > 0 && p < 100;
    return IgnorePointer(
      child: AnimatedOpacity(
        opacity: show ? 1 : 0,
        duration: MintMotion.medium,
        child: TweenAnimationBuilder<double>(
          tween: Tween(end: (p / 100).clamp(0.0, 1.0)),
          duration: MintMotion.medium,
          curve: Curves.easeOutCubic,
          builder: (_, v, __) => Align(
            alignment: Alignment.centerLeft,
            child: FractionallySizedBox(
              widthFactor: v,
              child: Container(
                height: 2.5,
                decoration: BoxDecoration(
                  color: accent,
                  borderRadius: const BorderRadius.horizontal(right: Radius.circular(2)),
                  boxShadow: [BoxShadow(color: accent.withOpacity(0.6), blurRadius: 6)],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ───────────────────────── Menu ─────────────────────────

class _MenuTile {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool highlight;
  const _MenuTile(this.icon, this.label, this.onTap, {this.highlight = false});
}

class _MenuTileView extends StatelessWidget {
  final _MenuTile tile;
  final Color accent;
  const _MenuTileView({required this.tile, required this.accent});
  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: tile.onTap,
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Container(
          width: 52, height: 52,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            gradient: LinearGradient(
              begin: Alignment.topLeft, end: Alignment.bottomRight,
              colors: [
                (tile.highlight ? accent : Colors.white).withOpacity(tile.highlight ? 0.26 : 0.12),
                (tile.highlight ? accent : Colors.white).withOpacity(tile.highlight ? 0.10 : 0.04),
              ],
            ),
            border: Border.all(color: Colors.white.withOpacity(0.12), width: 0.8),
          ),
          child: Icon(tile.icon, color: tile.highlight ? accent : MintColors.textPrimary, size: 23),
        ),
        const SizedBox(height: 6),
        Text(tile.label,
            maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 11, color: MintColors.textSecondary)),
      ]),
    );
  }
}
