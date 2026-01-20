# Manual de Uso — STTR (App + Firmware)

Este manual descreve como preparar o hardware, instalar app/firmware e operar as funcionalidades principais.

Voltar ao README: [../README.md](../README.md)

---

## 1) Visão geral

O sistema é composto por:

- **Firmware** (Arduino/PlatformIO) controlando motores/servos e publicando telemetria via Bluetooth serial.
- **App Flutter** enviando comandos e exibindo estado/telemetria em tempo real.

Arquivos principais:

- Firmware: [../firmware/src/sttr-firmware.ino](../firmware/src/sttr-firmware.ino)
- App (Home/controle): [../app/lib/pages/control_page.dart](../app/lib/pages/control_page.dart)
- App (Treinos): [../app/lib/pages/trainings_page.dart](../app/lib/pages/trainings_page.dart)

---

## 2) Pré-requisitos

### Hardware (referência)

- Arduino Uno (ou compatível)
- Adafruit Motor Shield v2
- 2x motores DC (TopSpin e BackSpin)
- 2x servos (Base e Reservatório)
- Módulo Bluetooth clássico (ex.: HC-05 / HC-06)
- Sensor de contagem de bolas (pushbutton ou breakbeam) no pino D2/INT0

### Software

- App: Flutter SDK (stable) + Android SDK + Java 17
- Firmware: PlatformIO (VS Code recomendado)

---

## 3) Instalação

### 3.1) Firmware (upload)

1. Abra a pasta [../firmware/](../firmware/) no VS Code com PlatformIO.
2. Faça **Build** e depois **Upload**.

Opcional via terminal:

```bash
cd firmware
pio run -t upload
```

### 3.2) App (Android)

```bash
cd app
flutter pub get
flutter run
```

Gerar APK (release):

```bash
cd app
flutter build apk --release
```

---

## 4) Pareamento Bluetooth (Android)

1. Android: **Configurações → Bluetooth → Parear** com o módulo (HC-05/HC-06).
2. PIN comum: `1234` ou `0000` (depende do módulo).
3. No app, selecione o dispositivo pareado e conecte.

---

## 5) Uso do app

### 5.1) Tela de controle (Home)

Fluxo típico:

1. Conecte ao robô.
2. Ajuste TopSpin e BackSpin.
3. Ajuste Reservatório.
4. Ajuste a Base (ângulo) e/ou ative Oscilação.

Observações importantes:

- Níveis de spin no firmware vão de **0.00** (desligado) até **10.00**, com passo **0.25**.
- Se a oscilação estiver ligada, ela “assume” o controle da base; desligue para posicionamento manual mais preciso.

### 5.2) Tela de Treinos

- Selecione um treino (Drive/Loop/Push ou combinados).
- Escolha modo de encerramento: **Repetições** (por contagem de bolas) ou **Tempo**.
- (Opcional) Desative **Desligar rodas** para manter as rodas ligadas ao finalizar o treino.
- Inicie/Pause.

Observação: ao iniciar o treino, as rodas começam alguns segundos antes do reservatório.

**Editar treino**

- Abra o editor do treino.
- Ajuste os parâmetros (spin/reservatório/oscilação/range).
- Toque em **Salvar**.

O app salva essas predefinições **localmente no aparelho** (persistência), então ao reabrir o app os valores continuam.

---

## 6) Treino combinado (conceito)

O firmware tem um modo de treino combinado que alterna a base conforme um padrão a cada bola detectada:

- `T0;` desliga
- `T1;`..`T12;` ligam padrões (F/C/B)

Os modos suportados e a lógica estão comentados em [../firmware/src/sttr-firmware.ino](../firmware/src/sttr-firmware.ino).

---

## 7) Referência de comandos e telemetria (Firmware)

Baseado no parser do firmware em [../firmware/src/sttr-firmware.ino](../firmware/src/sttr-firmware.ino).

### 7.1) Comandos (App → Firmware)

Comandos de 1 caractere:

- `A` — TopSpin +0.25
- `B` — TopSpin -0.25
- `Z` — BackSpin +0.25
- `D` — BackSpin -0.25
- `E` — Liga/desliga reservatório
- `F` — Aumenta velocidade do reservatório (10% por passo)
- `G` — Diminui velocidade do reservatório (10% por passo)
- `p` — Para somente o reservatório (mantém rodas)
- `I` — Base para a direita (passo de 2°)
- `J` — Base para a esquerda (passo de 2°)
- `K` — Liga/desliga oscilação
- `L` — Aumenta frequência da oscilação
- `M` — Diminui frequência da oscilação
- `u` — Diminui mínimo do range (passo 2°)
- `v` — Aumenta mínimo do range (passo 2°)
- `w` — Aumenta máximo do range (passo 2°)
- `x` — Diminui máximo do range (passo 2°)
- `H` — Parada de emergência (reseta motores/servos/estado crítico)
- `?` — Envia telemetria completa (status)

Comandos com número e terminador `;`:

- `R<num>;` — Define alvo de repetições (contagem de bolas)
- `T<num>;` — Define modo de treino combinado (0..12)
- `Vt1,b1,t2,b2,t3,b3;` — Define sequência de spin por bola (valores 0..40 steps, onde 1 step = 0.25)
- `U0;` / `U1;` — Desabilita/habilita spin aleatório por bola (usa os presets enviados em `V...;`)
- `y0;` / `y1;` — Não desliga / desliga rodas ao final do treino

### 7.2) Telemetria (Firmware → App)

O firmware envia mensagens no formato `*...*`:

- `*N<valor>*` — TopSpin (ex.: `*N2.75*`)
- `*O<valor>*` — BackSpin
- `*P<pct>%*` — Reservatório em % (ex.: `*P80%*` ou `*P0%*` desligado)
- `*Q<graus>*` — Ângulo da base (ex.: `*Q90*`)
- `*R<pct>%*` — Oscilação em % (ex.: `*R30%*` ou `*R0%*` desligada)
- `*S0*` / `*S1*` — Oscilação desligada/ligada
- `*W<min>,<max>*` — Range min/max da oscilação (ex.: `*W70,110*`)
- `*C<num>*` — Contagem de bolas (modo repetições)
- `*C_DONE*` — Sinaliza que o alvo de repetições foi atingido

---

## 8) LED RGB de status (opcional)

Estados exibidos pelo LED RGB:

- **Verde**: robô ligado
- **Azul**: Bluetooth conectado (via pino STATE do módulo)
- **Amarelo**: rodas em execução
- **Vermelho**: rodas + reservatório em execução

Padrões no firmware:

- LED RGB em pinos PWM 3/5/6 (ajustável no código).
- Pino **STATE** do módulo BT em **A2 (digital 16)**.

---

## 9) Troubleshooting

- Não conecta:
  - Confirme pareamento no Android e selecione o dispositivo correto no app.
- Motores não giram:
  - Nível `0.00` significa desligado; aumente gradualmente (passo 0.25).
- Base não centraliza em 90°:
  - Ajuste `SERVO_BASE_TRIM_GRAUS` no firmware.
