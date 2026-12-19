# Laporan verifikasi dataset

Hasil berikut dijalankan pada checkout lokal dengan PostgreSQL Docker sementara; bukan hasil pengujian staging atau production.

- `bun run check-types`: lulus untuk empat workspace yang memiliki task.
- `bun run --filter @makassar-quest/api openapi:verify`: lulus untuk kontrak scaffold; perubahan kontrak produk dicatat terpisah di `docs/openapi.json`.
- `flutter analyze` dan `flutter test`: lulus; 7 tes Flutter.
- `bash scripts/verify-mvp.sh`: lulus 13 tes backend dan 4 tes AI, termasuk alur sintetis check-in, claim bersaing dan redemption. PostgreSQL sementara dibersihkan.
- `bun test apps/server/src/modules/ai`: 5 tes lulus, termasuk kasus lokasi/harga tidak diketahui dan batas waktu/anggaran dengan dataset riset.
- `bash scripts/verify-catalog.sh`: API mengembalikan 43 item, 31 metadata real, discovery hanya real saat tercampur, dan 6 sample reward di database sementara.
- Importer katalog: dry-run awal 17 CREATE; apply 17 CREATE; apply ulang 17 SKIP. Dry-run `--all` menghasilkan 14 CREATE dan 17 SKIP; apply dan apply ulang menghasilkan total 31 pengalaman dan 31 collectible riset tanpa duplikasi.
- Dengan seed sintetis, apply overlay merchant dan campaign dua kali menghasilkan 4 merchant dan 6 campaign; 6 akun dan jumlah kuota campaign awal, memory, stamp dan voucher tidak berubah. Fixture pengujian ini tidak memiliki memory, stamp atau voucher sebelumnya, sehingga retensi record non-kosong belum dibuktikan pada uji tersebut.

20 skenario `docs/catalog/v1/tests/evaluation-cases.json` adalah spesifikasi, bukan bukti lulus. Pengujian perangkat, interaksi Maps, Gemini langsung, R2 langsung, izin lokasi/kamera dan seluruh skenario dataset belum dijalankan dalam pekerjaan ini. Sumber publik belum diverifikasi ulang atau diverifikasi di lapangan.

## Navigasi web

- `flutter analyze` dan `flutter test`: lulus, termasuk parsing rute valid dan penolakan koordinat tidak valid.
- `node --test test/routes_web.test.mjs`: lulus untuk request rute mock, pemetaan koordinat, respons tanpa rute, dan tautan Google Maps.
- Pengujian langsung dengan Routes API, izin/lokasi browser, perubahan posisi saat bergerak, dan UI pada perangkat masih diperlukan. Tes mock tidak membuktikan konfigurasi Google Cloud atau navigasi di lapangan.
