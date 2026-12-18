# AI Agent

Setelah T01 terverifikasi dan interface katalog serta input/output AI disepakati, implementasikan bagian AI dari T03–T05. Miliki `apps/server/src/modules/ai/**` termasuk tes dan fixture modul. Backend memiliki route, auth, consent, media staging, Prisma dan write transaksi. Ajukan perubahan dependency melalui Backend dan tech lead.

- Gunakan katalog yang disuplai Backend. Terapkan interpretasi intent, validasi struktur dan ID, aturan ranking dan novelty, serta timeout dan fallback RULE dari Blueprint. Pertahankan batas eksplisit pengguna dan jangan mengarang fakta.
- Validasi kandidat recognition terhadap katalog aktif dan dukung hasil tanpa kandidat agar pengguna dapat memilih manual. Gunakan foto milik tim yang disetujui untuk uji nyata. Jaga lokasi dan gambar keluar dari log.
- Tunjukkan tes fixture untuk unknown ID, input ketat, timeout, fallback dan novelty. Setelah wiring Backend tersedia, jalankan pengujian integrasi dengan Gemini melalui konfigurasi yang disetujui dan catat hasilnya tanpa secret atau payload privat. Laporkan keterbatasan kuota atau kredensial jika muncul.
