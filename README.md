# STTR — Simple Table Tennis Robot

Projeto de um robô lançador de bolas de tênis de mesa (Table Tennis Robot) com:
- Firmware (Arduino/PlatformIO) para controle de servos e motores via Adafruit Motor Shield v2.
- App Flutter para controlar o robô pelo celular (ex.: via Bluetooth/serial, conforme implementação do app).

Este repositório é um monorepo para manter firmware, app e protocolo versionados em conjunto.

## Estrutura do repositório

- `app/` — Aplicativo Flutter (controller)
- `firmware/` — Firmware PlatformIO (Arduino Uno + Motor Shield v2)
- `protocol/` — Especificação de comandos/telemetria entre app e firmware
- `docs/` — Notas e assets do projeto

## Requisitos

- **App**: Flutter SDK (canal stable) + Android SDK/Java 17
- **Firmware**: PlatformIO (VS Code recomendado)

## Começando

### App (desenvolvimento)

```bash
cd app
flutter pub get
flutter run
```

Para gerar um APK local (debug):

```bash
cd app
flutter build apk
```

### Firmware (desenvolvimento)

Abra `firmware/` no VS Code com PlatformIO e use:
- **Build** / **Upload** pela UI do PlatformIO, ou
- `pio run` / `pio run -t upload`

## Releases do app (produção)

O fluxo de build local (dev) e de produção (tag + release + APK automáticos via PR) está documentado em `app/README.md`.

Resumo do fluxo de produção:
- Abra PR com mudanças em `app/**`
- Marque o `tipo` no template do PR (`marco-no-projeto`, `nova-feature` ou `bug-fix`)
- Faça merge (merge commit) na `main`
- A pipeline cria tag/Release e anexa o `app-release.apk` nos Assets da Release

## Notas

- O repositório contém duas pastas `firmware/` no workspace histórico; a fonte principal é `firmware/` na raiz.
- Este projeto é experimental e evolui conforme os testes no robô.
