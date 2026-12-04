import 'package:flutter/material.dart';
import '../../../core/theme/mint_theme.dart';
import '../browser_controller.dart';

class MintErrorPage extends StatelessWidget {
  final WebErrorInfo error;
  final VoidCallback onRetry;
  final VoidCallback onBack;
  const MintErrorPage({super.key, required this.error, required this.onRetry, required this.onBack});

  @override
  Widget build(BuildContext context) {
    return Container(
      color: MintColors.background,
      padding: const EdgeInsets.all(28),
      child: Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: 72, height: 72,
            decoration: BoxDecoration(color: MintColors.danger.withOpacity(0.12), borderRadius: BorderRadius.circular(22)),
            child: const Icon(Icons.cloud_off_rounded, size: 36, color: MintColors.danger),
          ),
          const SizedBox(height: 18),
          Text(error.title, style: Theme.of(context).textTheme.titleLarge, textAlign: TextAlign.center),
          const SizedBox(height: 8),
          Text(error.message, style: const TextStyle(color: MintColors.textSecondary), textAlign: TextAlign.center),
          const SizedBox(height: 24),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            OutlinedButton.icon(onPressed: onBack, icon: const Icon(Icons.arrow_back_rounded), label: const Text('Kembali')),
            const SizedBox(width: 12),
            FilledButton.icon(onPressed: onRetry, icon: const Icon(Icons.refresh_rounded), label: const Text('Coba lagi')),
          ]),
        ]),
      ),
    );
  }
}
