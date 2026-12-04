# MINT BROWSER

Browser Android modern berbasis Flutter + Android WebView (via `flutter_inappwebview`),
dengan identitas mint, mode private, floating browser, session manager, dan ad blocker bawaan.

## Menjalankan

```bash
flutter pub get
flutter run            # debug di perangkat/emulator
flutter build apk --release   # APK production (debug signing secara bawaan; ganti dengan keystore sendiri untuk rilis Play Store)
```

Target: Android minSdk 24. Diuji secara statis dengan `flutter analyze` dan unit test `flutter test`.

## Arsitektur

```
lib/
  main.dart                 bootstrap (Hive init -> ProviderScope)
  app.dart                  MaterialApp.router + tema dinamis (aksen)
  core/
    theme/mint_theme.dart   design token MINT (warna brief, radius, motion/spring)
    router/app_router.dart  GoRouter
    utils/url_utils.dart    normalisasi URL aman (blokir skema berbahaya)
  data/
    db/hive_db.dart         Hive: history, bookmarks, sessions, downloads, allowlist, tab state
    models/models.dart      BrowserTabModel, Bookmark, HistoryEntry, BrowsingSession, DownloadItem
    repositories/           akses data per entitas
  services/
    settings_service.dart   Riverpod + SharedPreferences (homepage, engine, privasi, tampilan)
    adblock_service.dart    filter host/substring iklan & tracker via shouldInterceptRequest
    download_service.dart   Dio: progress, pause (partial file), resume (HTTP Range), cancel
  features/
    browser/                BrowserScreen (omnibox + saran + toolbar), multi-tab controller,
                            MintWebView (engine per tab), TabSwitcher, error page
    home/                   homepage: shortcut + terakhir dikunjungi
    bookmarks/ history/ downloads/ sessions/ settings/
android/.../MainActivity.kt bridge intent VIEW http/https -> Dart (channel sempit, divalidasi skema)
```

State management: Riverpod. Preferensi sederhana: SharedPreferences. Data kompleks: Hive.
`flutter_secure_storage` tersedia sebagai dependensi untuk data sensitif (saat ini tidak ada
kredensial yang disimpan MINT; storage aman disiapkan untuk fitur login/vault di masa depan).

## Fitur & batasan jujur

- **Multi-tab**: WebView tab aktif & latar disimpan dalam `IndexedStack` agar state halaman tidak
  hilang saat berpindah; tab yang ditutup langsung di-dispose. Tab normal ter-auto-save (debounce
  400 ms) dan dipulihkan saat aplikasi dibuka (tergantung pengaturan startup).
- **Private**: tab private memakai WebView `incognito`, tidak menulis history, dan tidak pernah
  di-persist ke disk. Menutup semua tab private menghapus sesinya dari memori.
- **Ad Blocker**: memblokir request jaringan ke domain iklan/tracker yang dikenal dan pola URL
  iklan umum, dengan counter dan daftar pengecualian per host. Batasan WebView: tidak ada
  cosmetic filtering (menyembunyikan elemen via CSS) dan tidak semua iklan first-party bisa diblokir.
- **Download**: progress, jeda (file parsial dipertahankan), lanjutkan via HTTP `Range`
  (server tanpa dukungan Range akan mengulang dari awal), batal, riwayat persisten, buka file.
  Unduhan disimpan di folder khusus aplikasi (scoped storage, tanpa izin di Android 10+).
- **Keamanan**: skema berbahaya (`javascript:`, `file:`, `data:`, `intent:`) ditolak dari omnibox;
  cleartext HTTP ditolak di level OS (`networkSecurityConfig`); error SSL **dibatalkan**, tidak
  pernah di-bypass; JavaScript bridge yang diekspos ke web hanya handler ping read-only.
- **Floating Browser**: WebView kedua yang nyata — bisa digeser, diubah ukuran, minimize ke
  bubble, maximize, dan ditutup, sementara browser utama tetap berjalan di belakangnya.
- **Session Manager**: simpan / ganti nama / hapus / pulihkan seluruh set tab + tab aktif.
  Auto-save sesi berjalan terus untuk tab normal (itulah mekanisme "Restore Session").

## Performa

Ditujukan untuk perangkat entry-level (mis. Vivo Y17s, RAM 6 GB): rebuild dibatasi via
`select`/provider terpisah (progress, canGoBack), history dibatasi 5.000 entri, tidak ada proses
latar belakang selain debounce simpan tab, dan animasi memakai kurva pegas berbasis GPU
(transform/opacity) tanpa animasi berat per frame.

## Build APK tanpa Flutter lokal (GitHub Actions)

Push folder ini ke repo GitHub (sebagai root repo), buka tab **Actions → Build APK → Run workflow**.
Hasil: artifact `mint-browser-apk` berisi `app-release.apk` (ditandatangani debug key; ganti keystore untuk Play Store).

## Floating Browser (di luar aplikasi)

Menu ⋮ → **Floating** membuka jendela browser native (`FloatingWindowService`, Kotlin) yang tampil
di atas aplikasi lain. Butuh izin "Tampil di atas aplikasi lain" (diminta otomatis saat pertama kali).
Jendela bisa digeser, di-resize (pojok kanan bawah), diminimalkan jadi bubble, dibuka di MINT (↗), atau
ditutup (✕ / tombol Tutup di notifikasi). Hanya http/https; SSL error dibatalkan.

## Catatan performa

- Ad blocker native (`contentBlockers`), tanpa round-trip Dart per request.
- Tab latar di-pause; maksimal 4 WebView hidup, sisanya dimuat ulang saat dibuka.
- Rebuild layar dipersempit (progress/URL tidak lagi membangun ulang seluruh layar).
- "Glass" memakai gradien translusen; blur nyata hanya di beranda/tab switcher (di atas WebView blur tidak bekerja dan mahal).
