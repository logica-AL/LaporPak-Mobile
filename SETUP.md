# Menjalankan Lapor Pak Mobile

Proyek Flutter di-port dari repository web logica-AL/LaporPak pada commit 5cf983d. Database tidak dibuat ulang. Folder supabase/migrations memuat salinan skema sumber untuk referensi — jangan menjalankan ulang migrasi pada database yang sudah berisi data.

## Mac / Android Studio

1. Pasang Flutter stable (Dart >=3.5), Android Studio dan Android SDK. Untuk iOS, Xcode juga diperlukan.
2. Buka folder hasil ekstrak di terminal, jalankan:

   ```bash
   chmod +x setup.sh
   ./setup.sh
   flutter doctor
   flutter devices
   flutter run
   ```

   Tanpa konfigurasi Supabase, aplikasi berjalan dalam mode baca pratinjau. Setup membuat platform Android/iOS bila belum tersedia, menambahkan izin kamera, lokasi dan internet, lalu mengunduh paket.

## Pakai Supabase Lapor Pak yang sama

Salin konfigurasi publik dari proyek web LaporPak. Jangan gunakan service role atau secret key.

```bash
cp config/supabase.example.json config/supabase.json
```

Isi kedua nilai JSON dengan **VITE_SUPABASE_URL** dan **VITE_SUPABASE_PUBLISHABLE_KEY** yang sama dengan .env.local web. File config/supabase.json diabaikan Git.

```bash
flutter run --dart-define-from-file=config/supabase.json
flutter build apk --release --dart-define-from-file=config/supabase.json
```

APK hasil build berada di build/app/outputs/flutter-apk/app-release.apk. Jika konfirmasi email aktif, pengguna mengikuti tautan konfirmasi dari Supabase, lalu kembali ke aplikasi dan masuk ulang. Tidak ada kredensial live yang dimasukkan ke arsip.

## Verifikasi

```bash
flutter analyze
flutter test
```

Gunakan akun warga asli untuk uji pembuatan aduan, penggabungan laporan sekitar, perubahan kontribusi, dan profil; akun pemerintah untuk uji transisi status; akun admin berizin dengan MFA untuk moderasi. Gunakan laporan khusus pengujian dan jangan mengubah akun/laporan produksi untuk pengujian tanpa izin. Uji kamera dan GPS pada perangkat fisik.

## Lokasi file

- lib/main.dart: splash, navigasi, peta, aduan, kabar
- lib/report_pages.dart: jurnal, pemilihan lokasi, foto dan alur laporan
- lib/account_pages.dart: autentikasi, profil, kontribusi, petugas, keamanan dan admin
- lib/data.dart: kontrak API yang sama dengan aplikasi web
- lib/theme.dart: tema visual
- assets/: aset asli dan data contoh

## Uji visual berbasis tampilan web

Revisi UI mengacu pada source web commit 5cf983d. Jalankan:

```bash
flutter test test/visual_layout_test.dart
flutter test test/widget_test.dart
```

Untuk verifikasi pixel aktual, jalankan web dengan data contoh dan Flutter tanpa konfigurasi Supabase. Gunakan viewport konten 390 × 844 dan rasio piksel yang sama; keluarkan status bar sistem dan navigasi sistem dari perbandingan. Ambil screenshot dalam state yang sama (tab, filter, scroll, dan data); untuk map, tunggu tile selesai. Bandingkan dua screenshot berukuran sama dengan script berikut:

```bash
python3 -m pip install Pillow
python3 scripts/compare_screenshots.py web.png flutter.png
```

Script menghitung persentase pixel identik tanpa menyamakan dimensi secara paksa. Tidak ada angka kesamaan yang diklaim sebelum dua screenshot asli tersedia. Peta dan font rasterized dapat berbeda antara browser dan Flutter.
