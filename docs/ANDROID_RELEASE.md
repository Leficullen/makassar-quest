# Rilis APK Android

Satu push ke `main` memicu satu build APK. Workflow menjalankan analisis dan tes, membangun APK dengan release key, memeriksa tanda tangan, lalu membuat tag pada commit yang dibangun dan memublikasikan APK beserta `SHA256SUMS.txt` di GitHub Releases. Versi diambil dari `apps/native/pubspec.yaml`. Sebagai contoh, run 41 untuk versi `1.0.0` menghasilkan tag `apk-v1.0.0-build.42` dan Android `versionCode` 42.

Pertahankan package ID, keystore, dan urutan `versionCode` untuk APK yang sudah didistribusikan. Workflow ini mempertahankan ID `com.example.better_fullstack_app`. Jika sebelumnya sudah ada APK release dengan nomor build yang lebih besar, tentukan offset yang lebih tinggi sebelum rilis pertama. Penggantian workflow yang membuat run number kembali ke awal juga memerlukan penyesuaian offset.

## 1. Buat keystore di Mac

Jika sudah pernah mendistribusikan APK yang ditandatangani dengan release key, gunakan kembali keystore itu. Untuk rilis pertama, jalankan di Terminal:

```bash
umask 077
mkdir -p ~/makassar-quest-signing
keytool -genkeypair -v \
  -keystore ~/makassar-quest-signing/makassar-quest-release.jks \
  -storetype JKS -alias makassar-quest-release \
  -keyalg RSA -keysize 2048 -validity 10000
```

Masukkan password keystore saat diminta, isi identitas sertifikat, lalu tentukan password key. Tekan Enter pada prompt password key jika ingin memakai password keystore yang sama. Cadangkan file dan kedua password di penyimpanan privat. Setiap rilis berikutnya memerlukan sertifikat yang sama.

Untuk melihat fingerprint SHA-1 sertifikat, jalankan:

```bash
keytool -list -v \
  -keystore ~/makassar-quest-signing/makassar-quest-release.jks \
  -alias makassar-quest-release
```

## 2. Isi GitHub Environment

Di repository, buka **Settings → Environments → New environment**, lalu buat `android-release`. Gunakan Environment secrets berikut:

| Secret | Nilai |
| --- | --- |
| `ANDROID_KEYSTORE_BASE64` | Isi file keystore yang dienkode Base64. |
| `ANDROID_KEYSTORE_PASSWORD` | Password yang membuka file JKS. |
| `ANDROID_KEY_ALIAS` | `makassar-quest-release`, atau alias dari keystore yang digunakan. |
| `ANDROID_KEY_PASSWORD` | Password key untuk alias itu. Boleh sama dengan password JKS. |
| `GOOGLE_MAPS_ANDROID_API_KEY` | Opsional. Key Maps SDK for Android yang dibatasi ke package ID dan SHA-1 release. Workflow menonaktifkan Maps bila key kosong. |

Salin Base64 langsung ke clipboard Mac, lalu paste ke secret `ANDROID_KEYSTORE_BASE64`:

```bash
base64 -i ~/makassar-quest-signing/makassar-quest-release.jks | tr -d '\n' | pbcopy
```

`API_BASE_URL` harus berisi domain HTTPS backend untuk rilis `main`. Workflow dapat memakai repository variable yang sudah ada atau nilai khusus environment `android-release`. `CATALOG_R2_BASE_URL` opsional untuk gambar katalog. Untuk uji manual dari ref `staging`, isi `ANDROID_STAGING_API_BASE_URL` dengan URL API staging.

## 3. Uji build, lalu uji rilis

Sebelum merge ke `main`, buka Terminal di root repository dan pindah ke `apps/native`. Untuk uji signing dengan keystore sendiri, jalankan perintah di bawah dalam subshell Bash. Masukkan URL backend serta password hanya di Terminal:

```bash
bash
export ANDROID_KEYSTORE_PATH=~/makassar-quest-signing/makassar-quest-release.jks
export ANDROID_KEY_ALIAS=makassar-quest-release
read -rs -p 'Password keystore: ' ANDROID_KEYSTORE_PASSWORD
echo
read -rs -p 'Password key: ' ANDROID_KEY_PASSWORD
echo
export ANDROID_KEYSTORE_PASSWORD ANDROID_KEY_PASSWORD
read -r -p 'URL HTTPS API: ' MQ_TEST_API
flutter build apk --release --dart-define=API_BASE_URL="$MQ_TEST_API"
exit
```

APK lokal ada di `build/app/outputs/flutter-apk/app-release.apk`. APK lama dari debug signing perlu dihapus dari perangkat uji jika Android menolak pemasangan karena sertifikat berbeda. Uninstall menghapus data aplikasi di perangkat itu.

Setelah workflow tersedia di default branch, **Actions → Release Android APK → Run workflow** bisa dipakai untuk menguji build bertanda tangan. Run manual menghasilkan artifact `makassar-quest-android` di halaman run. Push ke `main` memublikasikan GitHub Release hanya setelah build berhasil. Atur Secrets sebelum merge pertama supaya push tersebut bisa menghasilkan rilis.

Di halaman release, cek bahwa tag menunjuk commit yang sama dengan run dan bahwa APK serta `SHA256SUMS.txt` tersedia. Unduh kedua file ke folder yang sama, jalankan `shasum -a 256 -c SHA256SUMS.txt`, lalu pasang APK di Android. Untuk menguji pembaruan, pasang APK dari push berikutnya di atas APK pertama dan cek bahwa versi naik serta data aplikasi masih ada. Jika build bersamaan selesai dalam urutan berbeda, gunakan nomor build tertinggi untuk pembaruan perangkat.
