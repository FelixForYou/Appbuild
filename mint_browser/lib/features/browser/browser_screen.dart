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
import '../../data/models/models.dart';
import '../../data/repositories/repositories.dart';
import '../../services/adblock_service.dart';
import '../../services/settings_service.dart';
import '../home/home_page.dart';
import 'browser_controller.dart';
import 'widgets/error_page.dart';
import 'widgets/floating_browser.dart';
import 'widgets/mint_webview.dart';

class BrowserScreen extends ConsumerStatefulWidget {
  const BrowserScreen({super.key});
  @override
  ConsumerState<BrowserScreen> createState() => _BrowserScreenState();
}

class _BrowserScreenState extends ConsumerState<BrowserScreen> {
  final _addrCtrl = TextEditingController();
  final _addrFocus = FocusNode();
  bool _editing = false;
  List<String> _suggestions = [];
  Timer? _debounce;
  FloatingState _floating = const FloatingState();

  @override
  void initState() {
    super.initState();
    _addrFocus.addListener(() => setState(() => _editing = _addrFocus.hasFocus));
  }

  @override
  void dispose() { _addrCtrl.dispose(); _addrFocus.dispose(); _debounce?.cancel(); super.dispose(); }

  BrowserController get _ctrl => ref.read(browserControllerProvider.notifier);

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
    } else {
      // WebView not created yet (homepage tab): rebuilding with the URL set
      // makes MintWebView load it via initialUrlRequest.
      setState(() {});
    }
    _addrFocus.unfocus();
  }

  void _fetchSuggestions(String q) {
    _debounce?.cancel();
    if (q.trim().isEmpty) { setState(() => _suggestions = []); return; }
    final history = HistoryRepository().all()
        .where((h) => h.url.toLowerCase().contains(q.toLowerCase()) || h.title.toLowerCase().contains(q.toLowerCase()))
        .map((h) => h.url).take(3).toList();
    _debounce = Timer(const Duration(milliseconds: 220), () async {
      try {
        final res = await Dio().get('https://ac.duckduckgo.com/ac/',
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

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(browserControllerProvider);
    final settings = ref.watch(settingsProvider);
    final progress = ref.watch(loadingProgressProvider);
    final error = ref.watch(webErrorProvider);
    final active = state.tabs.isEmpty ? null : state.active;
    if (active == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));

    if (!_editing && _addrCtrl.text != active.url) {
      _addrCtrl.text = active.url.isEmpty ? '' : UrlUtils.prettyUrl(active.url);
    }
    final accent = state.privateMode ? MintColors.privateAccent : settings.accent;

    final toolbar = _buildToolbar(context, state, active, accent);
    return Scaffold(
      backgroundColor: state.privateMode ? MintColors.privateBg : MintColors.background,
      body: SafeArea(
        child: Column(children: [
          if (!settings.toolbarAtBottom) toolbar,
          Expanded(
            child: Stack(children: [
              IndexedStack(
                index: state.tabs.indexWhere((t) => t.id == state.activeId).clamp(0, state.tabs.length - 1),
                children: state.tabs.map((t) {
                  if (t.url.isEmpty) {
                    return HomePage(isPrivate: t.isPrivate, onOpen: (url) {
                      _ctrl.updateTab(t.id, url: url);
                      setState(() {});
                    });
                  }
                  return MintWebView(key: ValueKey(t.id), tab: t);
                }).toList(),
              ),
              if (error != null && active.url.isNotEmpty)
                MintErrorPage(
                  error: error,
                  onRetry: () { ref.read(webErrorProvider.notifier).state = null; _ctrl.controllers[active.id]?.reload(); },
                  onBack: () async {
                    ref.read(webErrorProvider.notifier).state = null;
                    final c = _ctrl.controllers[active.id];
                    if (c != null && await c.canGoBack()) { await c.goBack(); } else { _ctrl.updateTab(active.id, url: ''); setState(() {}); }
                  },
                ),
              if (_editing) _buildSuggestions(active),
              FloatingBrowser(state: _floating, onChanged: (s) => setState(() => _floating = s)),
            ]),
          ),
          if (progress > 0 && progress < 100)
            LinearProgressIndicator(
              value: progress / 100, minHeight: 2.5,
              backgroundColor: Colors.transparent, color: accent,
            ),
          if (settings.toolbarAtBottom) toolbar,
        ]),
      ),
    );
  }

  Widget _buildSuggestions(BrowserTabModel active) {
    return Positioned.fill(
      child: Container(
        color: MintColors.background,
        child: ListView(children: [
          if (_addrCtrl.text.isNotEmpty)
            ListTile(
              leading: const Icon(Icons.search_rounded, color: MintColors.mint),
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
            leading: const Icon(Icons.content_paste_rounded, color: MintColors.textSecondary),
            title: const Text('Tempel dari clipboard'),
            onTap: () async {
              final data = await Clipboard.getData('text/plain');
              if (data?.text != null) _load(data!.text!);
            },
          ),
        ]),
      ),
    );
  }

  Widget _buildToolbar(BuildContext context, BrowserState state, BrowserTabModel active, Color accent) {
    final canBack = ref.watch(canGoBackProvider);
    final canFwd = ref.watch(canGoForwardProvider);
    final progress = ref.watch(loadingProgressProvider);
    final loading = progress > 0 && progress < 100;
    final bookmarked = active.url.isNotEmpty && BookmarkRepository().isBookmarked(active.url);

    return Container(
      decoration: const BoxDecoration(
        color: MintColors.surface,
        border: Border(top: BorderSide(color: MintColors.border, width: 0.6)),
      ),
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
      child: Row(children: [
        _ToolBtn(icon: Icons.arrow_back_rounded, enabled: canBack,
            onTap: () => _ctrl.controllers[active.id]?.goBack()),
        _ToolBtn(icon: Icons.arrow_forward_rounded, enabled: canFwd,
            onTap: () => _ctrl.controllers[active.id]?.goForward()),
        Expanded(
          child: AnimatedContainer(
            duration: MintMotion.fast, curve: MintMotion.standard,
            height: 44,
            decoration: BoxDecoration(
              color: MintColors.surface2,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: _editing ? accent : MintColors.border, width: _editing ? 1.2 : 0.6),
            ),
            child: Row(children: [
              const SizedBox(width: 12),
              Icon(
                state.privateMode ? Icons.lock_rounded : (UrlUtils.isSecure(active.url) ? Icons.lock_outline_rounded : Icons.public_rounded),
                size: 16, color: state.privateMode ? MintColors.privateAccent : MintColors.textSecondary),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: _addrCtrl, focusNode: _addrFocus,
                  style: const TextStyle(fontSize: 13.5),
                  decoration: const InputDecoration(
                    hintText: 'Cari atau masukkan URL', border: InputBorder.none, isDense: true),
                  keyboardType: TextInputType.url,
                  textInputAction: TextInputAction.go,
                  onChanged: _fetchSuggestions,
                  onSubmitted: _load,
                ),
              ),
              if (loading)
                IconButton(icon: const Icon(Icons.close_rounded, size: 19),
                    onPressed: () => _ctrl.controllers[active.id]?.stopLoading())
              else if (active.url.isNotEmpty)
                IconButton(icon: const Icon(Icons.refresh_rounded, size: 19),
                    onPressed: () => _ctrl.controllers[active.id]?.reload()),
              if (active.url.isNotEmpty)
                IconButton(
                  icon: Icon(bookmarked ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
                      size: 19, color: bookmarked ? accent : null),
                  onPressed: () async {
                    final repo = BookmarkRepository();
                    if (bookmarked) { await repo.removeByUrl(active.url); } else {
                      await repo.save(Bookmark(title: active.title, url: active.url));
                    }
                    setState(() {});
                  },
                ),
            ]),
          ),
        ),
        const SizedBox(width: 4),
        InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => context.push('/tabs'),
          child: Container(
            width: 38, height: 38,
            decoration: BoxDecoration(border: Border.all(color: MintColors.border, width: 1.1), borderRadius: BorderRadius.circular(11)),
            child: Center(child: Text('${state.tabs.length}',
                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5))),
          ),
        ),
        _ToolBtn(icon: Icons.more_vert_rounded, onTap: () => _showMenu(context, active)),
      ]),
    );
  }

  void _showMenu(BuildContext context, BrowserTabModel active) {
    final settings = ref.read(settingsProvider);
    final blocked = ref.read(blockedCountProvider);
    showModalBottomSheet(
      context: context, backgroundColor: MintColors.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => SafeArea(
        child: ListView(shrinkWrap: true, padding: const EdgeInsets.symmetric(vertical: 10), children: [
          Center(child: Container(width: 38, height: 4,
              decoration: BoxDecoration(color: MintColors.border, borderRadius: BorderRadius.circular(2)))),
          const SizedBox(height: 8),
          _MenuItem(icon: Icons.add_rounded, label: 'Tab baru', onTap: () { _ctrl.newTab(); Navigator.pop(ctx); setState(() {}); }),
          _MenuItem(icon: Icons.lock_rounded,
              label: ref.read(browserControllerProvider).privateMode ? 'Keluar mode private' : 'Tab private baru',
              onTap: () {
            final on = !ref.read(browserControllerProvider).privateMode;
            _ctrl.setPrivateMode(on); Navigator.pop(ctx); setState(() {});
          }),
          _MenuItem(icon: Icons.web_asset_rounded, label: 'Floating Browser',
              onTap: () { setState(() => _floating = _floating.copyWith(open: true, minimized: false, url: active.url.isEmpty ? 'https://www.google.com' : active.url)); Navigator.pop(ctx); }),
          _MenuItem(icon: Icons.bookmarks_rounded, label: 'Bookmark', onTap: () { Navigator.pop(ctx); context.push('/bookmarks'); }),
          _MenuItem(icon: Icons.history_rounded, label: 'Riwayat', onTap: () { Navigator.pop(ctx); context.push('/history'); }),
          _MenuItem(icon: Icons.download_rounded, label: 'Unduhan', onTap: () { Navigator.pop(ctx); context.push('/downloads'); }),
          _MenuItem(icon: Icons.layers_rounded, label: 'Sesi tersimpan', onTap: () { Navigator.pop(ctx); context.push('/sessions'); }),
          _MenuItem(icon: Icons.shield_rounded,
              label: 'Ad Blocker ${settings.adBlockEnabled ? 'aktif' : 'nonaktif'} • $blocked diblokir sesi ini',
              onTap: () { Navigator.pop(ctx); context.push('/settings'); }),
          if (active.url.isNotEmpty) ...[
            _MenuItem(icon: Icons.copy_rounded, label: 'Salin URL', onTap: () {
              Clipboard.setData(ClipboardData(text: active.url)); Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('URL disalin')));
            }),
            _MenuItem(icon: Icons.share_rounded, label: 'Bagikan', onTap: () { Navigator.pop(ctx); Share.share(active.url); }),
          ],
          _MenuItem(icon: Icons.settings_rounded, label: 'Pengaturan', onTap: () { Navigator.pop(ctx); context.push('/settings'); }),
        ]),
      ),
    );
  }
}

class _ToolBtn extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onTap;
  final bool enabled;
  const _ToolBtn({required this.icon, this.onTap, this.enabled = true});
  @override
  Widget build(BuildContext context) => IconButton(
        icon: Icon(icon, size: 21),
        color: enabled ? MintColors.textPrimary : MintColors.border,
        onPressed: enabled ? onTap : null,
      );
}

class _MenuItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  const _MenuItem({required this.icon, required this.label, required this.onTap});
  @override
  Widget build(BuildContext context) => ListTile(
        leading: Icon(icon, color: MintColors.mint, size: 21),
        title: Text(label, style: const TextStyle(fontSize: 14.5)),
        onTap: onTap,
      );
}

