import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../data/models/models.dart';
import '../../../services/adblock_service.dart';
import '../../../services/download_service.dart';
import '../../../services/settings_service.dart';
import '../browser_controller.dart';

const _mintUserAgent =
    'Mozilla/5.0 (Linux; Android 13) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0 Mobile Safari/537.36 MintBrowser/1.0';

/// One tab's WebView.
///
/// Performance notes:
/// - Ad blocking is native (ContentBlocker); no `shouldInterceptRequest`
///   round trip into Dart per sub-resource.
/// - Settings are read once and re-applied only when a relevant setting
///   changes, instead of rebuilding on every settings change.
/// - A background tab is paused (`pause()`) so its JS/animations stop
///   consuming CPU, and resumed when it becomes active again.
class MintWebView extends ConsumerStatefulWidget {
  final BrowserTabModel tab;
  const MintWebView({super.key, required this.tab});
  @override
  ConsumerState<MintWebView> createState() => _MintWebViewState();
}

class _MintWebViewState extends ConsumerState<MintWebView> {
  PullToRefreshController? _refresh;
  InAppWebViewController? _web;
  bool _blockersOn = false;
  bool _active = false;

  BrowserController get _ctrl => ref.read(browserControllerProvider.notifier);

  @override
  void initState() {
    super.initState();
    _active = ref.read(browserControllerProvider).activeId == widget.tab.id;
    _blockersOn = _wantBlockers(widget.tab.url);
    _refresh = PullToRefreshController(
      settings: PullToRefreshSettings(color: ref.read(settingsProvider).accent),
      onRefresh: () async => _web?.reload(),
    );
  }

  @override
  void dispose() {
    final c = _ctrl.controllers;
    if (identical(c[widget.tab.id], _web)) c.remove(widget.tab.id);
    super.dispose();
  }

  InAppWebViewSettings _settings({required bool blockers}) {
    final s = ref.read(settingsProvider);
    return InAppWebViewSettings(
      javaScriptEnabled: s.javaScriptEnabled,
      thirdPartyCookiesEnabled: s.cookiesEnabled && !widget.tab.isPrivate,
      cacheEnabled: !widget.tab.isPrivate,
      incognito: widget.tab.isPrivate,
      supportZoom: true,
      builtInZoomControls: true,
      displayZoomControls: false,
      // Native ad blocking. NOT useShouldInterceptRequest (Dart round trip).
      contentBlockers: blockers ? AdBlockService.blockers : const [],
      useOnDownloadStart: true,
      safeBrowsingEnabled: true,
      mixedContentMode: MixedContentMode.MIXED_CONTENT_NEVER_ALLOW,
      // Smoother scrolling / less overdraw.
      overScrollMode: OverScrollMode.NEVER,
      verticalScrollbarThumbColor: Colors.transparent,
      userAgent: _mintUserAgent,
    );
  }

  bool _wantBlockers(String? url) {
    if (!ref.read(settingsProvider).adBlockEnabled) return false;
    return !ref.read(adBlockServiceProvider).isAllowed(url);
  }

  /// Re-apply settings only when something that matters actually changed.
  Future<void> _reapply() async {
    final c = _web;
    if (c == null) return;
    final want = _wantBlockers(widget.tab.url);
    _blockersOn = want;
    await c.setSettings(settings: _settings(blockers: want));
  }

  Future<void> _syncBlockers(String? url) async {
    final want = _wantBlockers(url);
    if (want == _blockersOn) return;
    _blockersOn = want;
    await _web?.setSettings(settings: _settings(blockers: want));
  }

  @override
  Widget build(BuildContext context) {
    // Pause background tabs, resume the active one.
    ref.listen<bool>(
      browserControllerProvider.select((s) => s.activeId == widget.tab.id),
      (_, isActive) {
        _active = isActive;
        final c = _web;
        if (c == null) return;
        if (isActive) { c.resume(); } else { c.pause(); }
      },
    );
    ref.listen(
      settingsProvider.select((s) => (s.javaScriptEnabled, s.cookiesEnabled, s.adBlockEnabled)),
      (_, __) => _reapply(),
    );

    final ctrl = _ctrl;
    final tab = widget.tab;

    return InAppWebView(
      initialUrlRequest: tab.url.isEmpty ? null : URLRequest(url: WebUri(tab.url)),
      initialSettings: _settings(blockers: _blockersOn),
      pullToRefreshController: _refresh,
      onWebViewCreated: (c) {
        _web = c;
        ctrl.controllers[tab.id] = c;
        if (!_active) c.pause();
        // Restricted JS bridge: only a read-only ping is exposed.
        c.addJavaScriptHandler(handlerName: 'mintPing', callback: (args) => 'ok');
      },
      onLoadStart: (c, url) {
        _syncBlockers(url?.toString());
        if (!_active) return;
        ref.read(webErrorProvider.notifier).state = null;
        if (url != null) ctrl.updateTab(tab.id, url: url.toString());
      },
      onLoadStop: (c, url) async {
        _refresh?.endRefreshing();
        if (url != null) {
          final title = await c.getTitle();
          ctrl.updateTab(tab.id, url: url.toString(), title: title);
          ctrl.recordHistory(ctrl.tabById(tab.id));
        }
        if (_active) _syncNav(c);
      },
      onProgressChanged: (c, p) {
        if (_active) {
          final n = ref.read(loadingProgressProvider.notifier);
          // Throttle: only publish meaningful steps to avoid rebuild spam.
          if (p == 100 || p == 0 || (p - n.state).abs() >= 8) n.state = p;
        }
      },
      onTitleChanged: (c, title) {
        if (title != null) ctrl.updateTab(tab.id, title: title);
      },
      onUpdateVisitedHistory: (c, url, isReload) {
        if (url != null) ctrl.updateTab(tab.id, url: url.toString());
        if (_active) _syncNav(c);
      },
      onReceivedError: (c, request, error) {
        if (request.isForMainFrame != true || !_active) return;
        final desc = error.description;
        final isOffline = desc.contains('ERR_INTERNET_DISCONNECTED') ||
            desc.contains('ERR_NAME_NOT_RESOLVED') ||
            desc.contains('net::ERR_ADDRESS');
        ref.read(webErrorProvider.notifier).state = WebErrorInfo(
          isOffline ? 'Tidak ada koneksi internet' : 'Halaman tidak dapat dimuat',
          isOffline
              ? 'Periksa Wi-Fi atau data seluler kamu, lalu coba lagi.'
              : 'Situs ini tidak dapat dijangkau atau menolak koneksi. ($desc)',
          error.type.hashCode,
        );
      },
      onReceivedServerTrustAuthRequest: (c, challenge) async {
        // SECURITY: never silently proceed on a bad certificate.
        if (_active) {
          ref.read(webErrorProvider.notifier).state = const WebErrorInfo(
            'Koneksi tidak aman (SSL)',
            'Sertifikat situs ini tidak valid. MINT membatalkan koneksi untuk melindungi data kamu.',
          );
        }
        return ServerTrustAuthResponse(action: ServerTrustAuthResponseAction.CANCEL);
      },
      onDownloadStartRequest: (c, request) async {
        final cookies = await CookieManager.instance().getCookies(url: request.url);
        ref.read(downloadServiceProvider.notifier).start(
              request.url.toString(),
              suggestedName: request.suggestedFilename,
              userAgent: request.userAgent,
              cookies: cookies.map((e) => '${e.name}=${e.value}').join('; '),
            );
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Unduhan dimulai — lihat Download Manager')));
        }
      },
    );
  }

  Future<void> _syncNav(InAppWebViewController c) async {
    final back = await c.canGoBack();
    final fwd = await c.canGoForward();
    if (!mounted) return;
    ref.read(canGoBackProvider.notifier).state = back;
    ref.read(canGoForwardProvider.notifier).state = fwd;
  }
}
