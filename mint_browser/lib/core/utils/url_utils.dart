/// Safe URL handling: decides URL vs. search query, forces https where
/// sensible, and rejects dangerous schemes (javascript:, file:, data: in
/// the omnibox, intent:, etc.).
class UrlUtils {
  static const _blockedSchemes = ['javascript', 'file', 'data', 'intent', 'content', 'blob'];

  static bool looksLikeUrl(String input) {
    final s = input.trim();
    if (s.contains(' ')) return false;
    if (s.startsWith('http://') || s.startsWith('https://')) return true;
    // host.tld or host.tld/path, localhost, IPv4
    final hostPart = s.split('/').first.split('?').first;
    if (hostPart == 'localhost' || hostPart.startsWith('localhost:')) return true;
    if (RegExp(r'^\d{1,3}(\.\d{1,3}){3}(:\d+)?$').hasMatch(hostPart)) return true;
    return RegExp(r'^[a-zA-Z0-9-]+(\.[a-zA-Z0-9-]+)+(:\d+)?$').hasMatch(hostPart);
  }

  /// Returns a safe absolute URL, or null when the scheme is blocked.
  static String? normalize(String input) {
    final s = input.trim();
    if (s.isEmpty) return null;
    final scheme = s.contains('://') ? s.split('://').first.toLowerCase() : null;
    if (scheme != null && _blockedSchemes.contains(scheme)) return null;
    if (s.startsWith('http://') || s.startsWith('https://')) return s;
    if (s.startsWith('about:blank')) return s;
    return 'https://$s';
  }

  static String searchUrl(String engineUrlTemplate, String query) =>
      engineUrlTemplate.replaceAll('%s', Uri.encodeComponent(query));

  static String hostOf(String url) {
    try {
      return Uri.parse(url).host;
    } catch (_) {
      return url;
    }
  }

  static String prettyUrl(String url) {
    var u = url;
    if (u.startsWith('https://')) u = u.substring(8);
    if (u.startsWith('http://')) u = u.substring(7);
    if (u.endsWith('/') && u.split('/').length <= 2) u = u.substring(0, u.length - 1);
    return u;
  }

  static bool isSecure(String url) => url.startsWith('https://');
}
