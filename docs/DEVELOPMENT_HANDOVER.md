# Development handover

Makassar Quest adalah aplikasi Flutter Android-first (`apps/native`) dengan Express (`apps/server`), Prisma/PostgreSQL (`packages/db`), Better Auth (`packages/auth`) dan kontrak produk (`docs/openapi.json`). R2 menyimpan foto baru secara privat; Cloudinary dipertahankan untuk foto lama. Gemini menafsirkan intent dan memberi kandidat foto, sementara backend memvalidasi dan meranking katalog. Google Maps digunakan untuk peta Android.

## Memulai

Ikuti [README](../README.md) untuk Bun, PostgreSQL, migrasi, server dan tes, serta [README Flutter](../apps/native/README.md) untuk SDK dan build. Variabel server dijelaskan di `apps/server/.env.example`; rahasia harus berada di luar Git. `GOOGLE_MAPS_API_KEY` tersedia pada environment build Android dan `GOOGLE_MAPS_ENABLED=true` diberikan sebagai dart-define. Flutter web menggunakan `GOOGLE_MAPS_WEB_API_KEY`; untuk Pages atur repository variable dengan nama yang sama dan batasi key pada domain Pages serta Maps JavaScript API. R2 memerlukan endpoint, bucket, access key ID dan secret; `GEMINI_API_KEY` untuk AI; `GOOGLE_CLIENT_ID` dan `GOOGLE_CLIENT_SECRET` untuk provider OAuth server. Set `DEPLOYMENT_ENVIRONMENT=staging` hanya pada deployment staging yang memang diizinkan menampilkan sample offer.

Untuk seed regresi gunakan prosedur seed sintetis yang ada. Untuk dataset riset dan overlay contoh gunakan [panduan integrasi](DATASET_INTEGRATION.md). Dua importer hanya mengizinkan database lokal terisolasi. Revisi branch saat ini belum secara otomatis di-deploy atau diimpor.

## Status dan penyelesaian

Katalog riset, provenance, importer lokal, pemisahan sample offer, guard check-in dan tampilan data kosong tersedia dalam perubahan ini. Reward yang masih aktif hanya contoh, bukan kerja sama bisnis. Aturan akun, foto privat dan transaksi yang sudah ada dipertahankan. Lihat [batasan](KNOWN_ISSUES.md) dan [laporan verifikasi](VERIFICATION_REPORT.md) sebelum pengujian perangkat atau deployment. Field verification, izin sumber/gambar, pagination untuk katalog yang lebih besar, verifikasi lapangan navigasi dan pengujian seluruh skenario masih diperlukan.

## Deployment

Workflow `deploy-api-main.yml` membangun image Docker dan menjalankan migrasi saat perubahan yang relevan digabung ke `main`. Workflow `deploy-web-staging.yml` menerbitkan Flutter web saat perubahan yang relevan masuk ke `staging`. Masing-masing menggunakan konfigurasi dan secret lingkungan yang dikelola terpisah. Import dataset tidak berjalan otomatis sebagai bagian deployment. Periksa target, secret, akses staging, backup dan dampak migrasi; deployment dan perubahan database bersama memerlukan persetujuan. Jangan menempatkan sample offer di production.

Navigasi web memakai Maps JavaScript Routes library dan memerlukan Routes API diaktifkan serta diizinkan pada key web. Navigasi adalah rute awal dengan posisi bergerak, tanpa rerouting otomatis atau instruksi suara; titik riset tetap perkiraan.
