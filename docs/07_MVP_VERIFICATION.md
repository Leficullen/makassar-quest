# Verifikasi MVP Makassar Quest

Branch integrasi `feat/makassar-quest-mvp` berangkat dari `dev` dan menggabungkan worktree Backend, AI, serta Flutter. OpenAPI produk v2.1 mencakup 29 operasi termasuk proxy foto privat. Kontrak scaffold tetap tersedia lewat `/docs`.

## Hasil lokal

| Bagian | Hasil |
| --- | --- |
| Backend dan database | Typecheck, build, verifikasi OpenAPI scaffold, dua migrasi Prisma, dua kali seed, serta 13 tes Node lulus pada PostgreSQL sementara. |
| Discovery dan recognition | Tiga tes modul AI lulus. Katalog, preferensi, batas durasi/anggaran, fallback RULE, validasi kandidat dan manual confirmation diuji. Foto normalisasi disimpan privat di demo lokal. |
| Passport, visit, dan reward | Dua foto menghasilkan dua kenangan dan satu stamp. Claim sebelum check-in ditolak. Kode salah, salah pengalaman, dan kode kedaluwarsa ditolak. Dua check-in sah tersimpan sebagai satu visit. |
| Voucher dan merchant | Dua wisatawan bersaing untuk satu kuota. Tepat satu mendapat voucher. Retry claim mengembalikan voucher yang sama. Validasi merchant bersifat read-only dan dibatasi merchant pemilik. Dua permintaan redeem serentak menghasilkan satu penukaran dan status wisatawan berubah menjadi REDEEMED. |
| Android API 36 | Flutter analyze bersih, dua tes unit/widget dan empat tes emulator lulus. Skenario Coto menjalankan foto → paspor → reward terkunci → check-in → claim → redeem → riwayat wisatawan. Photo Picker memakai fixture sintetis di tes. Upload, konfirmasi, dan transaksi memakai backend nyata. APK debug berhasil dibangun untuk API emulator lokal. |
| Docker | Image server berhasil dibangun. Container menjawab liveness 200, readiness 503 dengan URL database yang sengaja tidak terjangkau, dan Sharp menghasilkan JPEG di runtime Linux. |

## Ulangi demo lokal

```sh
bash scripts/verify-mvp.sh
bash scripts/verify-mvp.sh --android emulator-5554
```

Skrip menyediakan PostgreSQL sementara dan data sintetis. Mode backend menyetel kuota kampanye Coto ke satu untuk menguji persaingan. Mode Android memakai kuota fixture biasa. Sesuaikan ID emulator dengan hasil `flutter devices`.

Untuk latihan manual, gunakan [petunjuk seed](05_DEMO_SEED.md) dan ikuti alur Coto. Buka katalog sebagai tamu, masuk sebagai wisatawan, konfirmasi foto dan periksa paspor. Lihat voucher Pisang Ijo yang masih terkunci. Masukkan kode check-in Coto, klaim voucher, lalu gunakan kode voucher di akun merchant. Buka riwayat voucher wisatawan setelah penukaran.

## Menuju code freeze

1. Pasang kredensial demo Gemini, Cloudinary, Google OAuth, dan Maps di luar Git. Jalankan satu rekomendasi dan satu recognition Gemini dengan foto yang disetujui tim. Periksa akses foto Cloudinary sebagai pemilik dan sebagai akun lain.
2. Ulangi skenario di Android fisik dengan kamera, Photo Picker, QR, izin lokasi, jaringan demo, OAuth, dan Maps. Cocokkan layar dengan Figma bersama Nadhira, termasuk varian check-in dan consent.
3. Siapkan APK bertarget URL HTTPS demo setelah target dan deployment disetujui. Lakukan UAT dan latihan pitch bersama Iin, lalu cek daftar artefak, bukti penggunaan tooling, dan tenggat pada rundown panitia.
