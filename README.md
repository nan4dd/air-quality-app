# Kualitas Udara — Flutter

Aplikasi sederhana berbahasa Indonesia untuk mencari kualitas udara kota. Tidak memerlukan API key atau backend sendiri.

## Menjalankan

Gunakan Flutter 3.24.5 / Dart 3.5.4 (versi yang telah diverifikasi).

```sh
flutter pub get
flutter analyze
flutter test --concurrency=1
flutter run -d chrome
flutter build web --release --web-renderer html --no-web-resources-cdn
# Sajikan hasil build lewat HTTP, bukan membuka file://:
python3 -m http.server 8080 --directory build/web
# Buka http://localhost:8080/
# Dengan Android SDK, JDK dan perangkat Android tersedia:
flutter build apk --release
```

Buka aplikasi, masukkan kota (misalnya Medan), tekan **Cek kualitas udara** atau tombol search keyboard. **Muat ulang** memperbarui kota dari pencarian terakhir, bukan teks yang belum dikirim. **Coba lagi** mengulang permintaan gagal terakhir. Kota terakhir yang berhasil disimpan dan dimuat ulang dari API saat aplikasi dibuka kembali.

## Tiga kriteria tugas

1. **REST API publik** — `lib/air_service.dart`: `http.Client` → geocoding Open-Meteo → endpoint Air Quality dengan `current=us_aqi`. JSON diperiksa; timeout, koneksi, HTTP dan format salah menghasilkan pesan yang dapat dipulihkan. Tidak ada nilai AQI contoh/fallback dalam aplikasi.
2. **Asinkron / FutureBuilder** — `lib/main.dart`: future dibuat ketika submit/restore/retry/refresh, tidak di `build`. FutureBuilder menampilkan loading, success, error. Data hasil lama disembunyikan saat request baru berjalan.
3. **Penyimpanan lokal SharedPreferences** — `lib/main.dart`: key `last_city`, hanya kota hasil sukses disimpan. Cold start mengembalikan input lalu mengambil data aktual. SQLite tidak dipakai karena alternatif, bukan kewajiban tambahan.

`test/air_service_test.dart` menguji parser, kategori boundary, request, kota tidak ditemukan dan kegagalan. `test/widget_test.dart` menguji input kosong, loading → success, simpan/restore, error → retry → recovery dan refresh menggunakan respons deterministik khusus pengujian, bukan data produksi.

## Sumber dan batasan

- Geocoding: https://geocoding-api.open-meteo.com/v1/search?name=Medan&count=1&language=id&format=json
- Dokumentasi: https://open-meteo.com/en/docs/geocoding-api (GeoNames).
- Air Quality: https://air-quality-api.open-meteo.com/v1/air-quality?latitude=3.59&longitude=98.67&current=us_aqi&timezone=auto
- Dokumentasi dan atribusi: https://open-meteo.com/en/docs/air-quality-api — CAMS ENSEMBLE / Open-Meteo, CC BY 4.0.

US AQI bukan ISPU Indonesia. Data merupakan hasil pemodelan CAMS/Open-Meteo, bukan sensor stasiun langsung. Waktu dan zona mengikuti respons model, bukan waktu ponsel. Ambang: 0–50 baik, >50–100 sedang, >100–150 sensitif, >150–200 tidak sehat, >200–300 sangat tidak sehat, >300 berbahaya. Hasil geocoding pertama dipilih; nama kota ambigu mungkin memerlukan wilayah. Aplikasi ini untuk tugas, bukan nasihat medis atau peringatan resmi. Layanan publik memerlukan internet dan dapat timeout/rate limit.

## Status verifikasi

Verifikasi nyata pada Flutter 3.24.5 / Dart 3.5.4:

- `flutter pub get`: berhasil; `pubspec.lock` disertakan untuk versi dependensi yang diuji.
- `flutter analyze --no-pub`: **No issues found**.
- `flutter test --no-pub --concurrency=1 --reporter expanded`: **19 tes lulus**, termasuk error → retry, persistence, permintaan terbaru menang, dan lebar layar 320 px.
- `flutter build web --release --no-pub --web-renderer html --no-web-resources-cdn`: berhasil. Base HTML `./` memungkinkan penyajian di subdirektori; aset renderer disertakan lokal, tetapi API tetap memerlukan internet.
- Android: `flutter build apk --release --no-pub` **berhasil** pada LightVela dengan JDK 17 dan Android SDK 34. APK `Air-Quality-Revisi.apk`: package `id.coursework.air_quality_checker`, versi `1.0.0` (kode 2), minimum Android API 21, target API 34, permission INTERNET. Signature APK diverifikasi dengan `apksigner` (v1/v2). Build release memakai **sertifikat Android Debug**, cocok untuk tugas/demo, bukan signing produksi atau rilis Play Store. Gradle dibatasi satu worker dan heap 1536 MB.
- **QA Android revisi: Redmi Note 11 (2201117TG), Android 15 — 10 skenario PASS, 1 NOT VERIFIED.** Diuji pada APK kode 2: validasi input kosong, kota tidak ditemukan, Coba lagi, Medan live, Muat ulang Medan, Jakarta via Enter, Jakarta live, penyimpanan kota setelah force-stop/buka ulang, scroll footer portrait, dan tidak adanya copy teknis yang dihapus. Hash APK terpasang sama persis dengan file penyerahan. Offline native belum diuji agar jaringan exit-node Redmi tidak terganggu; jangan menyimpulkan perilaku offline Android dari pengujian web/unit. Bukti kasus, screenshot, dan XML terdapat dalam paket QA Android.

Log audit pendamping: `recovery-analyze.log`, `recovery-tests-final.log`, `recovery-web-build.log`, dan `WORKER-RECOVERY.md` pada folder review penyerahan. Pengujian browser dan pengemasan akhir dicatat terpisah oleh reviewer.
