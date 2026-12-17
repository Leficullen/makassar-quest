# Makassar Quest Flutter

Jalankan `flutter pub get` dari folder ini. Host Android dan iOS sudah tersedia.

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

Dari layar awal, tekan **Periksa koneksi**. Status **Backend terhubung** berarti endpoint readiness Express merespons dan PostgreSQL tersedia.

```sh
flutter analyze
flutter test
flutter test integration_test/readiness_test.dart -d <device-id> --dart-define=API_BASE_URL=http://<host>:3000
flutter build apk --debug --dart-define=API_BASE_URL=http://10.0.2.2:3000
```

Smoke test perangkat membutuhkan instance Express yang sedang berjalan dan database terisolasi yang sudah dimigrasikan.
