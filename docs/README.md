# Makassar Quest Technical Blueprint

Blueprint v1 direkonsiliasi pada 17 Desember 2026 dengan scaffold Better Fullstack 2.8.1. Target MVP adalah Android. Alfi menyetujui development sebelum Hacking Day dan sesi Better Auth dengan Bearer token. Hacking Day difokuskan pada penyempurnaan produk, pengujian, demo dan submission.

1. [Database dan ERD](01_DATABASE_ERD.md)
2. [Kontrak REST](02_API_CONTRACT.md) dan [OpenAPI produk](openapi.json)
3. [Aturan bisnis](03_BUSINESS_LOGIC.md)
4. [Pemetaan UI dan API](04_UI_API_MAPPING.md)
5. [Aturan demo seed](05_DEMO_SEED.md) dan [fixture sintetis](demo.seed.json)
6. [Rencana eksekusi dan Hacking Day](06_HACKING_DAY_TASKS.md)
7. [Laporan verifikasi MVP](07_MVP_VERIFICATION.md)
8. [Integrasi dataset riset](DATASET_INTEGRATION.md) dan [handover](DEVELOPMENT_HANDOVER.md)

## Pemetaan implementasi

- Express di `apps/server` memiliki route, middleware, penyimpanan privat R2/Cloudinary, dan integrasi Gemini. Flutter di `apps/native` memiliki transport HTTP, sesi lokal, UI dan Google Maps.
- Model dan migrasi berada di `packages/db/prisma`. Better Auth tetap di `packages/auth` dengan adapter Prisma yang tersedia. Konfigurasi server bersama ada di `packages/env`.
- `docs/openapi.json` mendefinisikan kontrak produk `/api/v1`. `packages/api/src/openapi.json` berisi kontrak scaffold. `docs/demo.seed.json` adalah input importer di `packages/db`.
- Ikuti [kepemilikan dan batas file](../AGENTS.md) serta [handoff agent](../prompts/README.md). Saat mengimplementasikan layar, cocokkan dengan node Figma dari pemetaan UI dan minta persetujuan desain untuk variasi tanpa frame.

## Keputusan MVP

- Guest dapat menjelajah tanpa akun. Pengguna terdaftar mendapat role TOURIST. DEMO_MERCHANT diprovisikan melalui seed, dengan scope merchant dari server.
- Sesi PostgreSQL Better Auth dikirim sebagai Bearer. OpenAPI v2 mencatat perubahan payload sesi, logout, dan penghapusan refresh endpoint.
- Stamp berasal dari konfirmasi foto. Verified visit berasal dari kode check-in simulasi yang divalidasi di server. Hanya verified visit yang dihitung untuk eligibility reward.
- Dataset regresi dan merchant contoh bersifat sintetis. Katalog riset nyata disimpan terpisah dengan metadata sumber, tanpa klaim kemitraan atau verifikasi lapangan. Kampanye, kode dan voucher contoh wajib dilabeli SIMULASI dan tidak berlaku di bisnis nyata.
- Express modular monolith, Prisma dan Zod. Riverpod, Dio dan GoRouter tetap kandidat untuk Flutter. PWA, fitur iOS dan merchant produksi di luar cakupan MVP.
- Deployment eksternal memerlukan konfirmasi. Catat penggunaan boilerplate dan alat pengembangan secara faktual serta ikuti ketentuan submission panitia, termasuk teknologi Google dan Antigravity.

## Referensi

- [PRD](https://docs.google.com/document/d/1a2K96xvdhXzAzHnXzU2lBbp2Zrl2-Cd9uJnQWMB-ZPs/edit)
- [Figma Hi-Fi](https://www.figma.com/design/94AQiEukJqcfERVpgIaNyY/Makassar-Quest?node-id=83-2)
- [Makassar Hackathon 2026](https://hackathon.makassarkota.go.id/)
- Panduan Makassar Hackathon 2026, bagian 5, 8, dan 9, serta proposal final Makassar Quest. Data survei dalam materi proposal tetap di luar fixture.
