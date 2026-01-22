# STTR — Simple Table Tennis Robot

Projeto de um robô lançador de bolas de tênis de mesa (Table Tennis Robot) com:
- Firmware (Arduino/PlatformIO) para controle de servos e motores via Adafruit Motor Shield v2.
- App Flutter para controlar o robô pelo celular (ex.: via Bluetooth/serial, conforme implementação do app).

Este repositório é um monorepo para manter firmware, app e protocolo versionados em conjunto.

## Links rápidos

- Manual de uso (App + Firmware): **[docs/manual.md](docs/manual.md)**
- App (dev + releases): [app/README.md](app/README.md)
- Firmware (fonte): [firmware/src/sttr-firmware.ino](firmware/src/sttr-firmware.ino)

No manual também há um resumo de **ligações/pinout** (servos, Bluetooth, LED e sensor): [docs/manual.md](docs/manual.md)
E também a **lista de materiais (BOM)**: [docs/manual.md](docs/manual.md)

## Principais funcionalidades

### App (Flutter)

- Conexão Bluetooth clássico com dispositivos pareados.
- Controles em tempo real: TopSpin, BackSpin, Reservatório, Ângulo da base e Oscilação.
- Treinos:
	- Básicos (Drive/Loop/Push)
	- Combinados (padrões F/C/B) e modo aleatório
	- Encerramento por repetições (contagem de bolas) ou por tempo
  - Toggle para manter rodas ligadas ao finalizar
  - Delay de partida do reservatório (rodas aceleram antes da 1ª bola)
	- Editor de treino com **persistência local** das preferências do usuário

### Firmware (Arduino/PlatformIO)

- Parser de comandos via Bluetooth serial.
- Controle de motores (TopSpin/BackSpin) com escala 0.00–10.00 (passo 0.25).
- Controle de servos: base (ângulo/oscilação) e reservatório.
- Treino combinado (modo `T<num>;`) alternando a base a cada bola detectada.
- Telemetria em tempo real (níveis, ângulo, reservatório, oscilação, contagem de bolas).
- Taxa de lançamento ajustável via reservatório (referência: ~15 a ~75 bolas/min; detalhes e medições em [docs/manual.md](docs/manual.md)).
- LED RGB de status (ligado / BT conectado / rodas / rodas+reservatório).

## Screenshots

<table>
  <tr>
    <td align="center">
      <strong>Home (Controle)</strong><br/>
      <img src="docs/images/control.png" width="220" alt="Tela Home/Controle"/>
    </td>
    <td align="center">
      <strong>Treinos</strong><br/>
      <img src="docs/images/trainings.png" width="220" alt="Tela de Treinos"/>
    </td>
  </tr>
  <tr>
    <td align="center">
      <strong>Editar treino</strong><br/>
      <img src="docs/images/edit_drill.png" width="220" alt="Editor de treino"/>
    </td>
    <td align="center">
      <strong>Info</strong><br/>
      <img src="docs/images/info.png" width="220" alt="Tela de Info"/>
    </td>
  </tr>
</table>

## Estrutura do repositório

- `app/` — Aplicativo Flutter (controller)
- `firmware/` — Firmware PlatformIO (Arduino Uno + Motor Shield v2)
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

- **Alimentação dos servos (Motor Shield v2):** por padrão, o shield alimenta SERVO1/SERVO2 pelo 5V do Arduino. No robô, a trilha foi **cortada** e os servos devem ser alimentados por **5V externo regulado** (com GND comum). Detalhes em [docs/manual.md](docs/manual.md).
- **Ruído nos motores DC:** solde os **capacitores de supressão** (quando fornecidos com o motor) **em paralelo nos terminais** para reduzir EMI/interferência, conforme FAQ da Adafruit. Detalhes em [docs/manual.md](docs/manual.md).
- **Distribuição de 5V:** são necessários **3 pontos de 5V** (Bluetooth + Breakbeam emissor + Breakbeam receptor). Como o shield expõe só 1 ponto “fácil” de 5V, a montagem prevê soldar **pinos macho extras** no header de 5V ao lado do existente e no **VCC do ICSP**. Detalhes em [docs/manual.md](docs/manual.md).
- O repositório contém duas pastas `firmware/` no workspace histórico; a fonte principal é `firmware/` na raiz.
- Este projeto é experimental e evolui conforme os testes no robô.
