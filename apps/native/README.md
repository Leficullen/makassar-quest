# Makassar Quest Flutter

Jalankan `flutter pub get` dari folder ini. Host Android dan iOS sudah tersedia.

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
