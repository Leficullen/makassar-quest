# Rencana eksekusi dan Hacking Day

Alfi mengizinkan development dimulai sebelum Hacking Day. Target masuk Hacking Day dengan alur utama Android yang sudah dapat diuji. Alfi memimpin integrasi, Iin menangani scope, UAT dan submission, Nadhira menangani desain dan QA. Waktu code freeze serta deliverable mengikuti rundown panitia.

## Sebelum Hacking Day

| ID | Dependensi | Pekerjaan | Syarat selesai |
| --- | --- | --- | --- |
| T00 | Persetujuan Alfi | Rekonsiliasi scaffold, Blueprint, kontrak Bearer dan pembagian ownership | Kontrak dan rencana tersedia di repo |
| T01 | T00 | Fondasi Express, env, PostgreSQL, Prisma, seed dan koneksi Flutter | Server start, migrasi dan seed di DB terisolasi, health 200/503, Android memanggil API, hasil analisis dan tes dicatat |
| T02 | T01 | Auth dan otorisasi, guest, role, secure storage, Google dan preferensi | Login, `me`, logout dan revokasi diuji, guest ditolak pada rute privat, merchant lintas scope ditolak |
| T03 | T01, T02 untuk personalisasi | Katalog, kategori, detail, map/list fallback dan Gemini discovery | Discovery bersumber dari katalog dan menghasilkan fallback RULE saat Gemini gagal |
| T04 | T02, kontrak katalog T03 | Capture, Gemini recognition, koreksi manual, Cloudinary privat, memory dan passport | Konfirmasi idempoten, dua memory untuk foto berulang, satu stamp, tanpa verified visit |
| T05 | T03, T04 | Next discovery dan detail passport | Histori memengaruhi ranking dan pengguna dapat melewati rekomendasi |
| T06 | T02, kontrak katalog T03 | Check-in QR/manual dan verified visit | Kode salah, kedaluwarsa, atau salah pengalaman ditolak dan replay valid tanpa duplikasi |
| T07 | T06 | Reward, claim, kuota dan voucher | Eligibility memakai seluruh visit yang disyaratkan, competing claim menjaga kuota, retry aman |
| T08 | T07 | Merchant validate, redeem, ringkasan dan histori | Validasi read-only, satu redemption, merchant lain ditolak, status tourist terbarui |

Setelah T01 lulus, tech lead menyiapkan worktree Backend, AI, dan Flutter dari commit fondasi yang sama. AI dan Flutter dapat mulai dengan fixture yang mengikuti kontrak. Bukti integrasi AI membutuhkan katalog asli dan uji Gemini. Bukti integrasi Flutter membutuhkan endpoint nyata. Pendefinisian antarmuka, prioritas dan ownership ada di [AGENTS.md](../AGENTS.md) serta [prompt agent](../prompts/README.md).

T01 terverifikasi pada 17 Desember 2026, termasuk [build dan smoke test emulator Android API 36](../apps/native/README.md#hasil-verifikasi-android-t01).

Untuk bagian auth T02, branch `feat/makassar-quest-backend` dan `feat/makassar-quest-flutter` sudah diuji bersama pada Android API 36. Login email wisatawan dan merchant demo, pemulihan sesi, logout, serta penolakan akun wisatawan pada form merchant lulus. Login Google nyata menunggu konfigurasi OAuth. Preferensi tetap di luar sesi kerja auth ini.

Integrasi lokal T02–T08 dan skenario Coto sudah diuji pada emulator Android API 36 dan PostgreSQL sementara. [Laporan verifikasi MVP](07_MVP_VERIFICATION.md) memuat hasil dan langkah menuju code freeze.

Iin menyiapkan skrip acceptance, pitch dan checklist panitia. Nadhira menyiapkan aset yang disetujui, variasi check-in, form login, consent dan label SIMULASI. Alfi memastikan perangkat Android, konfigurasi OAuth yang disetujui, jaringan demo, foto milik tim dengan persetujuan, dan bukti penggunaan Antigravity sesuai ketentuan.

## Hacking Day

| ID | Dependensi | Pekerjaan | Syarat selesai |
| --- | --- | --- | --- |
| T09 | T03–T08 | Integrasikan golden path di Android, review Figma dan perbaiki P0 | Bukti alur tourist dan merchant pada build yang sama |
| T10 | T09 | Jalankan QA kasus negatif B01–B20, uji konkurensi DB, Flutter analyze/test/build dan smoke test perangkat | Hasil aktual tersedia dan blocker P0 ditangani atau dicatat |
| T11 | T10 | Bekukan fitur, siapkan APK, README, OpenAPI, dokumentasi penggunaan alat, deck dan latihan demo | Cara menjalankan dapat diulang, demo stabil dan deck sesuai build |
| T12 | T11 | Code freeze dan submission sebelum tenggat | Iin memverifikasi tautan Git, deck, APK atau URL sesuai ketentuan |

Uji alur Coto dari discovery hingga redemption lintas akun, termasuk konfirmasi bahwa stamp tidak memberi eligibility sebelum check-in. Verifikasi integrasi Gemini nyata minimal sekali untuk fitur inti dan simpan bukti tanpa rahasia atau data pribadi. Tampilkan indikator jika data cache sudah usang atau fallback aktif. Catat fitur yang belum berfungsi dalam laporan demo.

Jika waktu terbatas, hentikan P1 dahulu. Lindungi alur Gemini, memory dan stamp, check-in tervalidasi, satu kampanye, claim atomik, dan redemption satu kali. Gunakan input kode manual, daftar sebagai fallback map, serta email login jika Google terblokir dan catat keterbatasannya. Sisakan waktu untuk perangkat Android, tes integrasi, reproduksi demo dan submission. Deployment eksternal dan rekaman cadangan mengikuti persetujuan serta aturan panitia.

Saat handoff, catat commit, file, perintah dan hasil, blocker, serta langkah berikutnya. Status yang dipakai adalah TODO, IN PROGRESS, BLOCKED, IMPLEMENTED–UNVERIFIED, dan VERIFIED.
