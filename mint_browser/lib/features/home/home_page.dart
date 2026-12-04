import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/mint_theme.dart';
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

/// Homepage shown on an empty tab: brand mark, shortcuts, recent sites.
class HomePage extends ConsumerWidget {
  final void Function(String url) onOpen;
  final bool isPrivate;
  const HomePage({super.key, required this.onOpen, this.isPrivate = false});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final recent = isPrivate ? [] : HistoryRepository().all().take(6).toList();
    return Container(
      color: isPrivate ? MintColors.privateBg : MintColors.background,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 48, 20, 24),
        children: [
          Center(
            child: Column(children: [
              Container(
                width: 64, height: 64,
                decoration: BoxDecoration(
                  color: (isPrivate ? MintColors.privateAccent : MintColors.mint).withOpacity(0.14),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Icon(Icons.eco_rounded, size: 34,
                    color: isPrivate ? MintColors.privateAccent : MintColors.mint),
              ),
              const SizedBox(height: 14),
              Text(isPrivate ? 'Mode Private' : 'MINT BROWSER',
                  style: Theme.of(context).textTheme.headlineSmall),
              const SizedBox(height: 6),
              Text(
                isPrivate
                    ? 'Tab ini tidak menyimpan riwayat, cookie, atau cache.'
                    : 'Cepat, privat, dan ringan.',
                style: const TextStyle(color: MintColors.textSecondary),
              ),
            ]),
          ),
          const SizedBox(height: 32),
          GridView.count(
            crossAxisCount: 4, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 14, crossAxisSpacing: 8,
            children: shortcuts.map((s) => _ShortcutTile(s: s, onTap: () => onOpen(s.url))).toList(),
          ),
          if (recent.isNotEmpty) ...[
            const SizedBox(height: 28),
            const Text('Terakhir dikunjungi', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
            const SizedBox(height: 10),
            ...recent.map((h) => ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const CircleAvatar(
                      backgroundColor: MintColors.surface2,
                      child: Icon(Icons.history_rounded, size: 18, color: MintColors.textSecondary)),
                  title: Text(h.title.isEmpty ? h.url : h.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                  subtitle: Text(h.url, maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: MintColors.textSecondary, fontSize: 12)),
                  onTap: () => onOpen(h.url),
                )),
          ],
        ],
      ),
    );
  }
}

class _ShortcutTile extends StatelessWidget {
  final Shortcut s;
  final VoidCallback onTap;
  const _ShortcutTile({required this.s, required this.onTap});
  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(MintRadii.md),
      onTap: onTap,
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Container(
          width: 52, height: 52,
          decoration: BoxDecoration(color: MintColors.surface, borderRadius: BorderRadius.circular(16),
              border: Border.all(color: MintColors.border, width: 0.6)),
          child: Icon(s.icon, color: MintColors.mint, size: 24),
        ),
        const SizedBox(height: 6),
        Text(s.name, style: const TextStyle(fontSize: 11.5, color: MintColors.textSecondary),
            maxLines: 1, overflow: TextOverflow.ellipsis),
      ]),
    );
  }
}
