# achieve_sphere

A new Flutter project.

## Calorie scanner build notes

The calorie tracker can scan meals with an OpenAI vision-capable model. Pass
your API key at build or run time:

```powershell
flutter run --dart-define=OPENAI_API_KEY=your_key_here
```

To build the Android APK:

```powershell
flutter clean
flutter pub get
flutter build apk --release --dart-define=OPENAI_API_KEY=your_key_here
```

Rename the release APK for submission:

```powershell
New-Item -ItemType Directory -Force -Path output
Copy-Item build\app\outputs\flutter-apk\app-release.apk output\app2_1.apk
Copy-Item output\app2_1.apk "$env:USERPROFILE\Desktop\app2_1.apk"
```

## Getting Started

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Learn Flutter](https://docs.flutter.dev/get-started/learn-flutter)
- [Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Flutter learning resources](https://docs.flutter.dev/reference/learning-resources)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.
