# Makassar Quest • Real-world catalog v1.3 — hybrid image catalog
20 Desember 2026 · WITA

**31 listing nyata**, 17 memiliki titik referensi publik, 14 belum memiliki titik yang cocok. 4 kandidat tambahan berada dalam backlog, sehingga cakupan plan 35 lokasi tercatat. Katalog ini adalah bahan integrasi MVP/staging berbasis riset sumber publik, bukan direktori lapangan terverifikasi atau bukti kerjasama. Tidak memakai data survei/responden. Semua deskripsi ditulis baru.

## Mulai di sini
1. Buka `review/master-dataset.csv` (Excel/Sheets): nama, kategori, area, alamat, koordinat, sumber, status, harga, durasi.
2. Baca `DATASET_INTEGRATION.md` dan `IMAGE_INTEGRATION.md`. Jalankan import katalog di staging yang terisolasi terlebih dahulu.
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
Data factual kecil dikumpulkan secara manual dari sumber yang tercatat; tidak menyalin ulasan, rating, logo, gambar, menu, nomor telepon atau detail jam operasional. Cek kembali izin dan syarat sumber sebelum rilis; khusus titik Mapcarta yang mungkin bersumber dari OpenStreetMap, sertakan atribusi © OpenStreetMap contributors (https://www.openstreetmap.org/copyright), periksa ODbL dan asal usul masing-masing record. Wikidata: CC0 untuk data terstruktur. Jangan menyimpan massal hasil Google Places/Maps; jika memakai Places gunakan API sesuai kebijakan penyedia. Foto v1.1 berasal dari Wikimedia Commons dan ditinjau per file; lihat IMAGE_LICENSES.md. Tidak ada Google Places media yang disimpan.

## Riwayat pembaruan foto v1.1
- 12 foto lokasi asli, masing-masing cover dan thumbnail WebP; 10 dari 17 lokasi prioritas.
- 19 listing tanpa foto tetap nullable dan memiliki kandidat pencarian Places.
- Buka `review/image-preview.html` dari folder hasil ekstraksi untuk melihat foto offline.
- `data/image-manifest.json`, `data/experience-image-mapping.json`, `data/places-lookup-candidates.json`, `review/image-catalog.csv`, `review/missing-assets.csv`, `IMAGE_INTEGRATION.md`, dan `IMAGE_LICENSES.md` melengkapi paket.
- Foto adalah dokumentasi pada waktu pengambilan, bukan jaminan kondisi terkini. Jangan gunakan foto katalog untuk validasi kunjungan.

## Pembaruan v1.2
- 47 foto unik (35 tambahan) dengan 94 varian WebP; 12/31 lokasi memiliki foto, 10 lokasi memiliki 3–5 foto. 12 cover lama tetap sama.
- Buka `review/image-preview.html` untuk galeri offline. `data/gallery-gap-report.json` menunjukkan gap 3–5 foto per lokasi.
- 19 lokasi tetap fallback; tidak ada foto bisnis yang diambil tanpa izin. Jangan representasikan calon merchant sebagai mitra.
- Tidak ada perubahan repo, database, storage atau hasil uji aplikasi.

## Pembaruan v1.3 — hybrid images
- 47 foto landmark dan 94 varian WebP dari v1.2 utuh.
- 9 foto kategori berlisensi baru siap sebagai ilustrasi; 12 kandidat tercatat tetapi belum tersedia sebagai asset. Tidak ada foto toko spesifik yang dikonfirmasi.
- 12/15 merchant memiliki ilustrasi lokal. 25/31 listing memiliki setidaknya foto spesifik atau ilustrasi lokal (berbeda kategori bukti).
- 15 merchant memiliki query untuk Places Text Search; semua Place ID belum diverifikasi, tidak ada request Places yang dilakukan atau foto Google yang disimpan.
- Buka review/hybrid-preview.html (offline) dan review/hybrid-coverage.csv. Baca HYBRID_IMAGE_INTEGRATION.md sebelum integrasi.
- Jangan import candidate sebagai asset. Unduhan dibatasi HTTP 429, Retry-After 600 detik. Lihat scripts/fetch_fallback_candidates.py untuk persiapan unduhan lanjutan dengan review manual.
- Katalog destinasi, reward, survey dan seluruh data v1.2 dipertahankan.
