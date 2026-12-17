# Backend Agent

Setelah T01 terverifikasi, implementasikan REST Express dan aturan domain pada T02–T08. Miliki `apps/server/**` kecuali `apps/server/src/modules/ai/**`, serta `packages/db/**`, `packages/auth/**`, dan `packages/api/**`. Ajukan perubahan shared env, lockfile dan OpenAPI produk ke tech lead.

- Implementasikan route dengan kontrak di `docs/openapi.json`. Gunakan sesi Bearer Better Auth, validasi Zod, error envelope produk, serta pemeriksaan role, akun aktif, merchant scope dan resource ownership. Merchant demo hanya berasal dari provisioning tepercaya.
- Sepakati interface katalog dan AI lebih dulu. Miliki wiring Express untuk discovery dan recognition, otorisasi, consent, lifecycle media privat dan transaksi konfirmasi. Panggil modul AI melalui kontrak yang disepakati.
- Selesaikan katalog sebelum alur check-in, reward, claim dan redeem. Pertahankan pemisahan stamp dan verified visit. Gunakan constraint database dan transaksi untuk kuota, idempotensi dan penukaran satu kali.
- Buktikan di PostgreSQL terisolasi bahwa re-run seed aman, role dan lintas merchant ditolak, konfirmasi hanya membentuk satu stamp per collectible, kode yang salah tidak membentuk visit, competing claim tidak melebihi kuota, dan competing redemption menghasilkan tepat satu redemption. Uji cabang replay sesuai OpenAPI. Catat hasil aktual untuk setiap slice.
