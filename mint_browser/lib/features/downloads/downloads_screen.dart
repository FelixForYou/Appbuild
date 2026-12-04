import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:open_filex/open_filex.dart';
import 'package:intl/intl.dart';
import '../../core/theme/mint_theme.dart';
import '../../data/models/models.dart';
import '../../services/download_service.dart';

String fmtBytes(int b) {
  if (b < 0) return '?';
  if (b < 1024) return '$b B';
  if (b < 1024 * 1024) return '${(b / 1024).toStringAsFixed(1)} KB';
  if (b < 1024 * 1024 * 1024) return '${(b / (1024 * 1024)).toStringAsFixed(1)} MB';
  return '${(b / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
}

class DownloadsScreen extends ConsumerWidget {
  const DownloadsScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = ref.watch(downloadServiceProvider);
    final svc = ref.read(downloadServiceProvider.notifier);
    return Scaffold(
      appBar: AppBar(title: const Text('Unduhan')),
      body: items.isEmpty
          ? const Center(child: Text('Belum ada unduhan.', style: TextStyle(color: MintColors.textSecondary)))
          : ListView.builder(
              itemCount: items.length,
              itemBuilder: (ctx, i) {
                final d = items[i];
                return Card(
                  margin: const EdgeInsets.fromLTRB(14, 6, 14, 6),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        const Icon(Icons.insert_drive_file_rounded, color: MintColors.mint, size: 22),
                        const SizedBox(width: 10),
                        Expanded(child: Text(d.fileName, maxLines: 1, overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w600))),
                        PopupMenuButton<String>(
                          onSelected: (v) {
                            if (v == 'remove') svc.remove(d.id);
                            if (v == 'removeFile') svc.remove(d.id, deleteFile: true);
                          },
                          itemBuilder: (_) => const [
                            PopupMenuItem(value: 'remove', child: Text('Hapus dari daftar')),
                            PopupMenuItem(value: 'removeFile', child: Text('Hapus file juga')),
                          ],
                        ),
                      ]),
                      const SizedBox(height: 6),
                      Text('${fmtBytes(d.received)} / ${fmtBytes(d.total)} • ${d.status.name} • ${DateFormat('dd MMM HH:mm').format(d.startedAt)}',
                          style: const TextStyle(color: MintColors.textSecondary, fontSize: 12)),
                      Text(d.path, style: const TextStyle(color: MintColors.textSecondary, fontSize: 11),
                          maxLines: 1, overflow: TextOverflow.ellipsis),
                      const SizedBox(height: 8),
                      if (d.status == DownloadStatus.downloading || d.status == DownloadStatus.paused)
                        LinearProgressIndicator(value: d.total > 0 ? d.progress : null,
                            backgroundColor: MintColors.surface2, color: MintColors.mint),
                      const SizedBox(height: 6),
                      Row(children: [
                        if (d.status == DownloadStatus.downloading)
                          TextButton.icon(onPressed: () => svc.pause(d.id),
                              icon: const Icon(Icons.pause_rounded, size: 17), label: const Text('Jeda')),
                        if (d.status == DownloadStatus.paused || d.status == DownloadStatus.failed)
                          TextButton.icon(onPressed: () => svc.resume(d.id),
                              icon: const Icon(Icons.play_arrow_rounded, size: 17), label: const Text('Lanjutkan')),
                        if (d.status == DownloadStatus.downloading || d.status == DownloadStatus.paused)
                          TextButton.icon(onPressed: () => svc.cancel(d.id),
                              icon: const Icon(Icons.close_rounded, size: 17), label: const Text('Batal')),
                        if (d.status == DownloadStatus.completed)
                          TextButton.icon(
                            onPressed: () async {
                              final f = File(d.path);
                              if (await f.exists()) { await OpenFilex.open(d.path); }
                            },
                            icon: const Icon(Icons.open_in_new_rounded, size: 17), label: const Text('Buka')),
                      ]),
                    ]),
                  ),
                );
              },
            ),
    );
  }
}
