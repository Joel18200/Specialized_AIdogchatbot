# PawAI — Dog Chatbot

Flutter chatbot prototype using Provider for state and Hive for dog profiles, messages and chat sessions. Startup initializes local storage and loads environment configuration.

## Development setup

```bash
flutter pub get
flutter run
```

`lib/main.dart` expects local environment configuration at `assets/.env`. Never commit real API keys or distribute them inside a Flutter asset: bundled secrets can be extracted. For a production deployment, make authenticated AI requests through a server-side service instead.

A new Flutter project.

## Getting Started

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Lab: Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Cookbook: Useful Flutter samples](https://docs.flutter.dev/cookbook)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.
