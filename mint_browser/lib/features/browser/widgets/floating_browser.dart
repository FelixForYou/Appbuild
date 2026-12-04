import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import '../../../core/theme/mint_theme.dart';

class FloatingState {
  final bool open;
  final bool minimized;
  final String url;
  const FloatingState({this.open = false, this.minimized = false, this.url = 'https://www.google.com'});
  FloatingState copyWith({bool? open, bool? minimized, String? url}) =>
      FloatingState(open: open ?? this.open, minimized: minimized ?? this.minimized, url: url ?? this.url);
}

/// Floating Browser: a real, usable second WebView window inside the app.
/// Draggable by its title bar, resizable from the bottom-right handle,
/// minimizable to a bubble, maximizable, and closable — while the main
/// browser underneath stays fully interactive when it is not covered.
class FloatingBrowser extends StatefulWidget {
  final FloatingState state;
  final ValueChanged<FloatingState> onChanged;
  const FloatingBrowser({super.key, required this.state, required this.onChanged});

  @override
  State<FloatingBrowser> createState() => _FloatingBrowserState();
}

class _FloatingBrowserState extends State<FloatingBrowser> {
  Offset _pos = const Offset(16, 90);
  Size _size = const Size(330, 430);
  InAppWebViewController? _web;
  final _urlCtrl = TextEditingController();

  @override
  Widget build(BuildContext context) {
    final st = widget.state;
    if (!st.open) return const SizedBox.shrink();
    final screen = MediaQuery.of(context).size;

    if (st.minimized) {
      return Positioned(
        right: 16, bottom: 96,
        child: GestureDetector(
          onTap: () => widget.onChanged(st.copyWith(minimized: false)),
          child: Container(
            width: 56, height: 56,
            decoration: BoxDecoration(color: MintColors.mint, borderRadius: BorderRadius.circular(18),
                boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.4), blurRadius: 14)]),
            child: const Icon(Icons.web_asset_rounded, color: Color(0xFF06231C)),
          ),
        ),
      );
    }

    final w = _size.width.clamp(240.0, screen.width - 8);
    final h = _size.height.clamp(280.0, screen.height - 60);
    return Positioned(
      left: _pos.dx.clamp(0.0, screen.width - w),
      top: _pos.dy.clamp(0.0, screen.height - h),
      child: Material(
        elevation: 18,
        borderRadius: BorderRadius.circular(MintRadii.lg),
        child: Container(
          width: w, height: h,
          decoration: BoxDecoration(
            color: MintColors.surface,
            borderRadius: BorderRadius.circular(MintRadii.lg),
            border: Border.all(color: MintColors.border),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(children: [
            GestureDetector(
              onPanUpdate: (d) => setState(() => _pos += d.delta),
              child: Container(
                height: 46, color: MintColors.surface2,
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Row(children: [
                  const Icon(Icons.drag_indicator_rounded, color: MintColors.textSecondary, size: 18),
                  Expanded(
                    child: SizedBox(
                      height: 32,
                      child: TextField(
                        controller: _urlCtrl..text = st.url,
                        style: const TextStyle(fontSize: 12.5),
                        decoration: InputDecoration(
                          hintText: 'URL atau cari…',
                          isDense: true,
                          filled: true, fillColor: MintColors.surface,
                          contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
                        ),
                        onSubmitted: (v) {
                          final url = v.startsWith('http') ? v : 'https://www.google.com/search?q=${Uri.encodeComponent(v)}';
                          widget.onChanged(st.copyWith(url: url));
                          _web?.loadUrl(urlRequest: URLRequest(url: WebUri(url)));
                        },
                      ),
                    ),
                  ),
                  IconButton(iconSize: 18, icon: const Icon(Icons.remove_rounded),
                      onPressed: () => widget.onChanged(st.copyWith(minimized: true))),
                  IconButton(iconSize: 18, icon: const Icon(Icons.open_in_full_rounded),
                      onPressed: () => setState(() { _pos = Offset.zero; _size = Size(screen.width, screen.height - 40); })),
                  IconButton(iconSize: 18, icon: const Icon(Icons.close_rounded),
                      onPressed: () => widget.onChanged(st.copyWith(open: false))),
                ]),
              ),
            ),
            Expanded(
              child: Stack(children: [
                InAppWebView(
                  initialUrlRequest: URLRequest(url: WebUri(st.url)),
                  initialSettings: InAppWebViewSettings(javaScriptEnabled: true, supportZoom: true),
                  onWebViewCreated: (c) => _web = c,
                  onLoadStop: (c, url) {
                    if (url != null) widget.onChanged(st.copyWith(url: url.toString()));
                  },
                ),
                Positioned(
                  right: 0, bottom: 0,
                  child: GestureDetector(
                    onPanUpdate: (d) => setState(() => _size = Size(_size.width + d.delta.dx, _size.height + d.delta.dy)),
                    child: Container(width: 26, height: 26, color: Colors.transparent,
                        child: const Icon(Icons.south_east_rounded, size: 16, color: MintColors.textSecondary)),
                  ),
                ),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}
