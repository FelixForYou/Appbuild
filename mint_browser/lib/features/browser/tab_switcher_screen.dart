import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/mint_theme.dart';
import '../../core/utils/url_utils.dart';
import '../../core/widgets/glass.dart';
import 'browser_controller.dart';

class TabSwitcherScreen extends ConsumerWidget {
  const TabSwitcherScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(browserControllerProvider);
    final ctrl = ref.read(browserControllerProvider.notifier);
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        title: Text('${state.tabs.length} Tab'),
        actions: [
          if (state.tabs.any((t) => t.isPrivate))
            TextButton(onPressed: () { ctrl.closeAllPrivate(); }, child: const Text('Tutup semua private')),
          IconButton(icon: const Icon(Icons.add_rounded), onPressed: () { ctrl.newTab(); context.pop(); }),
        ],
      ),
      body: AuroraBackground(
        isPrivate: state.privateMode,
        child: SafeArea(
          child: GridView.builder(
            padding: const EdgeInsets.fromLTRB(14, 64, 14, 90),
            physics: const BouncingScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2, crossAxisSpacing: 12, mainAxisSpacing: 12, childAspectRatio: 0.78),
            itemCount: state.tabs.length,
            itemBuilder: (ctx, i) {
              final t = state.tabs[i];
              final isActive = t.id == state.activeId;
              final accent = t.isPrivate ? MintColors.privateAccent : MintColors.mint;
              return Reveal(
                key: ValueKey(t.id),
                index: i,
                child: Pressable(
                  scale: 0.96,
                  onTap: () { ctrl.activate(t.id); context.pop(); },
                  child: AnimatedContainer(
                    duration: MintMotion.fast,
                    curve: MintMotion.standard,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(MintRadii.lg),
                      boxShadow: isActive
                          ? [BoxShadow(color: accent.withOpacity(0.28), blurRadius: 18)]
                          : const [],
                    ),
                    child: GlassPanel(
                      radius: MintRadii.lg,
                      tint: t.isPrivate ? MintColors.privateAccent : null,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(MintRadii.lg),
                          border: Border.all(color: isActive ? accent : Colors.transparent, width: 1.4),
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
                              Pressable(
                                onTap: () => ctrl.closeTab(t.id),
                                child: const Padding(
                                  padding: EdgeInsets.all(6),
                                  child: Icon(Icons.close_rounded, size: 17),
                                ),
                              ),
                            ]),
                          ),
                          Expanded(
                            child: Container(
                              width: double.infinity,
                              margin: const EdgeInsets.symmetric(horizontal: 10),
                              decoration: BoxDecoration(
                                color: Colors.black.withOpacity(0.26),
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Center(
                                child: Padding(
                                  padding: const EdgeInsets.all(10),
                                  child: Text(t.url.isEmpty ? 'MINT' : t.title,
                                      maxLines: 3, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center,
                                      style: TextStyle(
                                          fontWeight: FontWeight.w600,
                                          color: t.url.isEmpty ? accent : MintColors.textPrimary)),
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
                  ),
                ),
              );
            },
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        elevation: 2,
        backgroundColor: MintColors.mint, foregroundColor: const Color(0xFF06231C),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        onPressed: () { ctrl.newTab(); context.pop(); },
        icon: const Icon(Icons.add_rounded), label: const Text('Tab baru'),
      ),
    );
  }
}
