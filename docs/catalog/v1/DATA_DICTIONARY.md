# Data dictionary

## Experience
| Field | Tipe | Makna |
|---|---|---|
| id | string alias | Stabil; mapping UUIDv5 khusus katalog, bukan PK langsung |
| category | enum kode existing | CULINARY, HERITAGE, SOUVENIR, CRAFT, NATURE, HIDDEN_GEM, CULTURE |
| name, description | string | Nama listing dan deskripsi orisinal |
| area | string | Kecamatan/kawasan; bukan titik GPS |
| location | object atau null | latitude/longitude WGS84 dalam derajat; titik rujukan, bukan presisi survei |
| durationMinutes | int | Estimasi waktu di lokasi |
| priceMinIdr, priceMaxIdr | integer atau null | Kisaran estimasi terpublikasi, jika ada; IDR per orang; null = belum diketahui |
| imageAsset | null | Belum ada lisensi gambar; gunakan fallback |
| recognitionHint | string | Petunjuk visual untuk AI, bukan bukti kunjungan |
| collectibleId | alias | Referensi satu collectible |
| active | boolean | Siap diseleksi untuk staging; bukan status buka hari ini |
| isDemo | boolean | false = lokasi nyata; bukan bukti kemitraan, bukti visit, atau validasi kondisi saat ini |

## Catalog metadata
- `entityType`: PLACE (termasuk kawasan/objek) / INDEPENDENT_BUSINESS.
- `partnershipStatus`: NOT_CONFIRMED / NOT_APPLICABLE. Tidak terdapat mitra nyata yang diklaim.
- `verificationScope`: identity and coordinate / identity only; verifikasi sumber publik terbatas, bukan cek lapangan.
- `coordinatePrecision`: official_point (sumber pemerintah), site_centroid/island_centroid (titik representatif), third_party_point (direktori, wajib konfirmasi), historical_third_party_point (data lama), unknown.
- `coordinateUse`: approximate staging distance / no distance. Jangan gunakan titik representatif untuk validasi kehadiran.
- `address`: alamat teks yang tersedia dari sumber; ada yang hanya kawasan, beberapa belum lengkap.
- `sourceUrls`, `coordinateSourceUrl`, `priceSourceUrl`: rujukan yang ditinjau; tanggal pada reviewedAt adalah tanggal pengumpulan, bukan pembaruan asli.
- `liveCheckinEnabled=false`, `rewardEligible=false`: guard yang perlu ditegakkan oleh aplikasi; sidecar bukan enforcement otomatis.
- `photoRights=NOT_CLEARED`, `openingHours=null`: tidak ada jaminan gambar/jam.
- `needsFieldVerification=true`: seluruh listing membutuhkan konfirmasi lapangan sebelum klaim produksi.

## Staging
Merchant dan campaign default isDemo=true; nama dan judul natural, seluruh promo nonkomersial. Nama imajiner bukan hasil clearance merek. Campaigns memuat operation DISPLAY_TITLE_ONLY atau OPTIONAL_NEW_STAGING_FIXTURE; lihat panduan. Aliases existing memakai seed resolver eksisting, bukan namespace baru. Tidak mencantumkan data akun atau challenge secret.

## Category
Tidak dibuat kategori baru. MOMENT tidak ditambah karena tidak ada lokasi spesifik yang relevan pada batch ini; kategori existing tetap dipertahankan.
