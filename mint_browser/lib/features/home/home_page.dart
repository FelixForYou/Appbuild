import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/mint_theme.dart';
import '../../core/widgets/glass.dart';
import '../../data/repositories/repositories.dart';

class Shortcut {
  final String name;
  final String url;
  final IconData icon;
  const Shortcut(this.name, this.url, this.icon);
}

const shortcuts = [
  Shortcut('Google', 'https://www.google.com', Icons.search_rounded),
  Shortcut('YouTube', 'https://m.youtube.com', Icons.play_circle_outline_rounded),
  Shortcut('Wikipedia', 'https://id.wikipedia.org', Icons.menu_book_rounded),
  Shortcut('GitHub', 'https://github.com', Icons.code_rounded),
  Shortcut('Tokopedia', 'https://www.tokopedia.com', Icons.storefront_rounded),
  Shortcut('Kompas', 'https://www.kompas.com', Icons.newspaper_rounded),
  Shortcut('X', 'https://x.com', Icons.alternate_email_rounded),
  Shortcut('Reddit', 'https://www.reddit.com', Icons.forum_rounded),
];

/// Homepage shown on an empty tab: aurora backdrop, search card, shortcuts,
/// recent sites. Entrance is staggered; only two blurred surfaces are used.
class HomePage extends ConsumerWidget {
  final void Function(String url) onOpen;
  final VoidCallback? onSearchTap;
  final bool isPrivate;
  const HomePage({super.key, required this.onOpen, this.onSearchTap, this.isPrivate = false});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final accent = isPrivate ? MintColors.privateAccent : MintColors.mint;
    final recent = isPrivate ? [] : HistoryRepository().all().take(5).toList();
    return AuroraBackground(
      isPrivate: isPrivate,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 40, 20, 24),
        physics: const BouncingScrollPhysics(),
        children: [
          Reveal(
            child: Column(children: [
              Container(
                width: 72, height: 72,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(24),
                  gradient: LinearGradient(
                    begin: Alignment.topLeft, end: Alignment.bottomRight,
                    colors: [accent.withOpacity(0.38), accent.withOpacity(0.10)],
                  ),
                  border: Border.all(color: Colors.white.withOpacity(0.18), width: 0.8),
                  boxShadow: [BoxShadow(color: accent.withOpacity(0.28), blurRadius: 28, offset: const Offset(0, 8))],
                ),
                child: Icon(Icons.eco_rounded, size: 38, color: accent),
              ),
              const SizedBox(height: 16),
              Text(isPrivate ? 'Mode Private' : 'MINT BROWSER',
                  style: Theme.of(context).textTheme.headlineSmall),
              const SizedBox(height: 6),
              Text(
                isPrivate
                    ? 'Tab ini tidak menyimpan riwayat, cookie, atau cache.'
                    : 'Cepat, privat, dan ringan.',
                textAlign: TextAlign.center,
                style: const TextStyle(color: MintColors.textSecondary),
              ),
            ]),
          ),
          const SizedBox(height: 26),
          Reveal(
            index: 1,
            child: Pressable(
              scale: 0.98,
              onTap: onSearchTap,
              child: GlassPanel(
                blur: true,
                radius: 26,
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 15),
                child: Row(children: [
                  Icon(Icons.search_rounded, color: accent, size: 21),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Text('Cari atau masukkan URL',
                        style: TextStyle(color: MintColors.textSecondary, fontSize: 14.5)),
                  ),
                ]),
              ),
            ),
          ),
          const SizedBox(height: 26),
          GridView.count(
            crossAxisCount: 4, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 14, crossAxisSpacing: 8,
            children: [
              for (var i = 0; i < shortcuts.length; i++)
                Reveal(index: 2 + i ~/ 2, child: _ShortcutTile(s: shortcuts[i], accent: accent, onTap: () => onOpen(shortcuts[i].url))),
            ],
          ),
          if (recent.isNotEmpty) ...[
            const SizedBox(height: 24),
            Reveal(
              index: 5,
              child: GlassPanel(
                blur: true,
                radius: 24,
                padding: const EdgeInsets.fromLTRB(6, 14, 6, 8),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Padding(
                    padding: EdgeInsets.fromLTRB(14, 0, 14, 6),
                    child: Text('Terakhir dikunjungi', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14.5)),
                  ),
                  ...recent.map((h) => ListTile(
                        dense: true,
                        leading: Icon(Icons.history_rounded, size: 19, color: accent),
                        title: Text(h.title.isEmpty ? h.url : h.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                        subtitle: Text(h.url, maxLines: 1, overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: MintColors.textSecondary, fontSize: 11.5)),
                        onTap: () => onOpen(h.url),
                      )),
                ]),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ShortcutTile extends StatelessWidget {
  final Shortcut s;
  final Color accent;
  final VoidCallback onTap;
  const _ShortcutTile({required this.s, required this.accent, required this.onTap});
  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Container(
          width: 54, height: 54,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            gradient: LinearGradient(
              begin: Alignment.topLeft, end: Alignment.bottomRight,
              colors: [Colors.white.withOpacity(0.14), Colors.white.withOpacity(0.04)],
            ),
            border: Border.all(color: Colors.white.withOpacity(0.12), width: 0.8),
          ),
          child: Icon(s.icon, color: accent, size: 25),
        ),
        const SizedBox(height: 7),
        Text(s.name, style: const TextStyle(fontSize: 11.5, color: MintColors.textSecondary),
            maxLines: 1, overflow: TextOverflow.ellipsis),
      ]),
    );
  }
}
