# Status validasi revisi UI v2

Sumber desain: logica-AL/LaporPak, commit 5cf983d; ukuran referensi 390 × 844 logical pixels.

## Sudah direvisi berdasarkan kode sumber web

- Header Peta dan masthead Aduan/Kabar: ikon SVG asli, ukuran judul responsif, tombol navigasi lintas tab.
- Peta: tinggi 43% viewport (clamp 255–540), titik berwarna di dalam lingkaran marun, fitBounds, zoom, recenter, selected report sheet, dan indeks lima laporan.
- Status ringkas Menunggu / Proses / Selesai, filter kategori dan status, tombol reset, CTA Tambah laporan.
- Aduan: featured card kiri teks/kanan foto, daftar berikutnya kompak, filter dan urutan, pagination delapan.
- Kabar: featured card vertikal, label entri, pengelompokan tanggal dan pagination.
- Bottom nav: warna #451523 untuk halaman publik, gaya datar untuk akun dan halaman lain.
- Saya: panel marun dengan ilustrasi koordinat, kartu aksi akun berkelompok, tombol masuk seperti web.
- Keluar: logo asli, latar radial, thumb swipe dengan ikon asli dan alternatif tap-confirm.
- Jurnal: panel ringkasan, chip kode, progress strip, timeline foto, tombol update dan aksi petugas.
- Formulir: label di atas field, pemilihan lokasi dan koordinat, foto wajib/preview/hapus foto, kandidat laporan serupa, judul dan tombol sesuai aksi. Kamera/galeri dan GPS tetap native.
- Profil dan dashboard: susunan foto/nama/email, kartu laporan petugas, filter kategori/status serta pengurutan.
- Tema bersama diterapkan pada kontribusi, keamanan, admin, login/register dan FAQ.
- 22 vektor ikon AppIcon asli dipindahkan dari web tanpa mengubah path.

## Validasi yang benar-benar dilakukan

- Seluruh 9 berkas Dart (6 source dan 3 test) diperiksa menggunakan parser tree-sitter; validasi ini mencakup sintaks, bukan analisis tipe atau eksekusi aplikasi.
- Seluruh 12 nama RPC cocok dengan definisi migrasi.
- Tujuh migrasi SQL, logo WebP, splash MP4 identik byte-per-byte dengan sumber web.
- Data contoh 3 laporan dan 9 entri diambil dari web.
- Test layout untuk viewport 390 × 844, test navigasi, dan alat pembanding screenshot aktual disediakan untuk dijalankan di perangkat pengembangan.

## Belum terverifikasi

Flutter SDK belum tersedia penuh di lingkungan kerja. Flutter analyzer, widget tests, build APK/iOS, kamera/GPS, koneksi Supabase aktual, dan perbandingan screenshot asli belum dijalankan. Ini merupakan port native Flutter yang mendekatkan layout sesuai sumber, bukan klaim pixel-perfect. Beberapa perbedaan platform, kontrol, spacing, dan alur form/modal masih mungkin ada. UAT sebelum produksi diperlukan.
