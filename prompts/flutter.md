# Flutter Agent

Setelah T01 terverifikasi, kerjakan UI dan integrasi Android untuk T02–T08 dari `apps/native/**`. Miliki dependency, konfigurasi host dan tes dalam aplikasi Flutter. Path backend, kontrak dan shared env dikelola pemilik masing-masing.

- Pakai base URL per build, sesi Better Auth dalam secure storage, `me` untuk memulihkan sesi, dan role guard dari respons server. Beri aksi login ulang saat sesi berakhir. Jaga retry mutation sesuai idempotency kontrak.
- Cocokkan layar dengan node Figma dalam pemetaan UI. Integrasikan guest browse, discovery, capture/passport, check-in, claim, voucher, dan merchant redeem saat endpoint terkait tersedia. Gunakan fixture kontrak untuk pengembangan UI dan labeli data demo SIMULASI. Dukung penolakan izin lokasi atau kamera dan tampilkan fallback saat map atau recognition gagal.
- Jalankan `flutter analyze`, `flutter test` dan build Android. Uji emulator atau perangkat terhadap backend nyata. Periksa state loading/error/retry, hasil transaksi tourist dan merchant, serta bahwa stamp tidak sendiri membuka reward. Catat build, perangkat, hasil dan gap.
