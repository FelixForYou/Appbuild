import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../core/theme/mint_theme.dart';
import '../../data/models/models.dart';
import '../../data/repositories/repositories.dart';
import '../browser/browser_controller.dart';

class SessionsScreen extends StatefulWidget {
  const SessionsScreen({super.key});
  @override
  State<SessionsScreen> createState() => _SessionsScreenState();
}

class _SessionsScreenState extends State<SessionsScreen> {
  final _repo = SessionRepository();

  @override
  Widget build(BuildContext context) {
    final list = _repo.all();
    return Scaffold(
      appBar: AppBar(title: const Text('Session Manager')),
      body: list.isEmpty
          ? const Center(child: Padding(
              padding: EdgeInsets.all(24),
              child: Text('Belum ada sesi tersimpan.\nSimpan sesi untuk memulihkan semua tab sekaligus nanti.',
                  textAlign: TextAlign.center, style: TextStyle(color: MintColors.textSecondary))))
          : ListView.builder(
              itemCount: list.length,
              itemBuilder: (ctx, i) {
                final s = list[i];
                return Card(
                  margin: const EdgeInsets.fromLTRB(14, 6, 14, 6),
                  child: ListTile(
                    leading: const Icon(Icons.layers_rounded, color: MintColors.mint),
                    title: Text(s.name),
                    subtitle: Text('${s.tabs.length} tab • ${DateFormat('dd MMM yyyy, HH:mm').format(s.savedAt)}',
                        style: const TextStyle(color: MintColors.textSecondary, fontSize: 12)),
                    trailing: PopupMenuButton<String>(
                      onSelected: (v) async {
                        if (v == 'rename') _rename(s);
                        if (v == 'delete') { await _repo.delete(s.id); setState(() {}); }
                      },
                      itemBuilder: (_) => const [
                        PopupMenuItem(value: 'rename', child: Text('Ganti nama')),
                        PopupMenuItem(value: 'delete', child: Text('Hapus sesi')),
                      ],
                    ),
                    onTap: () {
                      ProviderScope.containerOf(context)
                          .read(browserControllerProvider.notifier)
                          .restoreSession(s);
                      context.go('/');
                    },
                  ),
                );
              },
            ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: MintColors.mint, foregroundColor: const Color(0xFF06231C),
        icon: const Icon(Icons.save_rounded), label: const Text('Simpan sesi saat ini'),
        onPressed: _saveCurrent,
      ),
    );
  }

  void _saveCurrent() {
    final nameCtrl = TextEditingController(text: 'Sesi ${DateFormat('dd MMM HH:mm').format(DateTime.now())}');
    showDialog(context: context, builder: (ctx) => AlertDialog(
          title: const Text('Simpan sesi'),
          content: TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Nama sesi')),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Batal')),
            FilledButton(onPressed: () async {
              final ctrl = ProviderScope.containerOf(context).read(browserControllerProvider.notifier);
              await _repo.save(ctrl.snapshot(nameCtrl.text.trim().isEmpty ? 'Sesi' : nameCtrl.text.trim()));
              if (ctx.mounted) Navigator.pop(ctx);
              setState(() {});
            }, child: const Text('Simpan')),
          ],
        ));
  }

  void _rename(BrowsingSession s) {
    final c = TextEditingController(text: s.name);
    showDialog(context: context, builder: (ctx) => AlertDialog(
          title: const Text('Ganti nama sesi'),
          content: TextField(controller: c, decoration: const InputDecoration(labelText: 'Nama')),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Batal')),
            FilledButton(onPressed: () async {
              s.name = c.text.trim().isEmpty ? s.name : c.text.trim();
              await _repo.save(s); if (ctx.mounted) Navigator.pop(ctx); setState(() {});
            }, child: const Text('Simpan')),
          ],
        ));
  }
}
