import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/router/app_router.dart';
import 'core/theme/mint_theme.dart';
import 'services/settings_service.dart';

class MintApp extends ConsumerWidget {
  const MintApp({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final accent = ref.watch(settingsProvider.select((s) => s.accent));
    return MaterialApp.router(
      title: 'MINT BROWSER',
      debugShowCheckedModeBanner: false,
      theme: buildMintTheme(accent),
      darkTheme: buildMintTheme(accent),
      themeMode: ThemeMode.dark,
      routerConfig: appRouter,
    );
  }
}
