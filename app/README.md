# STTRobot

A Simple Table Tennis Robot.

## Versionamento (Android/iOS)

- A versão principal do app fica em `version:` no `pubspec.yaml`.
- No Android, `versionName` e `versionCode` são derivados dessa versão (ou podem ser sobrescritos no build com flags).

## Fluxo de trabalho

### Local (dev)

Objetivo: iterar rápido e testar no celular.

1) Gerar APK de debug e instalar:

```bash
flutter build apk
```

O APK fica em `build/app/outputs/flutter-apk/app-debug.apk`.

2) (Opcional) Gerar release local para um teste mais fiel ao “produção”:

```bash
flutter build apk --release
```

### Produção (tag + release + APK automáticos)

Objetivo: quando um PR entra na `main`, gerar automaticamente uma tag semver, criar a Release e anexar o `app-release.apk`.

Como funciona:

1) Abra um PR com suas mudanças em `app/**`.
2) No template do PR, marque exatamente uma opção em `tipo:`:
	- `marco-no-projeto` → incrementa **major**
	- `nova-feature` → incrementa **minor**
	- `bug-fix` → incrementa **patch**
3) Faça merge (merge commit) do PR na `main`.

O GitHub Actions executa o pipeline e:
- calcula a próxima tag (ex.: `v1.2.3`),
- cria a tag e a Release,
- builda `flutter build apk --release`,
- anexa `app/build/app/outputs/flutter-apk/app-release.apk` nos Assets da Release.

Observação (GitHub Actions): para conseguir criar tag e Release automaticamente, o repositório precisa estar com **Workflow permissions** em **Read and write permissions**.

Arquivos relacionados:
- Template do PR: `.github/pull_request_template.md`
- Pipeline: `.github/workflows/app-release-apk.yml`
