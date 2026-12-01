# Glass Launcher

Launcher Android bergaya iPhone, ditulis dengan Kotlin + Jetpack Compose.

## Fitur (tahap 1)
- Halaman home yang digeser, 4 kolom, jumlah baris menyesuaikan layar
- Dock 4 aplikasi (default: telepon, pesan, browser, kamera)
- Ikon squircle dengan efek tekan membal
- **Animasi buka aplikasi**: ikon zoom ke layar penuh (`makeScaleUpAnimation`) + layar home membesar dan memudar
- **Animasi kembali**: layar home mengecil dari besar ke normal (zoom out)
- Pencarian: geser ke bawah di home atau ketuk "Cari" (kosong = daftar semua aplikasi)
- Tekan lama ikon: sematkan/lepas dari dock, info aplikasi, copot pemasangan
- Tekan lama area kosong: ganti tema
- 3 tema: **Gelap**, **Liquid Glass**, **Liquid Glass Gelap**
- Daftar aplikasi otomatis diperbarui saat ada yang dipasang atau dicopot

## Cara build
1. Buka folder ini di **Android Studio** (Ladybug 2024.2 atau lebih baru), tunggu Gradle sync.
2. Hubungkan HP (USB debugging aktif) lalu klik **Run**.
3. Tekan tombol Home, pilih **Glass Launcher** sebagai aplikasi home, lalu "Selalu".

Catatan: file `gradlew` dan `gradle-wrapper.jar` tidak disertakan. Android Studio akan mengunduh
Gradle 8.9 otomatis dari `gradle/wrapper/gradle-wrapper.properties`.

## Struktur kode
| File | Isi |
|---|---|
| `MainActivity.kt` | Activity HOME, peluncur dengan animasi zoom, pemantau instal/copot |
| `LauncherViewModel.kt` | Memuat aplikasi + ikon, dock, tema tersimpan |
| `Theme.kt` | Palet 3 tema, modifier `glass()`, wallpaper |
| `LauncherScreen.kt` | Home, pager, dock, ikon, state animasi zoom |
| `Overlays.kt` | Pencarian, menu tekan lama, pemilih tema |

## Belum ada (tahap berikutnya)
- Mode edit (ikon bergoyang) dan pindah/atur ulang ikon
- Folder dan App Library
- Widget
- Blur latar asli di belakang panel kaca (sekarang panel kaca memakai gradasi tembus pandang +
  garis tepi terang; blur penuh hanya diterapkan pada latar saat overlay terbuka, Android 12+)
