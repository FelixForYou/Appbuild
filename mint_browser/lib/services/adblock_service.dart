import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/db/hive_db.dart';

/// Built-in ad & tracker blocking for Android WebView.
///
/// Honest scope: blocks network requests to a curated list of known ad/tracker
/// domains and URL patterns, natively. It cannot do cosmetic (CSS) filtering,
/// and because matching is native the app no longer counts blocked requests.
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

  /// Rules handed to the native WebView (ContentBlocker). Matching runs in
  /// Kotlin on the WebView's own thread, so there is no per-request round trip
  /// into Dart (that round trip was the main cause of laggy page loads).
  /// Built once and cached.
  static final List<ContentBlocker> blockers = _buildBlockers();

  static List<ContentBlocker> _buildBlockers() {
    final hosts = _blockedHosts.map(RegExp.escape).join('|');
    final subs = _blockedSubstrings.map(RegExp.escape).join('|');
    return [
      ContentBlocker(
        trigger: ContentBlockerTrigger(urlFilter: r'https?://([^/:?#]*\.)?(' + hosts + r')([:/?#].*)?'),
        action: ContentBlockerAction(type: ContentBlockerActionType.BLOCK),
      ),
      ContentBlocker(
        trigger: ContentBlockerTrigger(urlFilter: '.*(' + subs + ').*'),
        action: ContentBlockerAction(type: ContentBlockerActionType.BLOCK),
      ),
    ];
  }
}

final adBlockServiceProvider = Provider((_) => AdBlockService());
final blockedCountProvider = StateProvider<int>((_) => 0);
