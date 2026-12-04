import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../core/theme/mint_theme.dart';
import '../../data/repositories/repositories.dart';
import '../browser/browser_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});
  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  final _repo = HistoryRepository();
  String _q = '';

  @override
  Widget build(BuildContext context) {
    var list = _repo.all();
    if (_q.isNotEmpty) {
      list = list.where((h) => h.title.toLowerCase().contains(_q) || h.url.toLowerCase().contains(_q)).toList();
    }
    return Scaffold(
      appBar: AppBar(
        title: const Text('Riwayat'),
        actions: [
          PopupMenuButton<String>(
            onSelected: (v) async {
              final now = DateTime.now();
              if (v == 'hour') await _repo.clearRange(now.subtract(const Duration(hours: 1)), now.add(const Duration(minutes: 1)));
              if (v == 'day') await _repo.clearRange(DateTime(now.year, now.month, now.day), now.add(const Duration(minutes: 1)));
              if (v == 'all') await _repo.clearAll();
              setState(() {});
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'hour', child: Text('Hapus 1 jam terakhir')),
              PopupMenuItem(value: 'day', child: Text('Hapus hari ini')),
              PopupMenuItem(value: 'all', child: Text('Hapus semua riwayat')),
            ],
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(56),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
            child: TextField(
              decoration: InputDecoration(
                hintText: 'Cari riwayat…', prefixIcon: const Icon(Icons.search_rounded, size: 19),
                filled: true, fillColor: MintColors.surface,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
                isDense: true,
              ),
              onChanged: (v) => setState(() => _q = v.toLowerCase()),
            ),
          ),
        ),
      ),
      body: list.isEmpty
          ? const Center(child: Text('Tidak ada riwayat.', style: TextStyle(color: MintColors.textSecondary)))
          : ListView.builder(
              itemCount: list.length,
              itemBuilder: (ctx, i) {
                final h = list[i];
                return Dismissible(
                  key: ValueKey(h.id),
                  direction: DismissDirection.endToStart,
                  background: Container(color: MintColors.danger, alignment: Alignment.centerRight,
                      padding: const EdgeInsets.only(right: 18), child: const Icon(Icons.delete_rounded, color: Colors.white)),
                  onDismissed: (_) async { await _repo.delete(h.id); },
                  child: ListTile(
                    leading: const CircleAvatar(backgroundColor: MintColors.surface2,
                        child: Icon(Icons.history_rounded, size: 17, color: MintColors.textSecondary)),
                    title: Text(h.title.isEmpty ? h.url : h.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                    subtitle: Text('${DateFormat('dd MMM, HH:mm').format(h.visitedAt)} • ${h.url}',
                        maxLines: 1, overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: MintColors.textSecondary, fontSize: 12)),
                    onTap: () {
                      ProviderScope.containerOf(context).read(browserControllerProvider.notifier).newTab(url: h.url);
                      context.go('/');
                    },
                  ),
                );
              },
            ),
    );
  }
}
