import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/mint_theme.dart';
import '../../core/utils/url_utils.dart';
import 'browser_controller.dart';

class TabSwitcherScreen extends ConsumerWidget {
  const TabSwitcherScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(browserControllerProvider);
    final ctrl = ref.read(browserControllerProvider.notifier);
    return Scaffold(
      appBar: AppBar(
        title: Text('${state.tabs.length} Tab'),
        actions: [
          if (state.tabs.any((t) => t.isPrivate))
            TextButton(onPressed: () { ctrl.closeAllPrivate(); }, child: const Text('Tutup semua private')),
          IconButton(icon: const Icon(Icons.add_rounded), onPressed: () { ctrl.newTab(); context.pop(); }),
        ],
      ),
      body: GridView.builder(
        padding: const EdgeInsets.all(14),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2, crossAxisSpacing: 12, mainAxisSpacing: 12, childAspectRatio: 0.78),
        itemCount: state.tabs.length,
        itemBuilder: (ctx, i) {
          final t = state.tabs[i];
          final isActive = t.id == state.activeId;
          return AnimatedScale(
            scale: isActive ? 1.0 : 0.97,
            duration: MintMotion.fast, curve: MintMotion.spring,
            child: InkWell(
              borderRadius: BorderRadius.circular(MintRadii.lg),
              onTap: () { ctrl.activate(t.id); context.pop(); },
              child: Container(
                decoration: BoxDecoration(
                  color: t.isPrivate ? MintColors.privateBg : MintColors.surface,
                  borderRadius: BorderRadius.circular(MintRadii.lg),
                  border: Border.all(color: isActive ? MintColors.mint : MintColors.border, width: isActive ? 1.4 : 0.6),
                ),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 10, 4, 6),
                    child: Row(children: [
                      Icon(t.isPrivate ? Icons.lock_rounded : Icons.language_rounded,
                          size: 15, color: t.isPrivate ? MintColors.privateAccent : MintColors.textSecondary),
                      const SizedBox(width: 6),
                      Expanded(child: Text(t.url.isEmpty ? 'Tab Baru' : UrlUtils.hostOf(t.url),
                          maxLines: 1, overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 12, color: MintColors.textSecondary))),
                      IconButton(
                        iconSize: 17, padding: EdgeInsets.zero, constraints: const BoxConstraints(),
                        icon: const Icon(Icons.close_rounded),
                        onPressed: () => ctrl.closeTab(t.id),
                      ),
                    ]),
                  ),
                  Expanded(
                    child: Container(
                      width: double.infinity,
                      margin: const EdgeInsets.symmetric(horizontal: 10),
                      decoration: BoxDecoration(color: MintColors.surface2, borderRadius: BorderRadius.circular(12)),
                      child: Center(
                        child: Padding(
                          padding: const EdgeInsets.all(10),
                          child: Text(t.url.isEmpty ? 'MINT' : t.title,
                              maxLines: 3, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center,
                              style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  color: t.url.isEmpty ? MintColors.mint : MintColors.textPrimary)),
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: Text(t.url.isEmpty ? 'Halaman utama MINT' : UrlUtils.prettyUrl(t.url),
                        maxLines: 1, overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 11, color: MintColors.textSecondary)),
                  ),
                ]),
              ),
            ),
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: MintColors.mint, foregroundColor: const Color(0xFF06231C),
        onPressed: () { ctrl.newTab(); context.pop(); },
        icon: const Icon(Icons.add_rounded), label: const Text('Tab baru'),
      ),
    );
  }
}
