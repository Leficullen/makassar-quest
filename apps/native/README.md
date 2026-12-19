# Makassar Quest Flutter

Jalankan `flutter pub get` dari folder ini. Host Android, iOS, dan Web sudah tersedia.

## Menyiapkan emulator Android

Pasang [Android SDK Command-Line Tools](https://developer.android.com/studio#command-line-tools-only) sesuai arsitektur mesin. Arahkan `ANDROID_HOME` ke lokasi SDK. Konfigurasi Flutter di repo ini memakai SDK Platform 36 dan NDK `28.2.13676358`. Contoh berikut memakai emulator ARM64 untuk Mac Apple Silicon. Tinjau lisensi yang ditampilkan SDK Manager saat instalasi.

```sh
"$ANDROID_HOME/cmdline-tools/latest/bin/sdkmanager" \
  'platform-tools' 'platforms;android-36' 'build-tools;36.0.0' \
  'ndk;28.2.13676358' 'emulator' 'system-images;android-36;default;arm64-v8a'
"$ANDROID_HOME/cmdline-tools/latest/bin/avdmanager" create avd \
  --name makassar-quest-api36 --package 'system-images;android-36;default;arm64-v8a'
"$ANDROID_HOME/emulator/emulator" -avd makassar-quest-api36
```

Jalankan `flutter devices` untuk mendapatkan ID emulator yang dipakai oleh smoke test.

## Menjalankan aplikasi

```sh
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:3000
```

`10.0.2.2` mengarah ke mesin host dari emulator Android. Gunakan `http://127.0.0.1:3000` untuk simulator iOS. Untuk perangkat fisik, gunakan endpoint HTTPS yang dapat diakses perangkat atau host LAN yang sengaja diaktifkan pada build debug. Pada Android, izin HTTP cleartext hanya tersedia di build debug.

Lanjut sebagai tamu, buka **Profil**, lalu pilih **Periksa koneksi**. Status **Backend terhubung** berarti endpoint readiness Express merespons dan PostgreSQL tersedia.

```sh
flutter analyze
flutter test
flutter test integration_test/readiness_test.dart -d <device-id> --dart-define=API_BASE_URL=http://<host>:3000
flutter build apk --debug --dart-define=API_BASE_URL=http://10.0.2.2:3000
```

Smoke test perangkat membutuhkan instance Express yang sedang berjalan dan database terisolasi yang sudah dimigrasikan.

## Demo dari Chrome

Jalankan backend dengan `CORS_ORIGIN=http://localhost:8080`. Dari folder ini jalankan:

```sh
flutter run -d chrome --web-hostname localhost --web-port 8080 --dart-define=API_BASE_URL=http://localhost:3000
```

Untuk mengaktifkan Google Maps pada Chrome, aktifkan Maps JavaScript API dan buat key dengan application restriction Websites untuk `http://localhost:8080/*`. Di terminal yang sama, jalankan:

```sh
read -rs "GOOGLE_MAPS_WEB_API_KEY?Tempel API key Google Maps web: "
echo
export GOOGLE_MAPS_WEB_API_KEY
flutter run -d chrome --web-hostname localhost --web-port 8080 \
  --dart-define=API_BASE_URL=http://localhost:3000 \
  --dart-define=GOOGLE_MAPS_ENABLED=true \
  --dart-define=GOOGLE_MAPS_WEB_API_KEY="$GOOGLE_MAPS_WEB_API_KEY"
```

API key web terlihat di browser sehingga harus dibatasi pada situs dan API yang digunakan. Untuk GitHub Pages, tambahkan domain Pages pada pembatasan key dan atur repository variable `GOOGLE_MAPS_WEB_API_KEY`; workflow staging akan mengaktifkan peta saat variabel tersedia. Tanpa variabel, build tetap memakai daftar. Ini tidak mengubah atau mengimpor database server.

Pada jendela dengan lebar lebih dari 500 piksel, aplikasi tampil dalam frame mobile Swapify. Untuk menilai tampilan ponsel tanpa frame, kecilkan viewport atau aktifkan emulasi ponsel di DevTools Chrome.

## Hasil verifikasi Android T01

Pada 17 Desember 2026, emulator `makassar-quest-api36` boot dengan Android API 36 dan ABI `arm64-v8a`. Express berjalan di port host `58430` dan `GET /api/v1/health` dari emulator mengembalikan `200` dengan `db: up` dari database `makassar_quest_test`.

| Perintah | Hasil |
| --- | --- |
| `flutter analyze --no-pub` | Tidak ada temuan |
| `flutter test --no-pub` | 2 tes lulus |
| `flutter build apk --debug --no-pub --dart-define=API_BASE_URL=http://10.0.2.2:58430` | `assembleDebug` selesai dalam 100,2 detik dan menghasilkan APK debug |
| `adb install -r` dan uji tombol di APK hasil build | Instalasi berhasil dan layar menampilkan **Backend terhubung** |
| `flutter test --no-pub integration_test/readiness_test.dart -d emulator-5562 --dart-define=API_BASE_URL=http://10.0.2.2:58430` | 1 integration test lulus di emulator Android |

## Autentikasi T02

Jalankan Express dari branch integrasi dengan database test terisolasi. Flutter memakai Bearer session melalui `/api/v1/auth` dan menyimpannya dengan `flutter_secure_storage`. Form merchant memakai endpoint login yang sama dan memeriksa role dari respons server.

Untuk login Google di Android, siapkan OAuth client Android untuk application ID serta sidik jari debug yang benar. Gunakan OAuth client ID tipe Web sebagai `GOOGLE_SERVER_CLIENT_ID` pada build Flutter dan sebagai `GOOGLE_CLIENT_ID` di server. `GOOGLE_CLIENT_SECRET` hanya dipasang di server. Tombol Google tersedia ketika client ID build ditetapkan.

Gunakan file parameter test di luar repository untuk `API_BASE_URL`, `MQ_TOURIST_TEST_PASSWORD`, dan `MQ_MERCHANT_TEST_PASSWORD`. Isi password dari akun seed sintetis, lalu jalankan:

```sh
flutter test --no-pub integration_test/auth_test.dart -d emulator-5562 --dart-define-from-file=/tmp/mq-auth-test.json
```


## Katalog, Maps, dan demo Coto

Aplikasi memakai daftar katalog saat Maps belum diaktifkan. Untuk menyiapkan Maps di Android, gunakan key Maps SDK for Android yang dibatasi untuk application ID serta sidik jari build yang dipakai. Aplikasi mengambil konfigurasi key dari environment Gradle.

```sh
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:3000 --dart-define=GOOGLE_MAPS_ENABLED=true
```

Set `GOOGLE_MAPS_API_KEY` di environment shell sebelum menjalankan build. Lokasi perkiraan diminta saat wisatawan memilihnya di Discovery. Titik sintetis tidak ditampilkan di peta; data riset merupakan titik perkiraan yang masih perlu diverifikasi.

Dari root monorepo, jalankan `bash scripts/verify-mvp.sh --android <device-id>` untuk menguji mode tamu, login, check-in manual, klaim, penukaran sebagai merchant, dan pembaruan status dari backend sementara. Untuk penggunaan kamera dan scanner, gunakan foto milik tim serta QR demo di Android. Input kode manual dan galeri juga tersedia.

## Rute dan navigasi web

Di Google Cloud, aktifkan Routes API selain Maps JavaScript API dan izinkan keduanya pada pembatasan API key web. Gunakan localhost atau HTTPS untuk izin lokasi browser. Di Explore, pilih pin lalu **Lihat Rute Mobil**; baca keterangan titik perkiraan dan izinkan akses lokasi di browser. Peta menampilkan rute awal, estimasi jarak dan waktu serta posisi yang diperbarui. Gunakan **Akhiri Navigasi** untuk berhenti atau **Buka di Google Maps** untuk petunjuk belokan.

Aplikasi hanya menghitung rute saat diminta; estimasi dan rute tidak diperbarui otomatis dan tidak ada instruksi suara. Posisi awal dikirim ke Google untuk menghitung rute; aplikasi tidak menyimpan posisi. Navigasi berhenti ketika pengguna meninggalkan peta atau memilih tempat lain. Titik dataset riset bersifat perkiraan; tujuan dengan koordinat pulau tidak memiliki rute darat. Pengujian dengan lokasi perangkat, key dan layanan Routes API nyata tetap diperlukan.
