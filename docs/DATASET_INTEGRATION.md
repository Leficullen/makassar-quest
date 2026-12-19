# Integrasi dataset katalog

Dataset riset berada di `docs/catalog/v1`, terpisah dari `docs/demo.seed.json`. Sumber dan tingkat ketelitian terdapat di `references/catalog-metadata.json`. Listing bisnis adalah informasi publik, bukan mitra. Seluruh titik perlu verifikasi; tidak ada izin foto yang disertakan. Ketentuan dan keterbatasan sumber, termasuk atribusi OpenStreetMap bila berlaku, harus ditinjau sebelum publikasi.

## Impor katalog lokal

Siapkan skema di database lokal terisolasi sesuai README dan ekspor `DATABASE_URL` secara eksplisit. Nama database harus cocok `makassar_quest_dev`, `makassar_quest_test`, atau `makassar_quest_demo`, boleh diikuti sufiks alfanumerik. Importer menolak host non-loopback dan `NODE_ENV=production`. Tidak memakai seed lama untuk data nyata.

```sh
# Dry-run default, 17 lokasi prioritas
bun packages/db/src/import-catalog.ts
# Setelah meninjau laporan, terapkan ke database lokal terisolasi
bun packages/db/src/import-catalog.ts --apply
# Setelah dukungan data kosong diperiksa, tinjau dan impor semua 31
bun packages/db/src/import-catalog.ts --all
bun packages/db/src/import-catalog.ts --all --apply
```

Importer membuat experience dan collectible dalam satu transaksi dan tidak menghapus record. ID stabil menggunakan namespace dataset. Record yang berbeda, relasi tidak cocok, dan benturan ID ditandai REVIEW dan menghentikan apply; tidak ada mode overwrite otomatis. Seed awal dan state pengguna, voucher serta kuota tetap terpisah. Tinjau sumber dan konflik secara manual. Importer saat ini **tidak mendukung database staging bersama atau produksi**; perubahan dan eksekusi di lingkungan tersebut membutuhkan prosedur yang ditinjau dan persetujuan eksplisit.

## Data merchant dan reward contoh

Untuk database lokal yang sudah berisi seed sintetis, tinjau lalu terapkan overlay berikut secara terpisah:

```sh
bun packages/db/src/import-sample-offers.ts
bun packages/db/src/import-sample-offers.ts --apply
```

Script ini hanya memutakhirkan nama dan deskripsi empat merchant dan judul empat campaign yang sudah ada; dua campaign tambahan dibuat hanya jika belum ada. User, relasi merchant, tanggal, kuota dan voucher campaign yang sudah ada tidak di-reset. Semua requirement harus berupa experience sintetis. Nama fiktif belum melalui pemeriksaan merek. Campaign contoh tidak bisa digunakan di bisnis nyata.

`DEMO_MODE=true` diperlukan untuk sample reward. Pada runtime `NODE_ENV=production`, reward contoh juga membutuhkan `DEPLOYMENT_ENVIRONMENT=staging`; jangan set pada production. Ini kontrol konfigurasi, bukan pengganti pembatasan akses jaringan ke staging.

## Kontrak dan operasi

Metadata untuk katalog paket dibundel ke server dari `references/catalog-metadata.json`; bila diubah, server perlu dibangun ulang. API expose jenis listing, kategori ketelitian koordinat, status harga perkiraan dan kebutuhan verifikasi, tanpa mengklaim kemitraan. Map hanya memplot titik non-demo, discovery memilih katalog nyata jika tersedia, dan listing riset tidak dapat menggunakan check-in kode. Jarak adalah garis lurus ke titik perkiraan. Rute web untuk titik riset menampilkan keterangan bahwa tujuan masih perkiraan; titik pulau tidak menawarkan rute darat. Verifikasi lapangan tetap diperlukan sebelum rilis. Jika dataset bertambah lebih dari kapasitas 50 item API saat ini, tambahkan pagination menyeluruh.

Jalankan `bash scripts/verify-catalog.sh` untuk uji importer dan API dengan PostgreSQL sementara.

Lihat juga [panduan sumber paket](catalog/v1/DATASET_INTEGRATION.md), [kamus data](catalog/v1/DATA_DICTIONARY.md), dan [batasan yang diketahui](KNOWN_ISSUES.md).
