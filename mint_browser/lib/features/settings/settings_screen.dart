import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/mint_theme.dart';
import '../../data/repositories/repositories.dart';
import '../../services/adblock_service.dart';
import '../../services/settings_service.dart';
import '../browser/browser_controller.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider);
    final set = ref.read(settingsProvider.notifier);
    final adblock = ref.read(adBlockServiceProvider);
    final blocked = ref.watch(blockedCountProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Pengaturan')),
      body: ListView(children: [
        const _H('Umum'),
        ListTile(
          leading: const Icon(Icons.home_rounded), title: const Text('Homepage'),
          subtitle: Text(s.homepage.isEmpty ? 'Halaman utama MINT (bawaan)' : s.homepage),
          onTap: () => _editText(context, 'Homepage URL', s.homepage,
              (v) => set.update((x) => x.copyWith(homepage: v))),
        ),
        ListTile(
          leading: const Icon(Icons.search_rounded), title: const Text('Mesin pencari bawaan'),
          subtitle: Text(s.searchEngineName),
          onTap: () => showDialog(context: context, builder: (ctx) => SimpleDialog(
                title: const Text('Mesin pencari'),
                children: searchEngines.map((e) => ListTile(
                      title: Text(e.name),
                      trailing: e.name == s.searchEngineName ? const Icon(Icons.check_rounded, color: MintColors.mint) : null,
                      onTap: () { set.update((x) => x.copyWith(searchEngineName: e.name)); Navigator.pop(ctx); },
                    )).toList(),
              )),
        ),
        ListTile(
          leading: const Icon(Icons.rocket_launch_rounded), title: const Text('Saat aplikasi dibuka'),
          subtitle: Text({'lastSession': 'Pulihkan sesi terakhir', 'homepage': 'Buka homepage', 'blank': 'Tab baru kosong'}[s.startup] ?? 'Pulihkan sesi terakhir'),
          onTap: () => showDialog(context: context, builder: (ctx) => SimpleDialog(
                title: const Text('Perilaku startup'),
                children: {
                  'lastSession': 'Pulihkan sesi terakhir',
                  'homepage': 'Buka homepage',
                  'blank': 'Tab baru kosong',
                }.entries.map((e) => ListTile(title: Text(e.value),
                    onTap: () { set.update((x) => x.copyWith(startup: e.key)); Navigator.pop(ctx); })).toList(),
              )),
        ),
        ListTile(
          leading: const Icon(Icons.language_rounded), title: const Text('Bahasa aplikasi'),
          subtitle: Text(s.language == 'id' ? 'Bahasa Indonesia' : 'English'),
          onTap: () => set.update((x) => x.copyWith(language: x.language == 'id' ? 'en' : 'id')),
        ),
        const _H('Privasi & Keamanan'),
        SwitchListTile(
          secondary: const Icon(Icons.shield_rounded),
          title: const Text('Ad Blocker'),
          subtitle: Text('Request yang diblokir sesi ini: $blocked'),
          value: s.adBlockEnabled,
          onChanged: (v) => set.update((x) => x.copyWith(adBlockEnabled: v)),
        ),
        ListTile(
          leading: const Icon(Icons.block_rounded), title: const Text('Pengecualian Ad Blocker'),
          subtitle: Text(adblock.allowlist.isEmpty ? 'Tidak ada situs dikecualikan' : adblock.allowlist.join(', ')),
          onTap: () => _editText(context, 'Host yang dikecualikan (mis. example.com)', '',
              (v) async { if (v.isNotEmpty) await adblock.setAllowed(v.trim(), true); }),
        ),
        SwitchListTile(
          secondary: const Icon(Icons.cookie_rounded), title: const Text('Cookie'),
          subtitle: const Text('Matikan untuk menolak cookie pihak ketiga & pertama'),
          value: s.cookiesEnabled, onChanged: (v) => set.update((x) => x.copyWith(cookiesEnabled: v)),
        ),
        SwitchListTile(
          secondary: const Icon(Icons.code_rounded), title: const Text('JavaScript'),
          value: s.javaScriptEnabled, onChanged: (v) => set.update((x) => x.copyWith(javaScriptEnabled: v)),
        ),
        ListTile(
          leading: const Icon(Icons.lock_rounded, color: MintColors.privateAccent),
          title: const Text('Mode Private'),
          subtitle: const Text('Buka tab private (tanpa riwayat & cookie permanen)'),
          onTap: () {
            ref.read(browserControllerProvider.notifier).setPrivateMode(true);
            Navigator.of(context).popUntil((r) => r.isFirst);
          },
        ),
        ListTile(
          leading: const Icon(Icons.delete_sweep_rounded, color: MintColors.danger),
          title: const Text('Hapus data penjelajahan'),
          subtitle: const Text('Riwayat, cookie, cache, dan sesi tab'),
          onTap: () async {
            final ok = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
                  title: const Text('Hapus semua data?'),
                  content: const Text('Riwayat, cookie, dan cache akan dihapus permanen.'),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
                    FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Hapus')),
                  ],
                ));
            if (ok == true) {
              await HistoryRepository().clearAll();
              await CookieManager.instance().deleteAllCookies();
              await InAppWebViewController.clearAllCache();
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Data penjelajahan dihapus')));
              }
            }
          },
        ),
        const _H('Tampilan'),
        SwitchListTile(
          secondary: const Icon(Icons.vertical_align_bottom_rounded),
          title: const Text('Toolbar di bawah'), value: s.toolbarAtBottom,
          onChanged: (v) => set.update((x) => x.copyWith(toolbarAtBottom: v)),
        ),
        SwitchListTile(
          secondary: const Icon(Icons.animation_rounded),
          title: const Text('Animasi halus'), subtitle: const Text('Transisi pegas & micro-interaction'),
          value: s.animationsEnabled, onChanged: (v) => set.update((x) => x.copyWith(animationsEnabled: v)),
        ),
        ListTile(
          leading: const Icon(Icons.palette_rounded), title: const Text('Warna aksen'),
          subtitle: const Text('Identitas MINT adalah mint; aksen lain tersedia'),
          trailing: Row(mainAxisSize: MainAxisSize.min, children: [
            for (final c in const [Color(0xFF55DDC0), Color(0xFF7ED957), Color(0xFFFFB454), Color(0xFFFF6B9D), Color(0xFF4CC9F0)])
              GestureDetector(
                onTap: () => set.update((x) => x.copyWith(accent: c)),
                child: Container(width: 26, height: 26, margin: const EdgeInsets.only(left: 6),
                    decoration: BoxDecoration(color: c, shape: BoxShape.circle,
                        border: Border.all(color: s.accent == c ? Colors.white : Colors.transparent, width: 2))),
              ),
          ]),
        ),
        const _H('Unduhan'),
        ListTile(
          leading: const Icon(Icons.folder_rounded), title: const Text('Lokasi unduhan'),
          subtitle: Text('Folder aplikasi: ${s.downloadDirLabel} (scoped storage Android)'),
        ),
        const _H('Tentang'),
        const ListTile(
          leading: Icon(Icons.info_rounded), title: Text('MINT BROWSER'),
          subtitle: Text('Versi 1.0.0 • Dibangun dengan Flutter & Android WebView'),
        ),
        ListTile(
          leading: const Icon(Icons.person_rounded), title: const Text('Pengembang'),
          subtitle: const Text('MINT Labs — untuk White'),
          onTap: () {},
        ),
        ListTile(
          leading: const Icon(Icons.policy_rounded), title: const Text('Kebijakan privasi'),
          onTap: () => showDialog(context: context, builder: (ctx) => const AlertDialog(
                title: Text('Kebijakan privasi'),
                content: Text('MINT tidak mengirim riwayat, bookmark, atau data browsing ke server mana pun. '
                    'Semua data tersimpan lokal di perangkat. Mode Private tidak menulis riwayat/cookie ke penyimpanan permanen. '
                    'Saran pencarian dikirim ke DuckDuckGo Autocomplete hanya saat kamu mengetik di address bar.'),
              )),
        ),
        ListTile(
          leading: const Icon(Icons.article_rounded), title: const Text('Lisensi open source'),
          onTap: () => showLicensePage(context: context, applicationName: 'MINT BROWSER', applicationVersion: '1.0.0'),
        ),
        const SizedBox(height: 24),
      ]),
    );
  }

  void _editText(BuildContext context, String label, String initial, void Function(String) onSave) {
    final c = TextEditingController(text: initial);
    showDialog(context: context, builder: (ctx) => AlertDialog(
          title: Text(label),
          content: TextField(controller: c, decoration: InputDecoration(labelText: label)),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Batal')),
            FilledButton(onPressed: () { onSave(c.text.trim()); Navigator.pop(ctx); }, child: const Text('Simpan')),
          ],
        ));
  }
}

class _H extends StatelessWidget {
  final String t;
  const _H(this.t);
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 6),
        child: Text(t, style: const TextStyle(color: MintColors.mint, fontWeight: FontWeight.w700, fontSize: 13)),
      );
}
