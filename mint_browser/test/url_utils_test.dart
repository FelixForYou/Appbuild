import 'package:flutter_test/flutter_test.dart';
import 'package:mint_browser/core/utils/url_utils.dart';

void main() {
  group('UrlUtils.looksLikeUrl', () {
    test('accepts domains and full URLs', () {
      expect(UrlUtils.looksLikeUrl('google.com'), isTrue);
      expect(UrlUtils.looksLikeUrl('https://example.com/path?q=1'), isTrue);
      expect(UrlUtils.looksLikeUrl('localhost:8080'), isTrue);
      expect(UrlUtils.looksLikeUrl('192.168.1.1'), isTrue);
    });
    test('rejects plain search queries', () {
      expect(UrlUtils.looksLikeUrl('cara membuat kopi'), isFalse);
      expect(UrlUtils.looksLikeUrl('berita hari ini'), isFalse);
    });
  });
  group('UrlUtils.normalize', () {
    test('upgrades bare host to https', () {
      expect(UrlUtils.normalize('example.com'), 'https://example.com');
    });
    test('blocks dangerous schemes', () {
      expect(UrlUtils.normalize('javascript://alert(1)'), isNull);
      expect(UrlUtils.normalize('file:///etc/passwd'), isNull);
    });
  });
  test('search URL encodes query', () {
    expect(UrlUtils.searchUrl('https://duckduckgo.com/?q=%s', 'kopi & teh'),
        'https://duckduckgo.com/?q=kopi%20%26%20teh');
  });
}
