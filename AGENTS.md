# makassar-quest

This file provides context about the project for AI assistants.

## Project overview

Makassar Quest adalah aplikasi Flutter/Dart Android-first dengan Express/TypeScript, PostgreSQL/Prisma, Better Auth, REST/OpenAPI dan Zod. Bun dan Turborepo mengelola workspace. Integrasi produk mencakup Gemini, Google Maps, Cloudflare R2 dan Cloudinary untuk foto lama. Flutter memakai pointer_interceptor agar kontrol di atas peta web tetap dapat digunakan. Navigasi web memakai Routes library di Maps JavaScript API dengan Routes API; posisi hanya sementara dan rute tidak diperbarui otomatis. Docker dan Nginx melayani rencana deployment backend.

Baca [Blueprint](docs/README.md), [OpenAPI produk](docs/openapi.json), [aturan bisnis](docs/03_BUSINESS_LOGIC.md), [rencana eksekusi](docs/06_HACKING_DAY_TASKS.md) dan [prompt specialist](prompts/README.md). Development boleh dimulai sebelum Hacking Day. Hacking Day difokuskan pada penyempurnaan produk, QA, demo dan submission.

## Struktur dan kepemilikan file

| Owner | Path eksklusif setelah fondasi terverifikasi |
| --- | --- |
| Backend Agent | `apps/server/**` kecuali `apps/server/src/modules/ai/**`, serta `packages/db/**`, `packages/auth/**`, `packages/api/**` |
| AI Agent | `apps/server/src/modules/ai/**`, termasuk tes dan fixture modul |
| Flutter Agent | `apps/native/**`, termasuk dependency dan lockfile Flutter |
| Tech lead | `docs/**`, `prompts/**`, `packages/env/**`, `packages/config/**`, `scripts/**` dan konfigurasi root, termasuk Docker Compose, Bun lockfile dan Stack Graph |

Setiap specialist memakai worktree sendiri dari commit fondasi yang sama. Backend memiliki route dan wiring untuk AI. Bekukan interface katalog, request AI dan respons sebelum integrasi. Minta perubahan di luar ownership kepada pemilik path. Backend mengusulkan perubahan OpenAPI produk dan tech lead menyetujui serta mengintegrasikannya sebelum Flutter bergantung pada perubahan tersebut. Saat perubahan manifest TypeScript membutuhkan Bun lockfile, tech lead mengintegrasikan pembaruannya sebelum merge.

Gunakan prefix `feat/` untuk branch feature dan specialist di repo ini.

## Batas implementasi

- Pertahankan scaffold Express, Flutter dan paket yang berfungsi. Kontrak produk ada di `docs/openapi.json`. Kontrak contoh scaffold ada di `packages/api/src/openapi.json`.
- Better Auth memakai satu sesi PostgreSQL dan Bearer token opaque. Backend menentukan role, status akun dan scope merchant. Flutter memulihkan sesi lewat `me` dan menyimpan credential di secure storage. CORS_ORIGIN menerima origin HTTP(S) yang dipisahkan koma untuk Express dan trusted origins Better Auth. Login Google web menggunakan tombol Google Identity Services melalui `google_sign_in_web`; build Pages menerima repository variable `GOOGLE_SERVER_CLIENT_ID` sebagai Client ID OAuth Web. Google Maps web memakai `GOOGLE_MAPS_WEB_API_KEY` dan Maps JavaScript API; key harus dibatasi berdasarkan website dan API.
- Gunakan fixture sintetis di `docs/demo.seed.json` untuk pengujian, database demo/test terisolasi dan label SIMULASI. Dataset riset terpisah berada di `docs/catalog/v1`; ikuti `docs/DATASET_INTEGRATION.md` dan jangan menganggap listing nyata sebagai mitra. Stamp berasal dari konfirmasi foto, sedangkan eligibility reward bergantung pada verified visit. Claim dan redemption harus atomik.
- Simpan rahasia di luar Git. Foto melewati staging privat selama maksimal 15 menit dan normalisasi dengan Sharp. Foto yang telah dikonfirmasi memakai R2 privat saat dikonfigurasi, Cloudinary privat untuk kompatibilitas, atau penyimpanan lokal untuk demo nonproduksi, dengan akses lewat proxy Bearer. Validasi perubahan dengan perintah yang sesuai dan catat hasil aktual. Minta konfirmasi sebelum perubahan mendasar, deployment eksternal, atau operasi database destruktif.

## Perintah relevan

- `bun run --filter @makassar-quest/api openapi:verify` memeriksa OpenAPI scaffold.
- Importer katalog dan sample offer memakai dry-run default. Katalog juga memiliki mode khusus Zenbook dengan pemeriksaan target dan backup; lihat `docs/DATASET_INTEGRATION.md`.
- Untuk gambar katalog hybrid jalankan `python3 scripts/validate-hybrid-assets.py` dan `bun test scripts/places-photos.test.ts`. Konfigurasi R2, syarat aktivasi Places, dan cakupan uji ada di `docs/catalog/v1_3/ACCEPTANCE.md`.
- `bun run db:generate` membuat Prisma Client. Jalankan `db:deploy`, `db:status`, dan `db:seed` dengan URL database dev/test yang eksplisit.
- `bun run dev:server` menjalankan Express. Gunakan `GET /api/v1/health` untuk kesiapan PostgreSQL.
- Jalankan `bash scripts/verify-mvp.sh` untuk alur Coto dan uji konkurensi di PostgreSQL sementara. Tambahkan `--android DEVICE_ID` untuk integrasi emulator.
- Dari `apps/native`, jalankan `flutter pub get`, `flutter analyze` dan `flutter test`.
- Workflow Android menandatangani dan menerbitkan APK pada push ke `main`. Setup keystore, GitHub Environment, serta cara uji tanpa publikasi ada di `docs/ANDROID_RELEASE.md`.

## Better Fullstack project context

`bts.jsonc` is the authority for the current Stack Graph. Its `stackParts` array owns role selection and `ownerPartId` bindings. Top-level option fields are a compatibility projection and must not become a second mutation path.

### Stack Parts, ownership, and evidence

- `backend.api:typescript:openapi`. It belongs to `backend:typescript:express`. Evidence is `listed` with `unverified` freshness. Verification maintainer: @Marve10s.
- `backend.auth:typescript:better-auth`. It belongs to `backend:typescript:express`. Evidence is `listed` with `unverified` freshness. Verification maintainer: @Marve10s.
- `backend.deploy:typescript:docker`. It belongs to `backend:typescript:express`. Evidence is `listed` with `unverified` freshness. Verification maintainer: @Marve10s.
- `backend.fileStorage:typescript:cloudinary`. It belongs to `backend:typescript:express`. Evidence is `listed` with `unverified` freshness. Verification maintainer: @Marve10s.
- `backend.orm:typescript:prisma`. It belongs to `backend:typescript:express`. Evidence is `listed` with `unverified` freshness. Verification maintainer: @Marve10s.
- `backend.validation:typescript:zod`. It belongs to `backend:typescript:express`. Evidence is `listed` with `unverified` freshness. Verification maintainer: @Marve10s.
- `backend:typescript:express`. Its generated target is `apps/server`. Evidence is `listed` with `unverified` freshness. Verification maintainer: @Marve10s.
- `database:universal:postgres`. Its generated target is `packages/db`. Evidence is `listed` with `unverified` freshness. Verification maintainer: @Marve10s.
- `mobile:dart:flutter`. Its generated target is `apps/native`. Evidence is `listed` with `unverified` freshness. Verification maintainer: @Marve10s.
- `workspaceRunner:universal:turborepo`. Evidence is `listed` with `unverified` freshness. Verification maintainer: @Marve10s.

### Installed-version authority

Use `bts.jsonc` for the generator and schema version. Use local package manifests and lockfiles for installed dependency versions. Do not assume that documentation for a newer Better Fullstack release matches this project.

### Compatibility and lifecycle safety

Run `create-better-fullstack context --json` for bounded roles, capabilities, evidence, compatibility issues, and safe next actions. Run `create-better-fullstack doctor --json` before repairing graph drift. Existing-project writes must start with a plan and use the exact review token. Use `create-better-fullstack recipes check --json` before editing recipe-owned paths or managed regions, and use recipe history plus project recovery commands to undo a reviewed operation.

User code outside an explicit Better Fullstack managed region is not generator-owned. Missing or changed managed-region hashes stop recipe planning for manual review.

<!-- <better-fullstack:recipes sha256=e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855> -->

<!-- </better-fullstack:recipes> -->

## Maintenance

Keep AGENTS.md updated when:

- Adding/removing dependencies
- Changing project structure
- Adding new features or services
- Modifying build/dev workflows

AI assistants should suggest updates to this file when they notice relevant changes.
