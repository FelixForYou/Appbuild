import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../data/models/models.dart';
import '../../../services/adblock_service.dart';
import '../../../services/download_service.dart';
import '../../../services/settings_service.dart';
import '../browser_controller.dart';

class MintWebView extends ConsumerStatefulWidget {
  final BrowserTabModel tab;
  const MintWebView({super.key, required this.tab});
  @override
  ConsumerState<MintWebView> createState() => _MintWebViewState();
}

class _MintWebViewState extends ConsumerState<MintWebView> with AutomaticKeepAliveClientMixin {
  PullToRefreshController? _refresh;
  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _refresh = PullToRefreshController(onRefresh: () async {
      final c = ref.read(browserControllerProvider.notifier).controllers[widget.tab.id];
      await c?.reload();
    });
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final settings = ref.watch(settingsProvider);
    final ctrl = ref.read(browserControllerProvider.notifier);
    final isActive = ref.watch(browserControllerProvider.select((s) => s.activeId == widget.tab.id));

    return InAppWebView(
      initialUrlRequest: widget.tab.url.isEmpty
          ? null
          : URLRequest(url: WebUri(widget.tab.url)),
      initialSettings: InAppWebViewSettings(
        javaScriptEnabled: settings.javaScriptEnabled,
        thirdPartyCookiesEnabled: settings.cookiesEnabled && !widget.tab.isPrivate,
        cacheEnabled: !widget.tab.isPrivate,
        incognito: widget.tab.isPrivate,
        supportZoom: true,
        builtInZoomControls: true,
        displayZoomControls: false,
        useShouldInterceptRequest: true,
        useOnDownloadStart: true,
        safeBrowsingEnabled: true,
        mixedContentMode: MixedContentMode.MIXED_CONTENT_NEVER_ALLOW,
        userAgent: 'Mozilla/5.0 (Linux; Android 13) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0 Mobile Safari/537.36 MintBrowser/1.0',
      ),
      pullToRefreshController: _refresh,
      onWebViewCreated: (c) {
        ctrl.controllers[widget.tab.id] = c;
        // Restricted JS bridge: only a read-only title ping is exposed.
        c.addJavaScriptHandler(handlerName: 'mintPing', callback: (args) => 'ok');
      },
      onLoadStart: (c, url) {
        if (!isActive) return;
        ref.read(webErrorProvider.notifier).state = null;
        if (url != null) ctrl.updateTab(widget.tab.id, url: url.toString());
      },
      onLoadStop: (c, url) async {
        _refresh?.endRefreshing();
        if (url != null) {
          final title = await c.getTitle();
          ctrl.updateTab(widget.tab.id, url: url.toString(), title: title);
          ctrl.recordHistory(ctrl.tabById(widget.tab.id));
        }
        if (isActive) _syncNav(c);
      },
      onProgressChanged: (c, p) {
        if (isActive) ref.read(loadingProgressProvider.notifier).state = p;
      },
      onTitleChanged: (c, title) {
        if (title != null) ctrl.updateTab(widget.tab.id, title: title);
      },
      onUpdateVisitedHistory: (c, url, isReload) {
        if (url != null) ctrl.updateTab(widget.tab.id, url: url.toString());
        if (isActive) _syncNav(c);
      },
      onReceivedError: (c, request, error) {
        if (request.isForMainFrame != true) return;
        if (!isActive) return;
        final desc = error.description;
        final isOffline = desc.contains('ERR_INTERNET_DISCONNECTED') || desc.contains('ERR_NAME_NOT_RESOLVED') || desc.contains('net::ERR_ADDRESS');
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
        if (isActive) {
          ref.read(webErrorProvider.notifier).state = const WebErrorInfo(
            'Koneksi tidak aman (SSL)',
            'Sertifikat situs ini tidak valid. MINT membatalkan koneksi untuk melindungi data kamu.',
          );
        }
        return ServerTrustAuthResponse(action: ServerTrustAuthResponseAction.CANCEL);
      },
      shouldInterceptRequest: (c, request) async {
        if (!settings.adBlockEnabled) return null;
        final adblock = ref.read(adBlockServiceProvider);
        final pageUrl = await c.getUrl();
        if (adblock.isAllowed(pageUrl?.toString())) return null;
        if (adblock.shouldBlock(request.url, pageUrl?.host)) {
          if (isActive) ref.read(blockedCountProvider.notifier).state++;
          return adblock.blockResponse();
        }
        return null;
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
    ref.read(canGoBackProvider.notifier).state = await c.canGoBack();
    ref.read(canGoForwardProvider.notifier).state = await c.canGoForward();
  }
}
