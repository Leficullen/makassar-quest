# Panduan implementasi — import katalog Makassar Quest v1

Baca AGENTS.md dan struktur repository saat ini dulu. Baseline yang ditinjau untuk paket ini: dev, docs/demo.seed.json dan packages/db/prisma/schema/domain.prisma pada 20 Desember 2026. Jangan mengasumsikan path atau API belum berubah. Tujuan: katalog nyata di staging tanpa mengubah akun, seed lama, visit, passport stamp, voucher atau quota yang sudah ada.

## 1. Review sebelum mengubah file
- Periksa schema Prisma, seed runner, API Explore/search/recommendation, serializer, permission check-in, merchant auth, data asset resolver dan ranker.
- Dokumentasikan perubahan yang diperlukan. Jangan memanggil seed lama menggunakan data nyata: seed tersebut khusus demo, memiliki guard environment/secret. Jangan modifikasi atau bypass guard.
- Periksa apakah rekomendasi publik saat ini terfilter isDemo=true atau isDemo=false; pastikan katalog nyata dapat muncul. Pertahankan flag isDemo=false pada record real. Mode uji harus terisolasi/terautentikasi. Pastikan data sintetis tidak masuk rekomendasi lokasi nyata.
- Salin data ke lokasi terpisah misalnya docs/catalog/v1, bukan menimpa docs/demo.seed.json.

## 2. Import idempotent khusus katalog
- Gunakan script import terpisah, mode dry-run default, hanya boleh berjalan jika DB staging/local yang disetujui. Tidak ada reset/delete/truncate.
- Alias id bukan UUID Prisma. Untuk katalog baru, gunakan UUIDv5 deterministik dengan namespace UUIDv5(NAMESPACE_URL, 'urn:makassar-quest:catalog:v1') dan alias sebagai nama. Metadata memuat UUID experience yang sudah dihitung. Collectible gunakan namespace yang sama dan alias stamp_real_*. Periksa bahwa UUID ini belum dipakai data lain.
- Map category -> categoryCode; location.latitude/longitude -> kolom flat latitude/longitude (jika null, keduanya null); durationMinutes/priceMinIdr/priceMaxIdr nullable; imageAsset/recognitionHint; active/isDemo. Abaikan collectibleId saat membuat Experience, gunakan alias itu untuk relasi setelah Experience dibuat. Upsert kategori hanya jika belum ada; jangan mengubah sort order.
- Import Experience dan Collectible dalam transaksi. Pada ulang import, jangan diam-diam menimpa record yang sudah ada; tampilkan diff, minta mode update eksplisit dan whitelist kolom katalog. Jaga foreign keys, jangan menimpa record real yang sudah dikelola.
- Simpan sidecar metadata di repository; jika UI perlu status alamat/titik/kemitraan, expose secara eksplisit berdasarkan UUID melalui endpoint yang sudah ada atau tabel provenance terpisah dengan migration terkontrol. Jangan mengabaikan status unknown. Untuk sekarang schema tidak punya field partnershipStatus; **record real hanya Experience, bukan Merchant**.
- Tahap A: 17 priority. Tahap B: 14 tanpa titik. Jaga semua fakta yang belum ada sebagai null. Tidak mengisi koordinat dari pusat kecamatan. Data titik pihak ketiga bersifat provisional untuk uji staging; sebelum rilis, verifikasi pada sumber lokasi yang boleh digunakan.
- Jangan melakukan perubahan repo remote/deployment otomatis. Buat branch lokal, diff, test, dan handover.

## 3. UI & personalisasi
- Gunakan kategori yang sekarang ada; area kecamatan menggunakan string yang konsisten dengan dataset. Jika filter area aplikasi menggunakan daftar lain, lakukan mapping eksplisit, bukan fallback substring yang keliru.
- Jangan tampilkan jarak pada null atau pengguna menolak GPS. Ranker menghitung jarak garis lurus untuk titik real; beri label “± ... km garis lurus”, bukan jarak berkendara. Untuk pulau, tampilkan “Perlu penyeberangan”; jangan buat rute darat palsu. Bila waktu sempit, jangan menyatakan pulau dapat dicapai berdasarkan jarak saja.
- Durasi adalah rekomendasi waktu di tempat (bukan perjalanan). Harga 5 tempat makan adalah estimasi per orang dari direktori pihak ketiga, bukan harga resmi. Sisanya null. Tampilkan “Perkiraan”/“Harga belum tersedia”; jangan menafsirkan null sebagai gratis atau mengklaim cocok anggaran jika tidak diketahui. Sebelum produksi, kenaikan harga tidak boleh memberi jaminan budget.
- Jaga ranking existing; pastikan interest, distance, budget, time, novelty masuk sesuai kontrak aktual. Untuk wisata nyata, jangan gunakan reward sintetis sebagai bonus. Uji posisi pengguna simulasi hanya di test harness, bukan lokasi palsu tersimpan.
- Gambar null memakai fallback komponen kategori/color/icon yang sudah disetujui. Jangan gunakan foto bisnis lain, logo, atau aset palsu.
- Gemini hanya boleh memilih catalog ID valid yang diberikan; verifikasi output; jangan membuat koordinat, cabang, harga, voucher, jam buka, atau klaim kemitraan. Foto tanpa penanda lokasi menghasilkan kandidat dish/category, bukan bukti toko/kunjungan. Stamp foto/memory sesuai flow existing dan tidak berfungsi sebagai verified visit.
- Foto museum, masjid, makam, pelabuhan hanya dari area yang diizinkan.

## 4. Staging reward
- Resolusi alias lama melalui fungsi UUID dari seed eksisting, bukan namespace katalog baru.
- Staging merchant overrides memakai merchant_1...4 yang lama. Hanya nama/deskripsi, tidak menyentuh isDemo, active, owner, users, akses, atau FK; cek benturan nama merek sebelum digunakan di publik.
- Campaign 1–4: title display only. Seluruh nilai allowance, quota, dan periode referensi adalah nilai fixture awal, *bukan state live*; jangan reset quota, startsAt, endsAt, requirements, voucher.
- Campaign mq_5/6 adalah optional fixture baru di staging. Gunakan seed helper yang sah untuk timestamp relatif, requirement dan UUID. Jangan membuat kampanye di DB produksi. Jangan tambahkan requirement ke real_*.
- Staging check-in tetap menggunakan existing synthetic challenge. Jangan membuat atau menerbitkan QR/codes untuk bisnis nyata. UI real listing tidak boleh menawarkan verified check-in sampai ada provisioning sah; backend juga menolak percobaan.
- Pisahkan mode presentasi reward dengan info non-redeemable (misalnya banner tetap di halaman reward dan layar merchant). Jangan menghilangkan status simulasi dari data, hanya ganti copywriting yang kaku secara aman.

## 5. Acceptance criteria
- dry-run menampilkan 17 lalu 31 record, jumlah create/update tanpa mutasi. Dua kali import tidak membuat duplikat; 31 collectible dengan satu per Experience. Audit bahwa data pengguna, QR, quota dan voucher tidak berubah.
- Endpoint Explore dan rekomendasi menampilkan katalog nyata; jarak tampil pada record dengan koordinat dan null ditangani.
- Merchant nyata tidak muncul sebagai mitra atau memiliki voucher; 4 merchant uji tetap fiktif. No fake check-in. Semua 20 acceptance scenarios dijalankan; catat hasil dan limitasi. Flutter analyze/test dan server typecheck/test sesuai scripts repo.
- Demo: pilih minat kuliner dan lokasi uji di sekitar Pettarani, tampilkan hasil nyata, detail tempat, lalu memory/stamp jika tersedia. Pindah ke sandbox reward secara transparan untuk verifikasi dan redemption.
- Laporkan daftar file, migration (jika ada), command, jumlah hasil, test pass/fail dan risiko. Jangan mengklaim siap rilis jika belum diuji.
