# Makassar Quest • Real-world catalog v1
20 Desember 2026 · WITA

**31 listing nyata**, 17 memiliki titik referensi publik, 14 belum memiliki titik yang cocok. 4 kandidat tambahan berada dalam backlog, sehingga cakupan plan 35 lokasi tercatat. Katalog ini adalah bahan integrasi MVP/staging berbasis riset sumber publik, bukan direktori lapangan terverifikasi atau bukti kerjasama. Tidak memakai data survei/responden. Semua deskripsi ditulis baru.

## Mulai di sini
1. Buka `review/master-dataset.csv` (Excel/Sheets): nama, kategori, area, alamat, koordinat, sumber, status, harga, durasi.
2. Serahkan ZIP dan `DATASET_INTEGRATION.md` kepada tim pengembang. Jalankan import katalog di staging yang terisolasi terlebih dahulu.
3. Gunakan `data/priority-import.json` untuk 17 lokasi dengan koordinat; import semua 31 setelah UI menangani jarak tidak diketahui.
4. Jaga seed synthetic yang lama sebagai jalur test reward. Overlay merchant hanya mengubah nama/deskripsi tampilan sesuai instruksi, bukan status atau saldo.
5. Jalankan skenario `tests/evaluation-cases.json` dan cek UI.

## Isi
- `data/experiences.json`: 31 record berbentuk fixture Experience, alias stabil.
- `data/collectibles.json`: 31 collectible (tanpa gambar palsu).
- `references/catalog-metadata.json`: provenance per record, kemitraan, keterbatasan dan titik rujukan.
- `data/priority-import.json`: 17 alias dengan titik publik.
- `data/research-backlog.json`: 4 kandidat, **jangan diimpor**.
- `data/staging-merchant-display-overrides.json`: 4 identitas imajiner; tidak mewakili badan usaha nyata. Cek potensi benturan nama sebelum dipublikasikan.
- `data/staging-campaigns.json`: 4 judul kampanye eksisting dan 2 kampanye opsional baru; hanya jalur sandbox.
- `data/staging-checkin-policy.json`: daftar challenge eksisting yang dipertahankan, tanpa kode baru/secret.
- `tests/evaluation-cases.json`: 20 skenario acceptance, bukan hasil pengujian produk.
- `review/master-dataset.csv`: lembar review.
- `DATASET_INTEGRATION.md`: instruksi penyesuaian repo dan kriteria penerimaan.
- `DATA_DICTIONARY.md` dan `VALIDATION_REPORT.md`.

## Apa yang boleh tampil?
Listing nyata di halaman Explore, detail, dan rekomendasi. Nama bisnis hanya digunakan sebagai informasi destinasi. Tampilkan “Informasi tempat; belum terafiliasi dengan Makassar Quest” bila relevan; jangan gunakan label mitra, promo, pembayaran, alur merchant login, atau QR check-in pada toko nyata.

Voucher fiktif hanya tampil di mode uji/staging, dengan keterangan “Voucher uji — tidak berlaku di toko nyata”. Identitas merchant terdengar natural, tetapi tidak boleh menyamar sebagai penawaran sungguhan. Jangan tampilkan merchant fiktif di peta nyata.

## Catatan sumber
Data factual kecil dikumpulkan secara manual dari sumber yang tercatat; tidak menyalin ulasan, rating, logo, gambar, menu, nomor telepon atau detail jam operasional. Cek kembali izin dan syarat sumber sebelum rilis; khusus titik Mapcarta yang mungkin bersumber dari OpenStreetMap, sertakan atribusi © OpenStreetMap contributors (https://www.openstreetmap.org/copyright), periksa ODbL dan asal usul masing-masing record. Wikidata: CC0 untuk data terstruktur. Jangan menyimpan massal hasil Google Places/Maps; jika memakai Places gunakan API sesuai kebijakan penyedia. Tidak ada foto yang diunduh.
