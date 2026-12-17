# Makassar Quest

Aplikasi Android-first untuk eksplorasi wisata Makassar, pengumpulan stamp dan reward simulasi. Monorepo ini memakai [Better Fullstack](https://github.com/Marve10s/Better-Fullstack) sebagai scaffold.

| Path | Tanggung jawab |
| --- | --- |
| `apps/server` | Express dan TypeScript, route, middleware, integrasi layanan |
| `apps/native` | Flutter dan Dart, aplikasi Android-first |
| `packages/db` | PostgreSQL, Prisma, skema, migrasi dan seed |
| `packages/auth` | Better Auth dan adapter Prisma |
| `packages/api` | Helper OpenAPI dan kontrak bawaan scaffold |
| `packages/env`, `packages/config` | Validasi env dan konfigurasi TypeScript bersama |

## Blueprint dan handoff

Mulai dari [Technical Blueprint](docs/README.md), [OpenAPI produk](docs/openapi.json), [rencana eksekusi](docs/06_HACKING_DAY_TASKS.md), dan [aturan kepemilikan](AGENTS.md). Per 17 Desember 2026, tim memulai development sebelum Hacking Day dan memakai Hacking Day untuk integrasi akhir, perbaikan, pengujian, demo dan submission.

## Menjalankan scaffold

Siapkan Bun, Node, Flutter SDK, Android SDK atau perangkat Android, dan PostgreSQL. Untuk membuat Prisma Client saat instalasi, sediakan `DATABASE_URL` melalui environment atau `apps/server/.env` lokal sebelum menjalankan `bun install --frozen-lockfile`. Konfigurasi Express saat ini membaca `DATABASE_URL`, `BETTER_AUTH_SECRET`, `BETTER_AUTH_URL`, dan `CORS_ORIGIN`. Simpan nilai lokal di file yang diabaikan Git.

Setelah dependensi dan env siap, jalankan Express melalui `cd apps/server && bun src/index.ts`. Scaffold memakai port `3000`, dengan `GET /health` untuk liveness. Skrip root `dev:server` masih menunggu perbaikan task `dev` pada paket server. Untuk Flutter, jalankan `flutter pub get` dan `flutter run` dari `apps/native`. Host Android/iOS sudah tersedia.

`bun run --filter @makassar-quest/api openapi:verify` memeriksa konsistensi dokumen scaffold. Spesifikasi produk di `docs/openapi.json` mendefinisikan target `/api/v1`. Status dan bukti runtime akan dicatat pada tahap verifikasi fondasi.
