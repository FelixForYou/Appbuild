import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/db/hive_db.dart';

/// Built-in ad & tracker blocking for Android WebView.
///
/// Honest scope: WebView can intercept network requests
/// (onShouldInterceptRequest). We match the request host against a curated
/// rule set of known ad/tracker domains and return an empty response.
/// This blocks most network-level ads/trackers; it cannot do cosmetic
/// (CSS) filtering like a full browser engine extension could.
class AdBlockService {
  static const _blockedHosts = <String>{
    'doubleclick.net', 'googlesyndication.com', 'googleadservices.com',
    'google-analytics.com', 'googletagmanager.com', 'googletagservices.com',
    'ads.yahoo.com', 'advertising.com', 'adnxs.com', 'adsrvr.org',
    'scorecardresearch.com', 'quantserve.com', 'moatads.com',
    'amazon-adsystem.com', 'facebook.net', 'connect.facebook.net',
    'analytics.twitter.com', 'ads-twitter.com', 'bat.bing.com',
    'hotjar.com', 'fullstory.com', 'mixpanel.com', 'segment.io',
    'amplitude.com', 'bugsnag.com', 'criteo.com', 'criteo.net',
    'taboola.com', 'outbrain.com', 'smartadserver.com', 'pubmatic.com',
    'rubiconproject.com', 'openx.net', 'casalemedia.com', 'contextweb.com',
    'adform.net', 'mathtag.com', 'bluekai.com', 'demdex.net',
    'krxd.net', 'exelator.com', 'turn.com', 'adsymptotic.com',
    'mgid.com', 'revcontent.com', 'popads.net', 'propellerads.com',
    'adcash.com', 'exoclick.com', 'juicyads.com', 'trafficjunky.com',
    'cdn.taboola.com', 'trc.taboola.com', 'widgets.outbrain.com',
  };

  static const _blockedSubstrings = <String>[
    '/ads/', '/adservice', 'pagead', 'adserver', '/banner_ads', 'tracking/pixel',
  ];

  Set<String> get allowlist =>
      HiveDb.box(HiveDb.allowlistBox).keys.map((e) => e.toString()).toSet();

  bool isAllowed(String? pageUrl) {
    if (pageUrl == null) return false;
    final host = Uri.tryParse(pageUrl)?.host ?? '';
    return allowlist.contains(host);
  }

  Future<void> setAllowed(String host, bool allowed) async {
    final box = HiveDb.box(HiveDb.allowlistBox);
    if (allowed) { await box.put(host, true); } else { await box.delete(host); }
  }

  bool shouldBlock(WebUri? requestUrl, String? pageHost) {
    if (requestUrl == null) return false;
    final host = requestUrl.host;
    if (host.isEmpty) return false;
    if (pageHost != null && host == pageHost) return false; // never block first-party host itself
    if (_blockedHosts.any((b) => host == b || host.endsWith('.$b'))) return true;
    final full = requestUrl.toString();
    return _blockedSubstrings.any(full.contains);
  }

  WebResourceResponse blockResponse() => WebResourceResponse(
        contentType: 'text/plain',
        contentEncoding: 'utf-8',
        data: null,
        statusCode: 204,
        reasonPhrase: 'Blocked by MINT',
        headers: {'Cache-Control': 'no-store'},
      );
}

final adBlockServiceProvider = Provider((_) => AdBlockService());
final blockedCountProvider = StateProvider<int>((_) => 0);
