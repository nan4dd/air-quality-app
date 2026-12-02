# Kualitas Udara

## Cara menjalankan

Gunakan Flutter 3.24.5 / Dart 3.5.4.

```sh
git clone https://github.com/nan4dd/air-quality-app.git
cd air-quality-app
flutter pub get
```

### Web

```sh
flutter run -d chrome
```

### Android

Hubungkan HP dengan USB debugging aktif atau jalankan emulator, lalu:

```sh
flutter run
```

Untuk membuat APK:

```sh
flutter build apk --release
```

APK tersedia di `build/app/outputs/flutter-apk/app-release.apk`.
