# ping_pong_bot_app

A new Flutter project.

## Versionamento (Android/iOS)

- A versão principal do app fica em `version:` no `pubspec.yaml`.
- No Android, `versionName` e `versionCode` são derivados dessa versão (ou podem ser sobrescritos no build com flags).

### Build local com build number automático

Gera um APK release usando:
- `build-name`: última tag `vX.Y.Z` (se existir), senão o `version:` do `pubspec.yaml`
- `build-number`: contagem de commits do git

```bash
bash tooling/build_apk.sh
```

Saída: `build/app/outputs/flutter-apk/app-release.apk`


## Getting Started

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Lab: Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Cookbook: Useful Flutter samples](https://docs.flutter.dev/cookbook)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.
