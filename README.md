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

## Menjalankan fondasi lokal

Siapkan Bun, Node, PostgreSQL dan Flutter. Gunakan Android SDK untuk build APK dan emulator Android, atau Xcode untuk smoke test simulator iOS.

1. Salin `apps/server/.env.example` ke `apps/server/.env` dan isi `DATABASE_URL` untuk database `makassar_quest_dev` serta `BETTER_AUTH_SECRET` yang dibuat lokal. File berisi nilai rahasia diabaikan Git. Untuk Docker Compose, atur `POSTGRES_PASSWORD` di environment atau file env lokal dan gunakan `docker compose up -d db`. PostgreSQL Compose hanya dipublikasikan pada loopback, port host default 55432.
2. Jalankan `bun install --frozen-lockfile` dan `bun run db:generate`. Ekspor `DATABASE_URL` secara eksplisit sebelum migrasi. Jalankan `bun run db:validate`, `bun run db:deploy`, dan `bun run db:status`. Ulangi dengan URL berbeda untuk database baru bernama `makassar_quest_test`.
3. Untuk seed, ekspor `DEMO_MODE=true`, `DEMO_CHALLENGE_SECRET` acak minimal 32 karakter, dan password lokal untuk keenam nama env yang tercantum di [fixture](docs/demo.seed.json). Jalankan `bun run db:seed` dengan `DATABASE_URL` yang menunjuk ke database terisolasi. Gunakan secret yang sama saat rerun.
4. Jalankan `bun run dev:server`. Untuk startup dari hasil build, jalankan `bun run build`, lalu `bun run --filter server start`. `GET /health` memeriksa proses, sedangkan `GET /api/v1/health` memeriksa PostgreSQL.
5. Jalankan Flutter dari `apps/native` sesuai [petunjuk mobile](apps/native/README.md).

## Verifikasi

- `bun run check-types`, `bun run build`, dan `bun run --filter @makassar-quest/api openapi:verify`.
- Dengan server mengarah ke DB test dan `DEMO_MODE=true`, set `MQ_SMOKE_API_URL` ke URL loopback server dan ekspor `DEMO_TOURIST_A_PASSWORD` yang dipakai untuk seed. Jalankan `node --test apps/server/test/foundation.mjs`. Untuk kasus 503, set `MQ_SMOKE_DOWN_API_URL` ke server kedua yang sengaja dikonfigurasi dengan URL PostgreSQL yang tidak terjangkau.
- Dari `apps/native`, jalankan `flutter analyze`, `flutter test`, dan smoke test perangkat di README mobile.

OpenAPI produk mendokumentasikan route `/api/v1`, termasuk auth, katalog, discovery, passport, check-in, reward, dan redeem. Endpoint `/docs` tetap menampilkan kontrak scaffold.

### Uji demo Coto

```sh
bash scripts/verify-mvp.sh
bash scripts/verify-mvp.sh --android emulator-5554
```

Siapkan Docker, Bun, Node 24, `jq` dan OpenSSL. Untuk mode Android, jalankan emulator dan `flutter pub get` di `apps/native` terlebih dahulu. Gunakan ID dari `flutter devices`. Skrip menyiapkan PostgreSQL sementara, migrasi, seed, dan akun test, lalu membersihkannya setelah tes.

Untuk demo manual menggunakan database terisolasi, set `DEMO_MODE=true` saat menjalankan server. Pakai [fixture demo](docs/05_DEMO_SEED.md) untuk membuat kode check-in dengan secret seed yang sama. Email dan penyimpanan foto privat lokal mendukung demo offline dari layanan eksternal. Atur `GEMINI_API_KEY` untuk discovery dan recognition nyata. Atur kredensial R2 untuk foto baru dan pertahankan Cloudinary jika ada foto lama yang masih menggunakannya. Gunakan `BETTER_AUTH_URL` yang tetap mengarah ke origin API sebagai basis URL media dan jaga `BETTER_AUTH_SECRET` stabil selama voucher masih aktif.

Cara build dan opsi SDK ada di [README Flutter](apps/native/README.md). Status penerimaan dan langkah menuju submission ada di [laporan verifikasi](docs/07_MVP_VERIFICATION.md).

## Katalog riset

Dataset sumber dan provenance tersedia di [docs/catalog/v1](docs/catalog/v1/README.md). Prosedur impor dan batasannya ada di [panduan integrasi dataset](docs/DATASET_INTEGRATION.md). Hasil uji aktual dan pekerjaan tersisa ada di [handover](docs/DEVELOPMENT_HANDOVER.md).
