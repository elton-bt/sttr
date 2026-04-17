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

### Taxa de lançamento (bolas por minuto)

A taxa de lançamento depende principalmente da **velocidade do servo do reservatório** (ajuste em % no app/firmware, em passos de 10%). Os valores abaixo foram medidos no seu robô para 10–40% e o restante é uma **estimativa linear** (marcada como “estimado”) para referência.

| Reservatório | Bolas/min | Tipo |
|---:|---:|---|
| 10% | 15 | medido |
| 20% | 25 | medido |
| 30% | 30 | medido |
| 40% | 35 | medido |
| 50% | ~42 | estimado |
| 60% | ~48 | estimado |
| 70% | ~55 | estimado |
| 80% | ~62 | estimado |
| 90% | ~68 | estimado |
| 100% | ~75 | estimado |

Faixa (referência): **mínimo ~15 bolas/min (10%)** e **máximo ~75 bolas/min (100%, estimado)**.

Observação: o valor real pode variar com tipo/estado das bolas, atrito do disco/tubo, alinhamento do breakbeam e tensão de alimentação.

---

## 2) Pré-requisitos

### Hardware (referência)

- Arduino Uno (ou compatível)
- Adafruit Motor Shield v2
- 2x motores DC RS-385 (TopSpin e BackSpin)
- 2x servos (Base e Reservatório)
- Módulo Bluetooth clássico (ex.: HC-05 / HC-06)
- Sensor de contagem de bolas (pushbutton ou breakbeam) no pino D2/INT0

### Lista de Materiais (BOM)

Esta BOM é uma lista prática dos itens usados no robô, separada em **Eletrônica** e **Estrutural**, com links de compra/referência.

#### Eletrônica

| Item | Qtde | Observações | Link |
|---|---:|---|---|
| Arduino Uno (compatível) | 1 | Controle principal | https://pt.aliexpress.com/item/1005006141787022.html?spm=a2g0o.order_list.order_list_main.43.7e6acaa42xAwwU&gatewayAdapt=glo2bra |
| Adafruit Motor Shield v2 (ou compatível) | 1 | Controle de motores DC + headers de servo | https://pt.aliexpress.com/item/1896823018.html?spm=a2g0o.order_list.order_list_main.63.2c8acaa4doZibs&gatewayAdapt=glo2bra |
| Módulo Bluetooth HC-05 (6 pinos) | 1 | Comunicação com o app | https://pt.aliexpress.com/item/1005006186406885.html?spm=a2g0o.productlist.main.1.2219ae0auAwUOo&algo_pvid=ef6e22ca-6023-427d-a020-118f1ca246d9&algo_exp_id=ef6e22ca-6023-427d-a020-118f1ca246d9-0&pdp_ext_f=%7B%22order%22%3A%22363%22%2C%22spu_best_type%22%3A%22service%22%2C%22eval%22%3A%221%22%2C%22fromPage%22%3A%22search%22%7D&pdp_npi=6%40dis%21BRL%2144.50%2114.25%21%21%2153.99%2117.29%21%402101e2b617691073501762183ebba4%2112000036184498974%21sea%21BR%21901568878%21X%211%210%21n_tag%3A-29919%3Bd%3A66c7211%3Bm03_new_user%3A-29895&curPageLogUid=s4kzy7HfiEzT&utparam-url=scene%3Asearch%7Cquery_from%3A%7Cx_object_id%3A1005006186406885%7C_p_origin_prod%3A |
| Servo MG996R 180° (base) | 1 | Servo de posição para giro horizontal | https://pt.aliexpress.com/item/1005009497648073.html?spm=a2g0o.order_list.order_list_main.48.7e6acaa42xAwwU&gatewayAdapt=glo2bra |
| Servo MG996R 360° (reservatório) | 1 | Servo contínuo para disco alimentador | https://pt.aliexpress.com/item/1005009497648073.html?spm=a2g0o.order_list.order_list_main.48.7e6acaa42xAwwU&gatewayAdapt=glo2bra |
| Motores DC RS-385 (rodas) | 2 | TopSpin e BackSpin | https://pt.aliexpress.com/item/1005008490238405.html?spm=a2g0o.order_list.order_list_main.27.6d5bcaa4NB5VsF&gatewayAdapt=glo2bra |
| Sensor IR Breakbeam (par emissor + receptor) | 1 | Detecção/contagem de bolas no tubo | https://pt.aliexpress.com/item/1005010588411144.html?spm=a2g0o.order_list.order_list_main.38.7e6acaa42xAwwU&gatewayAdapt=glo2bra |
| Módulo LED RGB | 1 | LED de status (R/G/B) | https://pt.aliexpress.com/item/1005009120503182.html?spm=a2g0o.detail.pcDetailTopMoreOtherSeller.1.63c7V01XV01X7c&gps-id=pcDetailTopMoreOtherSeller&scm=1007.40050.354490.0&scm_id=1007.40050.354490.0&scm-url=1007.40050.354490.0&pvid=1470961d-a52e-4c6c-a8d3-b6388dd64343&_t=gps-id:pcDetailTopMoreOtherSeller,scm-url:1007.40050.354490.0,pvid:1470961d-a52e-4c6c-a8d3-b6388dd64343,tpp_buckets:668%232846%238113%231998&pdp_ext_f=%7B%22order%22%3A%225%22%2C%22eval%22%3A%221%22%2C%22sceneId%22%3A%2230050%22%2C%22fromPage%22%3A%22recommend%22%7D&pdp_npi=6%40dis%21BRL%210.69%210.69%21%21%210.12%210.12%21%402101eee917691076076206972e7f9b%2112000047985974955%21rec%21BR%21901568878%21X%211%210%21n_tag%3A-29919%3Bd%3A66c7211%3Bm03_new_user%3A-29895&utparam-url=scene%3ApcDetailTopMoreOtherSeller%7Cquery_from%3A%7Cx_object_id%3A1005009120503182%7C_p_origin_prod%3A |
| Fonte de alimentação dupla 30W (D-30A 5V + 12V) | 1 | 12V para motores e 5V para lógica/servos (conforme montagem) | https://pt.aliexpress.com/item/1005006766879800.html?spm=a2g0o.order_list.order_list_main.58.2c8acaa4doZibs&gatewayAdapt=glo2bra |
| Capacitor cerâmico 100 nF (0.1 µF) | 2 | Supressão EMI: entre terminais (+) e (−) de cada motor RS-385 | — |
| Capacitor cerâmico 10 nF (0.01 µF) | 4 | Supressão EMI: terminais → carcaça de cada motor RS-385 (2 por motor) | — |

#### Estrutural

| Item | Qtde | Observações | Link |
|---|---:|---|---|
| Filamento PETG (impressão 3D) | 1 | Peças impressas do robô | https://www.mercadolivre.com.br/voolt3d-filamento-petg-hf-high-fluidity-branco-dental-premium-1kg/p/MLB33188175?pdp_filters=item_id:MLB5194663424 |
| MDF 3mm | 1 | Estruturas/chapas | https://www.leomadeiras.com.br/p/10280127/mdf-branco-pintado-3mm-2750x1850mm-1-face-eucatex?srsltid=AfmBOooFdjEVUksWV7RH80SShwAVqoKACn4cs3HmPEGHqhVsQ-wKRk0K#wrapper |
| MDF 6mm | 1 | Estruturas/chapas | https://www.leomadeiras.com.br/p/10280067/mdf-branco-pintado-6mm-2750x1850mm-1-face-eucatex#wrapper |
| PETG (reservatório) | 1 | Material do reservatório | https://www.amazon.com.br/dp/B0C59GLHHX/ref=olp-opf-redir?aod=1&pd_rd_w=Vi2bG&content-id=amzn1.sym.b1d55d73-5f69-473d-a3f9-8406ebb9640d&pf_rd_p=b1d55d73-5f69-473d-a3f9-8406ebb9640d&pf_rd_r=42NQP7YC3YQCPVPXSZXY&pd_rd_wg=RKoqj&pd_rd_r=43da01c0-7233-43f6-93f6-1b0eb90db07f&pd_rd_i=B0C59GLHHX&ref_=pd_bap_d_grid_rp_0_1_ec_sbo |
| Kit parafusos M3 + porcas e arruelas | 1 | Fixação geral (ver detalhamento abaixo) | https://pt.aliexpress.com/item/1005009911287783.html?spm=a2g0o.order_list.order_list_main.17.9772caa4OZA1XP&gatewayAdapt=glo2bra |
| Parafuso allen sem cabeça M4×4 | 4 | Fixação das rodas ao eixo do motor | https://pt.aliexpress.com/item/1005005038804395.html?spm=a2g0o.order_list.order_list_main.88.2c8acaa4doZibs&gatewayAdapt=glo2bra |
| Tomada de painel p/ fonte (AC-01A) | 1 | Entrada AC na caixa/montagem | https://pt.aliexpress.com/item/1005006361356458.html?spm=a2g0o.order_list.order_list_main.33.7e6acaa42xAwwU&gatewayAdapt=glo2bra |

##### Detalhamento dos parafusos

| Parafuso | Qtde | Posição / Uso |
|---|---:|---|
| M3×8 | 3 | Disco ao suporte do disco |
| M3×30 | 1 | Suporte do disco ao servo do reservatório |
| M3×8 + porca | 3 | Tubo de entrada ao tubo de saída |
| M3×20 | 1 | Tubo de entrada ao servo da base |
| M3×20 + porca e arruela | 4 | Servo da base |
| M3×8 | 4 | Suporte do motor ao tubo de saída |
| M3×30 + porca | 4 | Laterais do suporte do motor |
| M3×12 | 2 | Sensor IR ao tubo de saída |
| M3×20 + porca e arruela | 4 | Servo do reservatório |
| M3×12 + porca | 2 | Base do reservatório ao tubo de entrada |
| M3×8 + porca | 2 | Logo e proteção de queda de bola ao PETG do reservatório |
| M4×4 allen sem cabeça | 4 | Rodas ao eixo do motor |
| Terminais engate fêmea | 5 | Conexões rápidas | https://www.proelis.com.br/terminal-engate-femea-ef4228-crimper.php |
| Terminais olhal | 7 | Conexões em parafuso/borne | https://www.mundoeletrico.com.br/produto/65a1927bc1121b138bbc50ad/terminal-olhal-1-5-2-5mm-m5-c-100-pcs-ol2310?gad_source=1&gad_campaignid=22437994444&gclid=EAIaIQobChMIqqLX2umfkgMVzmdIAB3uAjHYEAQYAiABEgLbnPD_BwE |
| Kit cabos Dupont (jumpers) | 1 | Prototipagem/ligação de sinais | https://www.mercadolivre.com.br/kit-cabo-jumper-macho-macho--macho-femea--femea-femea-120x/up/MLBU2299178999?pdp_filters=item_id:MLB3626514181&matt_tool=76467042&matt_internal_campaign_id=352567815&matt_word=&matt_source=google&matt_campaign_id=22060114741&matt_ad_group_id=179768890499&matt_match_type=&matt_network=g&matt_device=c&matt_creative=752099105674&matt_keyword=&matt_ad_position=&matt_ad_type=pla&matt_merchant_id=549605439&matt_product_id=MLB3626514181&matt_product_partition_id=2419768794189&matt_target_id=pla-2419768794189&cq_src=google_ads&cq_cmp=22060114741&cq_net=g&cq_plt=gp&cq_med=pla&gad_source=1&gad_campaignid=22060114741&gclid=EAIaIQobChMIn_KF8OmfkgMV6GJIAB0kVReJEAQYAiABEgJcTPD_BwE |

### Alimentação dos servos no Motor Shield v2 (IMPORTANTE)

Por padrão, no **Adafruit Motor Shield v2**, os conectores de servo (SERVO1/SERVO2) são alimentados pelo **5V do Arduino** (via regulador do próprio Arduino). Em projetos com servos mais “pesados” (ex.: MG996R), isso pode causar **quedas de tensão**, **reset do Arduino** e **instabilidade** quando o servo demanda picos de corrente.

Neste robô, a solução adotada (e recomendada pela Adafruit) é:

- **Cortar a trilha (“trace”) de alimentação de servo** do Motor Shield v2 que liga o 5V do Arduino ao barramento de servos.
- **Alimentar os servos com uma fonte 5V externa regulada** dedicada.
- **Manter o GND em comum** entre Arduino, Motor Shield e a fonte 5V dos servos.

Diagrama (visão lógica):

```text
Padrão (default do shield):
  5V do Arduino  ───────────────► barramento SERVO ─► SERVO1/SERVO2

Modificado (como no robô / recomendado p/ servos fortes):
  5V do Arduino  ───────X (trilha cortada)
  +5V externo    ───────────────► barramento SERVO ─► SERVO1/SERVO2
  GND externo    ───────────────► GND comum (Arduino + Shield)
```

Referências oficiais da Adafruit (com fotos do ponto de corte e do conector de alimentação do servo):

- https://learn.adafruit.com/adafruit-motor-shield-v2-for-arduino/powering-motors
- https://learn.adafruit.com/adafruit-motor-shield-v2-for-arduino

### Motores DC: capacitores de supressão de ruído (recomendado)

Motores DC com escovas geram **ruído elétrico (EMI)** que pode causar leituras erradas de sensores, interferência no Bluetooth/serial e resets aleatórios. A Adafruit recomenda usar **capacitores cerâmicos** diretamente nos terminais do motor.

Para os motores **RS-385**, solde **3 capacitores cerâmicos por motor** (o mais próximo possível do motor):

| Capacitor | Ligação | Valor |
|---|---|---|
| C1 | Terminal (+) ↔ Terminal (−) | 100 nF (0.1 µF) |
| C2 | Terminal (+) ↔ Carcaça metálica | 10 nF (0.01 µF) |
| C3 | Terminal (−) ↔ Carcaça metálica | 10 nF (0.01 µF) |

```text
         Motor DC RS-385

         ┌─────────────┐
    (+) ─┤             ├─ (−)
         │  ┌───────┐  │
    ┌────┼──┤ C1    ├──┼────┐
    │    │  │100 nF │  │    │
    │    │  └───────┘  │    │
    │    │             │    │
    │    └──────┬──────┘    │
    │           │ carcaça   │
    │     ┌────┴────┐      │
    │     │         │      │
    ├─C2──┤  10 nF  │      │
    │     │         │      │
    │     │         ├──C3──┤
    │     │  10 nF  │      │
    │     └─────────┘      │
    │                      │
   (+)                    (−)
```

Referência (FAQ da Adafruit):

- https://learn.adafruit.com/adafruit-motor-shield-v2-for-arduino/faq

### Distribuição de 5V e GND (3 pontos de VCC + 1 GND extra)

Além dos servos (que no robô usam **5V externo dedicado**), ainda há periféricos que precisam de **5V**. Na prática, são necessários **3 pontos de 5V** e **1 ponto extra de GND**:

- 5V 1× para o **módulo Bluetooth**
- 5V 1× para o **IR Breakbeam — emissor (TX)**
- 5V 1× para o **IR Breakbeam — receptor (RX)**
- GND 1× extra para o **IR Breakbeam — receptor (RX)**

O Motor Shield v2 normalmente expõe **apenas 1 ponto “fácil” de 5V** no conjunto de headers de alimentação. Para evitar “gambiarras” com emendas no mesmo fio, a montagem do robô prevê adicionar **dois pontos extras de 5V e um de GND** soldando barras de pinos macho no shield:

1) **Header de 5V ao lado do conector já existente**: solde uma **barra de pinos macho** no header de **5V** que fica ao lado do que já vem com barra fêmea, para ter mais uma saída de 5V/GND.

2) **VCC e GND no conector ICSP**: solde uma **barra de pinos macho** nos pinos **VCC (5V)** e **GND** do conector **ICSP** (no shield/stack com o Arduino). O ICSP do Arduino Uno possui pinos **VCC** (5V) e **GND**, úteis como pontos adicionais de distribuição.

> **Sugestão de uso do ICSP:** como o sensor IR Breakbeam (receptor) possui apenas 2 fios (VCC e GND), ele é o candidato ideal para ser conectado nos pinos do ICSP, liberando os headers de alimentação para os demais periféricos.

Diagrama (conceitual):

```text
Motor Shield v2 (topo) / Arduino Uno

  [5V/GND header]      -> Bluetooth
  [5V/GND header]      -> Breakbeam TX — emissor (apenas VCC)
  [ICSP: VCC + GND]    -> Breakbeam RX — receptor (VCC + GND)

Importante: todos compartilham o mesmo GND.
```

### Ligações (servos, Bluetooth, LED e sensores)

As ligações abaixo refletem o que está configurado no firmware em [../firmware/src/sttr-firmware.ino](../firmware/src/sttr-firmware.ino).

| Componente | Ligação no Arduino/Motor Shield v2 | Observações |
|---|---|---|
| Motor DC **TopSpin** | Shield **M1** (`getMotor(1)`) | Conectar nos bornes do canal M1 |
| Motor DC **BackSpin** | Shield **M2** (`getMotor(2)`) | Conectar nos bornes do canal M2 |
| Servo **Base** (MG996R 180°) | **D9** (conector de servo do shield) | No firmware: `servoBase.attach(9)` |
| Servo **Reservatório** (MG996R 360°) | **D10** (conector de servo do shield) | No firmware: `servoReservatorio.attach(10)` |
| Bluetooth (ex.: HC-05) — **TXD** | Arduino **A0 / D14** (RX do SoftwareSerial) | No firmware: `SoftwareSerial BTSerial(14, 15)` |
| Bluetooth (ex.: HC-05) — **RXD** | Arduino **A1 / D15** (TX do SoftwareSerial) | Conectar cruzado (TX↔RX) |
| Bluetooth — **STATE** | Arduino **A2 / D16** | No firmware: `BT_STATE_PIN = 16` → o robô lê esse pino para indicar **conectado/desconectado via LED RGB** |
| LED RGB — **R** | Arduino **D3** | No firmware: `LED_PIN_R = 3` |
| LED RGB — **G** | Arduino **D5** | No firmware: `LED_PIN_G = 5` |
| LED RGB — **B** | Arduino **D6** | No firmware: `LED_PIN_B = 6` |
| IR Breakbeam — **saída do receptor (SIG)** | Arduino **D2 (INT0)** | No firmware: `PIN_BOLA = 2`, `INPUT_PULLUP` e interrupção em `FALLING` |

Observação (LED RGB): neste robô foi usado um **módulo pronto** com LED 5mm + resistores SMD e **4 pinos (R, G, B e GND)** — isso caracteriza um módulo **cátodo comum**. Nesse caso:

- Conecte o **pino comum do LED (GND)** no **GND**.
- Os pinos **R/G/B** vão aos pinos PWM do Arduino (D3/D5/D6).
- No firmware, mantenha `LED_COMMON_ANODE = false` (valor atual) para a lógica de PWM ficar correta.

Se você tiver um módulo **ânodo comum** (normalmente o 4º pino é **VCC/5V**, não GND), então o comum vai em **5V** e o firmware deve usar `LED_COMMON_ANODE = true`.

Esquemático ASCII (visão conceitual):

```text
Arduino Uno + Adafruit Motor Shield v2

  Shield M1  ------------------> Motor TopSpin
  Shield M2  ------------------> Motor BackSpin

  D9  (servo header) ----------> Servo Base (sinal)
  D10 (servo header) ----------> Servo Reservatório (sinal)

  A0 / D14  (RX) <-------------- Bluetooth TXD
  A1 / D15  (TX) --------------> Bluetooth RXD
  A2 / D16  <------------------- Bluetooth STATE (usado para status no LED RGB)

  D2 / INT0 <------------------- Breakbeam RX (SIG)

  D3 --------------------------> LED R (com resistor)
  D5 --------------------------> LED G (com resistor)
  D6 --------------------------> LED B (com resistor)
  GND -------------------------> LED comum (cátodo comum)

  5V/GND ----------------------> Bluetooth VCC/GND
  5V/GND ----------------------> Breakbeam TX (emissor) VCC/GND
  5V/GND ----------------------> Breakbeam RX (receptor) VCC/GND
  (todos os GND em comum)
```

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
- (Opcional) Ative **Multiusuário** para repetir o ciclo automaticamente entre jogadores.
- Inicie/Pause.

Observação: ao iniciar o treino, as rodas começam alguns segundos antes do reservatório.

**Modo Multiusuário**

Quando habilitado, o treino não encerra definitivamente ao atingir o alvo (repetições ou tempo). Em vez disso:

1. O robô para o reservatório (e as rodas, se "Desligar rodas" estiver ativo).
2. Aguarda **7 segundos** para o próximo jogador se posicionar.
3. Reinicia o ciclo automaticamente com a mesma configuração.
4. O loop continua indefinidamente até o usuário tocar em **Pausar**.

Comportamento do reinício:

- **Desligar rodas = ON**: reinício completo (rodas + reservatório são religados do zero, com o delay padrão entre rodas e reservatório).
- **Desligar rodas = OFF**: reinício leve (rodas continuam girando; apenas reservatório, modo combinado, oscilação e contagem são reconfigurados).

A lógica de multiusuário é 100% no app — nenhuma modificação de firmware é necessária. O app simplesmente reenvia os comandos de configuração ao firmware após o intervalo de espera.

Implementação relevante: [`_restartDrillMultiUser()`](../app/lib/pages/trainings_page.dart) e [`_handleMultiUserTimeEnd()`](../app/lib/pages/trainings_page.dart).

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
- LED RGB não fica azul após conectar ao Bluetooth (fica verde):
  - O LED azul depende do pino **STATE** do módulo HC-05. Alguns módulos (mesmo modelo/lote) possuem o pino STATE defeituoso — a tensão permanece em ~0V independente do estado da conexão Bluetooth.
  - **Como diagnosticar:** desconecte o fio STATE do Arduino, conecte o celular ao módulo via Bluetooth e meça com multímetro a tensão entre o pino **STATE** e o **GND** diretamente no módulo HC-05. Com a conexão ativa, deve marcar **~3.3V**. Se marcar **~0V**, o módulo está com defeito no pino STATE.
  - **Solução:** substitua o módulo HC-05 por outro. Antes de instalar, repita o teste de tensão no pino STATE para confirmar que o novo módulo funciona corretamente.
  - **Observação:** esse defeito afeta apenas o pino STATE (e tudo que depende dele, como o LED de status). A comunicação Bluetooth (envio/recebimento de comandos) funciona normalmente mesmo com o STATE defeituoso.
