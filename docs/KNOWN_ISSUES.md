# Batasan yang diketahui

- 31 listing adalah hasil riset sumber publik, bukan verifikasi lapangan; 17 memiliki titik perkiraan dan 14 tidak memiliki titik. Lima harga adalah perkiraan, bukan harga resmi. Izin foto dan ketentuan sumber perlu ditinjau sebelum rilis.
- Navigasi ke listing nyata belum disediakan karena titik belum diverifikasi untuk tujuan navigasi. Pulau diberi keterangan penyeberangan; jarak tidak menghitung perjalanan.
- Importer hanya mengizinkan database lokal terisolasi. Belum tersedia prosedur importer ke database staging bersama atau production.
- Batas API katalog 50 item belum berupa pagination; katalog lebih besar membutuhkan pagination di API dan semua konsumen Flutter.
- Overlay merchant/campaign merupakan fixture lokal; nama fiktif belum diperiksa benturan merek. Sample offer pada runtime production hanya aktif bila environment secara eksplisit ditandai staging, tetapi akses staging tetap perlu dibatasi secara terpisah.
- Real listing belum bisa melakukan merchant-verified check-in dan tidak memiliki campaign resmi. Foto/stamp bukan bukti kunjungan.
- Integrasi Maps, Gemini, Google OAuth, R2 dan alur dataset pada perangkat Android serta lingkungan terpasang belum diuji ulang dalam pekerjaan ini. Skenario evaluasi dataset belum seluruhnya dijalankan.
- Tidak ada migrasi atau impor pada database bersama dalam perubahan ini.
