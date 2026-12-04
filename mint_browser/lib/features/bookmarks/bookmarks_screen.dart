import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/mint_theme.dart';
import '../../data/models/models.dart';
import '../../data/repositories/repositories.dart';
import '../browser/browser_controller.dart';

class BookmarksScreen extends StatefulWidget {
  const BookmarksScreen({super.key});
  @override
  State<BookmarksScreen> createState() => _BookmarksScreenState();
}

class _BookmarksScreenState extends State<BookmarksScreen> {
  final _repo = BookmarkRepository();
  String _folder = 'Semua';

  @override
  Widget build(BuildContext context) {
    final all = _repo.all();
    final folders = ['Semua', ...{for (final b in all) b.folder}];
    final list = _folder == 'Semua' ? all : all.where((b) => b.folder == _folder).toList();
    return Scaffold(
      appBar: AppBar(title: const Text('Bookmark')),
      body: Column(children: [
        SizedBox(
          height: 46,
          child: ListView(
            scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            children: folders.map((f) => Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(label: Text(f), selected: _folder == f,
                      onSelected: (_) => setState(() => _folder = f)),
                )).toList(),
          ),
        ),
        Expanded(
          child: list.isEmpty
              ? const _Empty(icon: Icons.bookmarks_rounded, text: 'Belum ada bookmark di folder ini.')
              : ListView.builder(
                  itemCount: list.length,
                  itemBuilder: (ctx, i) {
                    final b = list[i];
                    return ListTile(
                      leading: const CircleAvatar(backgroundColor: MintColors.surface2,
                          child: Icon(Icons.bookmark_rounded, size: 17, color: MintColors.mint)),
                      title: Text(b.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                      subtitle: Text('${b.folder} • ${b.url}', maxLines: 1, overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: MintColors.textSecondary, fontSize: 12)),
                      trailing: PopupMenuButton<String>(
                        onSelected: (v) async {
                          if (v == 'edit') _edit(b);
                          if (v == 'delete') { await _repo.delete(b.id); setState(() {}); }
                        },
                        itemBuilder: (_) => const [
                          PopupMenuItem(value: 'edit', child: Text('Edit nama & folder')),
                          PopupMenuItem(value: 'delete', child: Text('Hapus')),
                        ],
                      ),
                      onTap: () {
                        final ctrl = ProviderScope.containerOf(context).read(browserControllerProvider.notifier);
                        ctrl.newTab(url: b.url);
                        context.go('/');
                      },
                    );
                  },
                ),
        ),
      ]),
    );
  }

  void _edit(Bookmark b) {
    final title = TextEditingController(text: b.title);
    final folder = TextEditingController(text: b.folder);
    showDialog(context: context, builder: (ctx) => AlertDialog(
          title: const Text('Edit bookmark'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: title, decoration: const InputDecoration(labelText: 'Nama')),
            TextField(controller: folder, decoration: const InputDecoration(labelText: 'Folder')),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Batal')),
            FilledButton(onPressed: () async {
              b.title = title.text.trim().isEmpty ? b.title : title.text.trim();
              b.folder = folder.text.trim().isEmpty ? b.folder : folder.text.trim();
              await _repo.save(b); if (ctx.mounted) Navigator.pop(ctx); setState(() {});
            }, child: const Text('Simpan')),
          ],
        ));
  }
}

class _Empty extends StatelessWidget {
  final IconData icon; final String text;
  const _Empty({required this.icon, required this.text});
  @override
  Widget build(BuildContext context) => Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 44, color: MintColors.border),
          const SizedBox(height: 10),
          Text(text, style: const TextStyle(color: MintColors.textSecondary)),
        ]),
      );
}
