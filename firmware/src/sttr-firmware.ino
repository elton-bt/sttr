#include <Arduino.h>
#include <Wire.h>
#include <Adafruit_MotorShield.h>
#include <Servo.h>
#include <SoftwareSerial.h>

// Define as portas para SoftwareSerial
SoftwareSerial BTSerial(14, 15); // RX, TX

// Controle do shield v2
Adafruit_MotorShield AFMS = Adafruit_MotorShield();

// Motores de lançamento
Adafruit_DCMotor *motorTopSpin = AFMS.getMotor(1);
Adafruit_DCMotor *motorBackSpin = AFMS.getMotor(2);

// Servomotores: base e reservatório
Servo servoBase;
Servo servoReservatorio;
// Ângulo físico desejado da base (em graus). O valor enviado ao servo pode ser corrigido via TRIM.
int anguloAtual = 90; // Posição inicial: reto para frente
bool oscilando = false; // Estado da oscilação

// ===== LED RGB de status =====
// ATENÇÃO: evite usar pinos 9/10 quando estiver usando servos no shield.
// Ajuste os pinos conforme sua ligação.
const int LED_PIN_R = 3;
const int LED_PIN_G = 5;
const int LED_PIN_B = 6;
const uint8_t LED_BRIGHTNESS = 5; // 0..255
const bool LED_COMMON_ANODE = false;
// Pino STATE do módulo BT (HC-05/HC-06). Digital 16 = A2 no Arduino Uno.
const int BT_STATE_PIN = 16;
const bool BT_STATE_ACTIVE_HIGH = true;
const bool BT_STATE_USE_PULLUP = false;
bool btConnected = false;

// --- Contador de bolas (modo repetição)
const int PIN_BOLA = 2;                // sensor breakbeam (receptor) no D2 (INT0)
// Filtro de falsos pulsos (com motores ligados) e debounce.
// - BALL_CONFIRM_LOW_MS: tempo mínimo em LOW para considerar "bola" (rejeita glitches curtos por ruído/EMI)
// - BALL_RELEASE_HIGH_MS: tempo em HIGH para liberar próxima contagem (garante 1 contagem por passagem)
// - BALL_MIN_INTERVAL_MS: intervalo mínimo entre eventos confirmados (protege contra double-count)
const unsigned long BALL_CONFIRM_LOW_MS = 8;
const unsigned long BALL_RELEASE_HIGH_MS = 15;
const unsigned long BALL_MIN_INTERVAL_MS = 50;
const unsigned long BALL_IRQ_GUARD_MS = 3; // reduz spam de interrupção em caso de ruído intenso
// Atraso entre detecção da bola e mudança de direção (treino combinado).
// Ajuda a não mover a base enquanto a bola ainda está nas rodas/saída.
const unsigned long COMBINED_TOGGLE_DELAY_MS = 200;
const unsigned long COMBINED_TOGGLE_MIN_INTERVAL_MS = 260;
volatile unsigned long lastBallHitMs = 0;
volatile uint16_t ballCount = 0;
volatile bool ballTargetReached = false;
volatile uint16_t ballTarget = 0; // 0 = desabilitado
uint16_t lastSentCount = 0; // telemetria de contagem enviada

// Estado do filtro do sensor (interrupção só marca "candidato"; loop confirma)
volatile bool ballCandidatePending = false;
volatile unsigned long ballCandidateSinceMs = 0;
volatile unsigned long lastBallIrqMs = 0;
bool ballLatched = false;
unsigned long ballReleaseSinceMs = 0;
volatile bool combinedToggleScheduled = false;
volatile unsigned long combinedToggleDueMs = 0;
volatile unsigned long lastCombinedToggleMs = 0;

// Parser simples para comando R<num>; (chega em bytes separados)
bool readingRepsTarget = false;
uint16_t repsAcc = 0;

// Preferência: desligar rodas ao final do treino (1 = sim, 0 = não)
bool stopWheelsOnFinish = true;
bool readingStopBehavior = false;
uint16_t stopBehaviorAcc = 0;

// Ajuste fino do zero do servo da base.
// Se ao mandar 90° a base fica ~10° para a ESQUERDA, use +10 aqui.
// Se ficar para a DIREITA, use um valor negativo.
const int SERVO_BASE_TRIM_GRAUS = -12;

// Limites de pulso do servo da base (evita batida mecânica e tremor nos extremos).
// Ajuste se necessário conforme o modelo do servo.
const int SERVO_BASE_PULSE_CENTER_US = 1500;
const int SERVO_BASE_PULSE_MIN_US = 800;
const int SERVO_BASE_PULSE_MAX_US = 2300;

const int SERVO_BASE_MIN_GRAUS = 60;
const int SERVO_BASE_MAX_GRAUS = 120;
// Margem de proteção nos extremos (evita "bater" no limite mecânico)
const int SERVO_BASE_LEFT_GUARD_GRAUS = 3;
const int SERVO_BASE_RIGHT_GUARD_GRAUS = 2;

// Controle suave da base (reduz tremor e melhora repetibilidade)
const unsigned long BASE_UPDATE_MS = 20;
const float BASE_MAX_STEP_DEG = 4.0f;     // deg por atualização (limita velocidade)
const float BASE_DEADBAND_DEG = 0.8f;     // deg (evita micro-ajustes)
float baseTargetAngle = 90.0f;
float baseCurrentAngle = 90.0f;
unsigned long lastBaseUpdateMs = 0;

// ====== Escala nova (app): 0.00 -> 10.00 (passo 0.25)
// Mapeamento interno (PWM do shield): 0 -> 255  (RS385)
static const float SPIN_LEVEL_MIN = 0.0f;
static const float SPIN_LEVEL_MAX = 10.0f;
static const float SPIN_LEVEL_STEP = 0.25f;
static const float SPIN_LEVEL_EPS = 1e-3f; // para tratar 0 com tolerância
static const float SPIN_LEVEL_START_ON = 0.25f; // nível mínimo para acionar motor

static const int SPIN_PWM_MIN = 0;
static const int SPIN_PWM_MAX = 200;  // RS385: ~78% do duty cycle (evita velocidade excessiva)
static const int SPIN_PWM_MIN_ON = 50; // RS385: PWM mínimo para as rodas girarem

// Variáveis e estados iniciais dos motores
int velocidadeTopSpin = 0;   // PWM efetivo (50..255 quando ligado)
int velocidadeBackSpin = 0;  // PWM efetivo (50..255 quando ligado)

// Estados em "nível" (0.5..10.0)
float nivelTopSpin = 0.0f;
float nivelBackSpin = 0.0f;

const int pulsoReservatorioParado = 1500;
const int pulsoReservatorioMin = 1000; // 100% da velocidade
const int pulsoReservatorioMax = 1400; // 10% da velocidade
int pulsoReservatorio = pulsoReservatorioParado;
bool estadoReservatorio = false;
int stepAngulacao = 2;
const int stepServoReservatorio = 40; // passo de 10% (faixa 400us)

int oscilMinGraus = 70;   // padrão inicial
int oscilMaxGraus = 110;  // padrão inicial
const int OSC_DEFAULT_MIN_GRAUS = 70;
const int OSC_DEFAULT_MAX_GRAUS = 110;
const int oscilRangeMin = 60;
const int oscilRangeMax = 120;
const int oscilRangeStep = 2;

// --- Treino combinado: alterna base entre limites do range a cada "bola" detectada
// Modos (T<modo>;)
// 0 = off
// 1 = Drive(F)Drive(B)                 -> F, B, F, B...
// 2 = Drive(F)Drive(C)                 -> F, C, F, C...
// 3 = Drive(C)Drive(B)                 -> C, B, C, B...
// 4 = Drive(F)Drive(C)Drive(B)         -> F, C, B, F, C, B...
// 5 = Drive(B)Drive(B)Drive(C)         -> B, B, C, B, B, C...
// 6 = Drive(B)Drive(B)Drive(F)         -> B, B, F, B, B, F...
// 7 = Drive aleatório                  -> random(min..max) a cada bola
// 8 = Push(F)Drive(F)                  -> F, F...
// 9 = Push(B)Loop(B)                   -> B, B...
// 10 = Push(B)Loop(F)                  -> B, F...
// 11 = Push(B)Loop(F)Drive(B)          -> B, F, B...
// 12 = Loop(F)Drive(F)Drive(B)         -> F, F, B...
// Inverte esquerda/direita nos combinados para alinhar com o sentido do controle manual.
const bool COMBINED_SWAP_SIDES = true;
uint8_t combinedMode = 0;
uint8_t combinedStepIndex = 0;
volatile bool combinedPulsePending = false;

// Sequência de spin por bola (comando Vt1,b1,t2,b2,t3,b3;)
// Valores em "steps" da escala do app: 0..40 (cada step = 0.25 no nível 0.00..10.00)
bool readingSpinSeq = false;
uint8_t spinFieldIndex = 0; // 0..5 (t1,b1,t2,b2,t3,b3)
uint16_t spinAcc = 0;

uint8_t spinTopSteps[3] = {0, 0, 0};
uint8_t spinBackSteps[3] = {0, 0, 0};
uint8_t spinSeqLen = 0; // 0 = desabilitado; 2 ou 3 = habilitado
uint8_t spinStepIndex = 0;

// Spin aleatório por bola (usa os presets enviados via V...;)
bool spinRandomEnabled = false;
bool readingSpinRandom = false;
uint16_t spinRandomAcc = 0;

// Parser simples para comando T<num>; (habilita/desabilita treino combinado)
bool readingCombinedMode = false;
uint16_t combinedAcc = 0;

static uint8_t combinedSeqLen(uint8_t mode) {
  switch (mode) {
    case 1:
    case 2:
    case 3:
    case 8:
    case 9:
    case 10:
      return 2;
    case 4:
    case 5:
    case 6:
    case 11:
    case 12:
      return 3;
    case 7:
      return 1;
    default:
      return 0;
  }
}

static int combinedTargetForIndex(uint8_t mode, uint8_t idx, int minA, int maxA) {
  const int center = 90;
  int left = minA;
  int right = maxA;
  if (COMBINED_SWAP_SIDES) {
    int tmp = left;
    left = right;
    right = tmp;
  }
  switch (mode) {
    case 1: { // F, B
      return (idx % 2 == 0) ? left : right;
    }
    case 2: { // F, C
      return (idx % 2 == 0) ? left : center;
    }
    case 3: { // C, B
      return (idx % 2 == 0) ? center : right;
    }
    case 4: { // F, C, B
      if (idx % 3 == 0) return left;
      if (idx % 3 == 1) return center;
      return right;
    }
    case 5: { // B, B, C
      if (idx % 3 == 2) return center;
      return right;
    }
    case 6: { // B, B, F
      if (idx % 3 == 2) return left;
      return right;
    }
    case 7: { // random (tratado fora)
      return center;
    }
    case 8: { // F, F
      (void)idx;
      return left;
    }
    case 9: { // B, B
      (void)idx;
      return right;
    }
    case 10: { // B, F
      return (idx % 2 == 0) ? right : left;
    }
    case 11: { // B, F, B
      if (idx % 3 == 1) return left;
      return right;
    }
    case 12: { // F, F, B
      if (idx % 3 == 2) return right;
      return left;
    }
    default:
      return center;
  }
}

// Forward declarations needed because helpers below are defined before the
// Arduino auto-prototype step sometimes picks them up under PlatformIO.
static float roundToStep(float v, float step);
static int nivelParaPwm(float nivel);
void enviarVelocidadeTopSpin();
void enviarVelocidadeBackSpin();
static float limitarAnguloBase(float angulo);
static void setBaseTarget(float anguloDesejado);
static void updateBasePosition();

static uint8_t nivelParaSteps(float nivel) {
  float n = nivel;
  if (n < SPIN_LEVEL_MIN) n = SPIN_LEVEL_MIN;
  if (n > SPIN_LEVEL_MAX) n = SPIN_LEVEL_MAX;
  const float stepsF = n / SPIN_LEVEL_STEP;
  long s = lroundf(stepsF);
  if (s < 0) s = 0;
  if (s > 40) s = 40;
  return (uint8_t)s;
}

static void aplicarSpinNivel(float topLevel, float backLevel, bool enviarTelemetria) {
  nivelTopSpin = roundToStep(constrain(topLevel, SPIN_LEVEL_MIN, SPIN_LEVEL_MAX), SPIN_LEVEL_STEP);
  nivelBackSpin = roundToStep(constrain(backLevel, SPIN_LEVEL_MIN, SPIN_LEVEL_MAX), SPIN_LEVEL_STEP);

  velocidadeTopSpin = nivelParaPwm(nivelTopSpin);
  if (velocidadeTopSpin <= 0) {
    motorTopSpin->setSpeed(0);
    motorTopSpin->run(RELEASE);
  } else {
    motorTopSpin->setSpeed(velocidadeTopSpin);
    motorTopSpin->run(BACKWARD);
  }

  velocidadeBackSpin = nivelParaPwm(nivelBackSpin);
  if (velocidadeBackSpin <= 0) {
    motorBackSpin->setSpeed(0);
    motorBackSpin->run(RELEASE);
  } else {
    motorBackSpin->setSpeed(velocidadeBackSpin);
    motorBackSpin->run(FORWARD);
  }

  if (enviarTelemetria) {
    enviarVelocidadeTopSpin();
    enviarVelocidadeBackSpin();
  }
}

static void aplicarSpinSequenciaIndex(uint8_t idx, bool enviarTelemetria) {
  if (spinSeqLen == 0) return;
  if (idx >= spinSeqLen) idx = 0;
  const uint8_t i = idx % 3;
  const float topLevel = (float)spinTopSteps[i] * SPIN_LEVEL_STEP;
  const float backLevel = (float)spinBackSteps[i] * SPIN_LEVEL_STEP;
  aplicarSpinNivel(topLevel, backLevel, enviarTelemetria);
}

// Debounce de escrita no servo do reservatório
int ultimoPulsoReservatorio = pulsoReservatorioParado;
bool ultimoEstadoReservatorio = false;

void enviarPercentualReservatorio();
void enviarAnguloBase();
void enviarVelocidadeTopSpin();
void enviarVelocidadeBackSpin();
void enviarFreqOscilacao();
void enviarEstadoOscilacao();
void enviarRangeOscilacao();
void enviarStatusCompleto();

void enviarContagemBolas();
void enviarFimRepeticao();
void resetContagem(bool clearTarget);
void handleBallPulse();
void desligarServos();
static void updateStatusLed();
static void applyLedColor(uint8_t r, uint8_t g, uint8_t b);

static void onBallConfirmed();

void escreverBase(float anguloDesejado);

// Variável para receber os comandos via serial
char comando = 0;

// Controle de oscilação
float freqOscilacao = 0.2; // passa a ser o mínimo ligado (10%)
const float freqMin = 0.20; // 10%
const float freqMax = 0.80; // 100%
const float freqStep = 0.02; // mantém passo
unsigned long tempoInicioOscilacao = 0;
float faseOscilacao = 0.0;
float anguloFiltro = 90.0f;
unsigned long ultimoOscUpdateMs = 0;

void setup() {
  // Inicializa a comunicação serial
  Serial.begin(9600);
  BTSerial.begin(38400);     // Comunicação com o módulo HC-05
  BTSerial.println("Pronto para receber comandos via bluetooth.");

  // LED RGB status
  pinMode(LED_PIN_R, OUTPUT);
  pinMode(LED_PIN_G, OUTPUT);
  pinMode(LED_PIN_B, OUTPUT);
  applyLedColor(0, 0, 0);

  // BT STATE (conexão ativa)
  pinMode(BT_STATE_PIN, BT_STATE_USE_PULLUP ? INPUT_PULLUP : INPUT);

  // Sensor de bola (pushbutton/breakbeam) com pull-up interno
  pinMode(PIN_BOLA, INPUT_PULLUP);
  attachInterrupt(digitalPinToInterrupt(PIN_BOLA), handleBallPulse, FALLING);

  // Seed simples para o modo aleatório (Drive aleatório)
  randomSeed(analogRead(A0));

  Serial.println("Adafruit Motor Shield v2 - inicializando");
  if (!AFMS.begin()) {
    Serial.println("Motor Shield não encontrado. Verifique a ligação.");
    while (1) {
      delay(10);
    }
  }

  // Configuração dos servos
  servoReservatorio.attach(10);   // Pino de servo disponível no shield v2 -  9 servo 1
  servoBase.attach(9);          // Segundo pino de servo disponível no shield v2 - 10 servo2
  baseTargetAngle = (float)anguloAtual;
  baseCurrentAngle = (float)anguloAtual;
  escreverBase(anguloAtual);
  servoReservatorio.writeMicroseconds(pulsoReservatorioParado);

  pararMotores();

  // Telemetria inicial para sincronizar o app
  enviarVelocidadeTopSpin();
  enviarVelocidadeBackSpin();
  enviarPercentualReservatorio();
  enviarAnguloBase();
  enviarFreqOscilacao();
  enviarEstadoOscilacao();
  enviarRangeOscilacao();
  enviarContagemBolas();

  updateStatusLed();

}

void loop() {
  // Escreve no servo do reservatório só quando muda estado ou pulso.
  // Garante reattach caso o servo tenha sido desligado.
  if (estadoReservatorio != ultimoEstadoReservatorio ||
      pulsoReservatorio != ultimoPulsoReservatorio ||
      (estadoReservatorio && !servoReservatorio.attached())) {
    if (estadoReservatorio) {
      if (!servoReservatorio.attached()) {
        servoReservatorio.attach(10);
      }
      servoReservatorio.writeMicroseconds(pulsoReservatorio);
    } else {
      servoReservatorio.writeMicroseconds(pulsoReservatorioParado);
    }
    ultimoEstadoReservatorio = estadoReservatorio;
    ultimoPulsoReservatorio = pulsoReservatorio;
  }

 
  // Verifica se há dados recebidos via bluetooth
  if (BTSerial.available() > 0) {
    comando = BTSerial.read();

    // State machine: comando T<num>; (0..12) pode chegar em vários bytes
    if (readingCombinedMode) {
      if (comando >= '0' && comando <= '9') {
        const uint16_t next = (uint16_t)(combinedAcc * 10u + (uint16_t)(comando - '0'));
        combinedAcc = (next > 12u) ? 12u : next;
        return;
      }

      if (comando == ';' || comando == '\n' || comando == '\r' || comando == ' ') {
        combinedMode = (uint8_t)combinedAcc;
        combinedStepIndex = 0;
        noInterrupts();
        combinedPulsePending = false;
        interrupts();

        if (combinedMode > 0) {
          // Ao habilitar, posiciona na 1ª posição do padrão (primeira bola sai daqui).
          oscilando = false;

          // Se houver sequência de spin, reinicia para a bola 1.
          if (spinSeqLen > 0) {
            spinStepIndex = spinRandomEnabled ? (uint8_t)random(0, (long)spinSeqLen) : 0;
            aplicarSpinSequenciaIndex(spinStepIndex, true);
          }

          const int minA = oscilMinGraus;
          const int maxA = oscilMaxGraus;
          int target;
          if (combinedMode == 7) {
            target = (minA <= maxA) ? (int)random(minA, maxA + 1) : 90;
          } else {
            target = combinedTargetForIndex(combinedMode, 0, minA, maxA);
          }
          anguloAtual = ajustarAngulo(target);
          anguloFiltro = (float)anguloAtual;
          setBaseTarget(anguloAtual);
          enviarAnguloBase();
        }

        readingCombinedMode = false;
        combinedAcc = 0;
        return;
      }

      // Se veio algo inesperado, apenas finaliza e segue fluxo normal.
      combinedMode = (uint8_t)combinedAcc;
      combinedStepIndex = 0;
      noInterrupts();
      combinedPulsePending = false;
      interrupts();
      if (combinedMode > 0) {
        oscilando = false;

        // Se houver sequência de spin, reinicia para a bola 1.
        if (spinSeqLen > 0) {
          spinStepIndex = spinRandomEnabled ? (uint8_t)random(0, (long)spinSeqLen) : 0;
          aplicarSpinSequenciaIndex(spinStepIndex, true);
        }

        const int minA = oscilMinGraus;
        const int maxA = oscilMaxGraus;
        int target;
        if (combinedMode == 7) {
          target = (minA <= maxA) ? (int)random(minA, maxA + 1) : 90;
        } else {
          target = combinedTargetForIndex(combinedMode, 0, minA, maxA);
        }
        anguloAtual = ajustarAngulo(target);
        anguloFiltro = (float)anguloAtual;
        setBaseTarget(anguloAtual);
        enviarAnguloBase();
      }
      readingCombinedMode = false;
      combinedAcc = 0;
      // cai no switch com 'comando' atual
    } else if (comando == 'T') {
      readingCombinedMode = true;
      combinedAcc = 0;
      return;
    }

    // State machine: comando Vt1,b1,t2,b2,t3,b3; (0..40) pode chegar em vários bytes
    if (readingSpinSeq) {
      if (comando >= '0' && comando <= '9') {
        const uint16_t next = (uint16_t)(spinAcc * 10u + (uint16_t)(comando - '0'));
        spinAcc = (next > 40u) ? 40u : next;
        return;
      }

      const bool isDelimiter = (comando == ',' || comando == ';' || comando == '\n' || comando == '\r' || comando == ' ');
      if (isDelimiter) {
        // Armazena o campo atual (se ainda estiver dentro do esperado)
        if (spinFieldIndex < 6) {
          const uint8_t v = (uint8_t)((spinAcc > 40u) ? 40u : spinAcc);
          const uint8_t pairIdx = (uint8_t)(spinFieldIndex / 2u);
          if ((spinFieldIndex % 2u) == 0u) {
            spinTopSteps[pairIdx] = v;
          } else {
            spinBackSteps[pairIdx] = v;
          }
        }

        spinFieldIndex = (spinFieldIndex < 255u) ? (uint8_t)(spinFieldIndex + 1u) : spinFieldIndex;
        spinAcc = 0;

        // Finaliza ao receber ';' ou delimitador de linha/espaço
        if (comando == ',' ) {
          return;
        }

        // Decide o tamanho da sequência (2 se o 3º par duplicar o 2º; senão 3)
        if (spinTopSteps[2] == spinTopSteps[1] && spinBackSteps[2] == spinBackSteps[1]) {
          spinSeqLen = 2;
        } else {
          spinSeqLen = 3;
        }
        spinStepIndex = 0;
        aplicarSpinSequenciaIndex(spinStepIndex, true);

        readingSpinSeq = false;
        spinFieldIndex = 0;
        spinAcc = 0;
        return;
      }

      // Se veio algo inesperado, finaliza e segue o fluxo normal.
      if (spinTopSteps[2] == spinTopSteps[1] && spinBackSteps[2] == spinBackSteps[1]) {
        spinSeqLen = 2;
      } else {
        spinSeqLen = 3;
      }
      spinStepIndex = 0;
      aplicarSpinSequenciaIndex(spinStepIndex, true);
      readingSpinSeq = false;
      spinFieldIndex = 0;
      spinAcc = 0;
      // cai no switch com 'comando' atual
    } else if (comando == 'V') {
      // Inicializa com o nível atual (para tolerar frames parciais)
      const uint8_t curT = nivelParaSteps(nivelTopSpin);
      const uint8_t curB = nivelParaSteps(nivelBackSpin);
      spinTopSteps[0] = curT;
      spinBackSteps[0] = curB;
      spinTopSteps[1] = curT;
      spinBackSteps[1] = curB;
      spinTopSteps[2] = curT;
      spinBackSteps[2] = curB;

      spinSeqLen = 0; // só habilita ao finalizar
      readingSpinSeq = true;
      spinFieldIndex = 0;
      spinAcc = 0;
      return;
    }

    // State machine: comando U<num>; (0..1) habilita/desabilita spin aleatório por bola
    if (readingSpinRandom) {
      if (comando >= '0' && comando <= '9') {
        const uint16_t next = (uint16_t)(spinRandomAcc * 10u + (uint16_t)(comando - '0'));
        spinRandomAcc = (next > 1u) ? 1u : next;
        return;
      }

      if (comando == ';' || comando == '\n' || comando == '\r' || comando == ' ') {
        spinRandomEnabled = (spinRandomAcc != 0);
        readingSpinRandom = false;
        spinRandomAcc = 0;
        return;
      }

      // Se veio algo inesperado, finaliza e segue o fluxo normal.
      spinRandomEnabled = (spinRandomAcc != 0);
      readingSpinRandom = false;
      spinRandomAcc = 0;
      // cai no switch com 'comando' atual
    } else if (comando == 'U') {
      readingSpinRandom = true;
      spinRandomAcc = 0;
      return;
    }

    // State machine: comando R<num>; pode chegar em vários bytes
    if (readingRepsTarget) {
      if (comando >= '0' && comando <= '9') {
        const uint16_t next = (uint16_t)(repsAcc * 10u + (uint16_t)(comando - '0'));
        repsAcc = (next > 1000u) ? 1000u : next;
        return;
      }

      // Finaliza ao receber ';' ou qualquer delimitador
      if (comando == ';' || comando == '\n' || comando == '\r' || comando == ' ') {
        ballTarget = repsAcc;
        resetContagem(false);
        lastSentCount = 0;
        Serial.print("Alvo de repetições: ");
        Serial.println(ballTarget);
        enviarContagemBolas();
        readingRepsTarget = false;
        repsAcc = 0;
        return;
      }

      // Se veio um comando válido sem ';', finaliza e continua processando este byte
      ballTarget = repsAcc;
      resetContagem(false);
      lastSentCount = 0;
      Serial.print("Alvo de repetições: ");
      Serial.println(ballTarget);
      enviarContagemBolas();
      readingRepsTarget = false;
      repsAcc = 0;
      // cai no switch com 'comando' atual
    } else if (comando == 'R') {
      readingRepsTarget = true;
      repsAcc = 0;
      return;
    }

    // State machine: comando y<num>; (0..1) define se desliga rodas ao final
    if (readingStopBehavior) {
      if (comando >= '0' && comando <= '9') {
        const uint16_t next = (uint16_t)(stopBehaviorAcc * 10u + (uint16_t)(comando - '0'));
        stopBehaviorAcc = (next > 1u) ? 1u : next;
        return;
      }

      if (comando == ';' || comando == '\n' || comando == '\r' || comando == ' ') {
        stopWheelsOnFinish = (stopBehaviorAcc != 0);
        readingStopBehavior = false;
        stopBehaviorAcc = 0;
        return;
      }

      // Se veio algo inesperado, finaliza e segue o fluxo normal.
      stopWheelsOnFinish = (stopBehaviorAcc != 0);
      readingStopBehavior = false;
      stopBehaviorAcc = 0;
      // cai no switch com 'comando' atual
    } else if (comando == 'y') {
      readingStopBehavior = true;
      stopBehaviorAcc = 0;
      return;
    }

    switch (comando) {
      case 'A': { // TopSpin +0.25
        nivelTopSpin = min(SPIN_LEVEL_MAX, nivelTopSpin + SPIN_LEVEL_STEP);
        nivelTopSpin = roundToStep(nivelTopSpin, SPIN_LEVEL_STEP);

        velocidadeTopSpin = nivelParaPwm(nivelTopSpin);
        if (velocidadeTopSpin <= 0) {
          motorTopSpin->setSpeed(0);
          motorTopSpin->run(RELEASE);
        } else {
          motorTopSpin->setSpeed(velocidadeTopSpin);
          motorTopSpin->run(BACKWARD);
        }

        enviarVelocidadeTopSpin();
        break;
      }

      case 'B': { // TopSpin -0.25
        nivelTopSpin = max(SPIN_LEVEL_MIN, nivelTopSpin - SPIN_LEVEL_STEP);
        nivelTopSpin = roundToStep(nivelTopSpin, SPIN_LEVEL_STEP);

        // Se chegou (ou passou) de 0, zera e libera o motor
        if (nivelTopSpin <= SPIN_LEVEL_EPS) {
          nivelTopSpin = 0.0f;
          velocidadeTopSpin = 0;
          motorTopSpin->setSpeed(0);
          motorTopSpin->run(RELEASE);
          enviarVelocidadeTopSpin();
          break;
        }

        velocidadeTopSpin = nivelParaPwm(nivelTopSpin);
        if (velocidadeTopSpin <= 0) {
          motorTopSpin->setSpeed(0);
          motorTopSpin->run(RELEASE);
        } else {
          motorTopSpin->setSpeed(velocidadeTopSpin);
          motorTopSpin->run(BACKWARD);
        }

        enviarVelocidadeTopSpin();
        break;
      }

      case 'Z': { // BackSpin +0.25
        nivelBackSpin = min(SPIN_LEVEL_MAX, nivelBackSpin + SPIN_LEVEL_STEP);
        nivelBackSpin = roundToStep(nivelBackSpin, SPIN_LEVEL_STEP);

        velocidadeBackSpin = nivelParaPwm(nivelBackSpin);
        if (velocidadeBackSpin <= 0) {
          motorBackSpin->setSpeed(0);
          motorBackSpin->run(RELEASE);
        } else {
          motorBackSpin->setSpeed(velocidadeBackSpin);
          motorBackSpin->run(FORWARD);
        }

        enviarVelocidadeBackSpin();
        break;
      }

      case 'D': { // BackSpin -0.25
        nivelBackSpin = max(SPIN_LEVEL_MIN, nivelBackSpin - SPIN_LEVEL_STEP);
        nivelBackSpin = roundToStep(nivelBackSpin, SPIN_LEVEL_STEP);

        // Se chegou (ou passou) de 0, zera e libera o motor
        if (nivelBackSpin <= SPIN_LEVEL_EPS) {
          nivelBackSpin = 0.0f;
          velocidadeBackSpin = 0;
          motorBackSpin->setSpeed(0);
          motorBackSpin->run(RELEASE);
          enviarVelocidadeBackSpin();
          break;
        }

        velocidadeBackSpin = nivelParaPwm(nivelBackSpin);
        if (velocidadeBackSpin <= 0) {
          motorBackSpin->setSpeed(0);
          motorBackSpin->run(RELEASE);
        } else {
          motorBackSpin->setSpeed(velocidadeBackSpin);
          motorBackSpin->run(FORWARD);
        }

        enviarVelocidadeBackSpin();
        break;
      }

      // Botão de emergência
      case 'H':
        pararMotores();
        desligarServos();
        combinedMode = 0;
        combinedStepIndex = 0;
        spinSeqLen = 0;
        spinStepIndex = 0;
        spinRandomEnabled = false;
        readingSpinRandom = false;
        spinRandomAcc = 0;
        noInterrupts();
        combinedPulsePending = false;
        interrupts();
        Serial.println("Parada de emergência ativada.");
        enviarVelocidadeTopSpin();
        enviarVelocidadeBackSpin();
        enviarPercentualReservatorio();
        enviarAnguloBase();
        enviarFreqOscilacao();
        enviarEstadoOscilacao();
        break;

      // Controle do motor do reservatório
      case 'E': // Liga/desliga o motor do reservatório
        if (!estadoReservatorio) {
          pulsoReservatorio = ajustarPulsoReservatorio(pulsoReservatorioParado + stepServoReservatorio);
          estadoReservatorio = true;
          Serial.println("Reservatório ligado.");
        } else {
          estadoReservatorio = false;
          pulsoReservatorio = pulsoReservatorioParado;
          Serial.println("Reservatório desligado.");
        }
        enviarPercentualReservatorio();
        break;
        
      case 'F': { // Aumentar velocidade do reservatório (10% por passo)
        if (!estadoReservatorio) {
          estadoReservatorio = true;
          if (pulsoReservatorio == pulsoReservatorioParado) {
            pulsoReservatorio = ajustarPulsoReservatorio(
              pulsoReservatorioParado + stepServoReservatorio
            );
          }
        }
        int novoPulso = ajustarPulsoReservatorio(pulsoReservatorio - stepServoReservatorio);
        if (novoPulso == pulsoReservatorio) { // já no máximo
          enviarPercentualReservatorio();
          break;
        }
        pulsoReservatorio = novoPulso;
        if (estadoReservatorio) {
          servoReservatorio.writeMicroseconds(pulsoReservatorio);
        }
        Serial.print("Pulso reservatório: ");
        Serial.println(pulsoReservatorio);
        enviarPercentualReservatorio();
       break;
      }
        
      case 'G': { // Diminuir velocidade do reservatório (10% por passo)
        if (!estadoReservatorio) {
          estadoReservatorio = true;
          if (pulsoReservatorio == pulsoReservatorioParado) {
            pulsoReservatorio = ajustarPulsoReservatorio(
              pulsoReservatorioParado + stepServoReservatorio
            );
          }
        }
        int novoPulso = ajustarPulsoReservatorio(pulsoReservatorio + stepServoReservatorio);
        if (novoPulso == pulsoReservatorio) { // já no mínimo (10%)
          enviarPercentualReservatorio();
          break;
        }
        pulsoReservatorio = novoPulso;
        if (estadoReservatorio) {
          servoReservatorio.writeMicroseconds(pulsoReservatorio);
        }
        Serial.print("Pulso reservatório: ");
        Serial.println(pulsoReservatorio);
        enviarPercentualReservatorio();
        break;
      }

      case 'p': { // Parar somente o reservatório (sem desligar rodas)
        estadoReservatorio = false;
        pulsoReservatorio = pulsoReservatorioParado;
        if (servoReservatorio.attached()) {
          servoReservatorio.writeMicroseconds(pulsoReservatorioParado);
        }
        enviarPercentualReservatorio();
        break;
      }

      // Controle do servo motor para movimento horizontal
      case 'I': // Girar base para a direita
        {
          int novoAngulo = ajustarAngulo(anguloAtual + stepAngulacao);
          if (novoAngulo != anguloAtual) {
            anguloAtual = novoAngulo;
            setBaseTarget(anguloAtual);
            Serial.print("Base direita ângulo: ");
            Serial.println(anguloAtual);
          }
          enviarAnguloBase();
        }
        break;
        
      case 'J': // Girar base para a esquerda
        {
          int novoAngulo = ajustarAngulo(anguloAtual - stepAngulacao);
          if (novoAngulo != anguloAtual) {
            anguloAtual = novoAngulo;
            setBaseTarget(anguloAtual);
            Serial.print("Base esquerda ângulo: ");
            Serial.println(anguloAtual);
          }
          enviarAnguloBase();
        }
        break;


      // Controle da oscilação do servo da base
      case 'K':
        oscilando = !oscilando;
        if (oscilando) {
          float t = (millis() - tempoInicioOscilacao) / 1000.0;
          float v = constrain((anguloAtual - 90.0f) / 15.0f, -1.0f, 1.0f);
          faseOscilacao = asin(v);
          tempoInicioOscilacao = millis() - (faseOscilacao / (2 * PI * freqOscilacao)) * 1000.0;
          anguloFiltro = anguloAtual;
          ultimoOscUpdateMs = millis();
        }
        Serial.println(oscilando ? "Oscilação ativada." : "Oscilação desativada.");
        enviarEstadoOscilacao();
        enviarFreqOscilacao();
        enviarRangeOscilacao();
        break;
        
      case 'L':
        if (oscilando) {
          float t = (millis() - tempoInicioOscilacao) / 1000.0;
          faseOscilacao = 2 * PI * freqOscilacao * t;
          freqOscilacao = min(freqMax, freqOscilacao + freqStep);
          tempoInicioOscilacao = millis() - (faseOscilacao / (2 * PI * freqOscilacao)) * 1000.0;
        }
        Serial.print("Frequência oscilação: ");
        Serial.println(freqOscilacao, 2);
        enviarFreqOscilacao();
        break;
        
      case 'M':
        if (oscilando) {
          float t = (millis() - tempoInicioOscilacao) / 1000.0;
          faseOscilacao = 2 * PI * freqOscilacao * t;
          freqOscilacao = max(freqMin, freqOscilacao - freqStep);
          tempoInicioOscilacao = millis() - (faseOscilacao / (2 * PI * freqOscilacao)) * 1000.0;
        }
        Serial.print("Frequência oscilação: ");
        Serial.println(freqOscilacao, 2);
        enviarFreqOscilacao();
        break;

      // 'R' é tratado acima (state machine)

      // Ajuste de range da oscilação (passo 2°)
      case 'u': { // diminui mínimo (mais para a esquerda)
        int novoMin = max(oscilRangeMin, oscilMinGraus - oscilRangeStep);
        if (novoMin <= oscilMaxGraus - 4) oscilMinGraus = novoMin;
        enviarRangeOscilacao();
        break;
      }
      case 'v': { // aumenta mínimo (encurta pela esquerda)
        int novoMin = min(oscilMaxGraus - 4, oscilMinGraus + oscilRangeStep);
        oscilMinGraus = novoMin;
        enviarRangeOscilacao();
        break;
      }
      case 'w': { // aumenta máximo (mais para a direita)
        int novoMax = min(oscilRangeMax, oscilMaxGraus + oscilRangeStep);
        if (novoMax >= oscilMinGraus + 4) oscilMaxGraus = novoMax;
        enviarRangeOscilacao();
        break;
      }
      case 'x': { // diminui máximo (encurta pela direita)
        int novoMax = max(oscilMinGraus + 4, oscilMaxGraus - oscilRangeStep);
        oscilMaxGraus = novoMax;
        enviarRangeOscilacao();
        break;
      }

      // Configuração de posições específicas para lançamento
    
      case '?':  // Pedido de status completo
        enviarVelocidadeTopSpin();
        enviarVelocidadeBackSpin();
        enviarPercentualReservatorio();
        enviarAnguloBase();
        enviarFreqOscilacao();
        enviarEstadoOscilacao();
        enviarRangeOscilacao();
        break;

      default:
        break;
    }
  }

  // Treino combinado: ao detectar uma "bola", alterna a base entre os limites do range.
  // Aplica atraso para evitar mover a base enquanto a bola ainda está nas rodas/saída.
  if (combinedToggleScheduled) {
    unsigned long due;
    noInterrupts();
    due = combinedToggleDueMs;
    interrupts();

    const unsigned long now = millis();
    if (now >= due) {
      noInterrupts();
      combinedToggleScheduled = false;
      combinedPulsePending = true;
      lastCombinedToggleMs = now;
      interrupts();
    }
  }

  bool shouldToggle = false;
  noInterrupts();
  if (combinedPulsePending) {
    combinedPulsePending = false;
    shouldToggle = true;
  }
  interrupts();

  if (combinedMode > 0 && shouldToggle) {
    // Garante que a oscilação não tome controle do servo.
    oscilando = false;

    const int minA = oscilMinGraus;
    const int maxA = oscilMaxGraus;

    const uint8_t len = combinedSeqLen(combinedMode);
    int target;
    if (combinedMode == 7) {
      // random(min..max) a cada bola
      target = (minA <= maxA) ? (int)random(minA, maxA + 1) : 90;
    } else {
      // Próximo passo do padrão
      uint8_t nextIndex = combinedStepIndex + 1;
      if (len > 0) nextIndex = (uint8_t)(nextIndex % len);
      combinedStepIndex = nextIndex;
      target = combinedTargetForIndex(combinedMode, combinedStepIndex, minA, maxA);
    }

    // Se houver sequência de spin, avança para a próxima bola.
    // Se U estiver habilitado, escolhe aleatoriamente entre os presets.
    if (spinSeqLen > 0) {
      uint8_t nextSpin;
      if (spinRandomEnabled) {
        nextSpin = (uint8_t)random(0, (long)spinSeqLen);
      } else {
        nextSpin = (uint8_t)(spinStepIndex + 1);
        nextSpin = (uint8_t)(nextSpin % spinSeqLen);
      }
      spinStepIndex = nextSpin;
      // Evita rajadas de telemetria a cada bola (reduz pausas no reservatório).
      aplicarSpinSequenciaIndex(spinStepIndex, false);
    }

    anguloAtual = ajustarAngulo(target);
    anguloFiltro = (float)anguloAtual;
    setBaseTarget(anguloAtual);
    enviarAnguloBase();
  }

  // Confirmação de bola (filtro anti-ruído): candidato (ISR) -> confirmação (loop)
  // Regras:
  // 1) Só confirma se o pino permanecer LOW por BALL_CONFIRM_LOW_MS
  // 2) Depois de confirmar, trava (latch) até o pino ficar HIGH por BALL_RELEASE_HIGH_MS
  // 3) Intervalo mínimo entre confirmações: BALL_MIN_INTERVAL_MS
  if (!ballLatched) {
    bool pending;
    unsigned long since;
    noInterrupts();
    pending = ballCandidatePending;
    since = ballCandidateSinceMs;
    interrupts();

    if (pending) {
      const unsigned long now = millis();
      const int pinState = digitalRead(PIN_BOLA);

      if (pinState == LOW) {
        if (now - since >= BALL_CONFIRM_LOW_MS) {
          // Protege contra double-count por ruído/oscilações.
          if (now - lastBallHitMs >= BALL_MIN_INTERVAL_MS) {
            lastBallHitMs = now;
            ballLatched = true;
            ballReleaseSinceMs = 0;
            onBallConfirmed();
          }
          noInterrupts();
          ballCandidatePending = false;
          interrupts();
        }
      } else {
        // Voltou a HIGH antes de confirmar: era glitch.
        noInterrupts();
        ballCandidatePending = false;
        interrupts();
      }
    }
  } else {
    // Libera latch quando o sensor voltar a HIGH estável
    const int pinState = digitalRead(PIN_BOLA);
    const unsigned long now = millis();
    if (pinState == HIGH) {
      if (ballReleaseSinceMs == 0) ballReleaseSinceMs = now;
      if (now - ballReleaseSinceMs >= BALL_RELEASE_HIGH_MS) {
        ballLatched = false;
        ballReleaseSinceMs = 0;
      }
    } else {
      ballReleaseSinceMs = 0;
    }
  }

  // Telemetria da contagem e verificação de término por repetição
  uint16_t countSnapshot;
  uint16_t targetSnapshot;
  bool reached;
  noInterrupts();
  countSnapshot = ballCount;
  targetSnapshot = ballTarget;
  reached = ballTargetReached;
  interrupts();

  if (countSnapshot != lastSentCount) {
    enviarContagemBolas();
    lastSentCount = countSnapshot;
  }

  if (reached && targetSnapshot > 0) {
    noInterrupts();
    ballTargetReached = false;
    interrupts();
    if (stopWheelsOnFinish) {
      pararMotores();
      desligarServos();
    } else {
      estadoReservatorio = false;
      pulsoReservatorio = pulsoReservatorioParado;
      if (servoReservatorio.attached()) {
        servoReservatorio.writeMicroseconds(pulsoReservatorioParado);
      }
      oscilando = false;
    }
    combinedMode = 0;
    combinedStepIndex = 0;
    spinSeqLen = 0;
    spinStepIndex = 0;
    spinRandomEnabled = false;
    readingSpinRandom = false;
    spinRandomAcc = 0;
    noInterrupts();
    combinedPulsePending = false;
    combinedToggleScheduled = false;
    combinedToggleDueMs = 0;
    lastCombinedToggleMs = 0;
    interrupts();
    enviarStatusCompleto();
    enviarFimRepeticao();
    // Desabilita o alvo após finalizar; a próxima configuração via 'R<num>;' já zera a contagem.
    noInterrupts();
    ballTarget = 0;
    interrupts();
  }

  if (oscilando) {
    unsigned long now = millis();
    float t = (now - tempoInicioOscilacao) / 1000.0f;
    float alvo = oscilMinGraus + (oscilMaxGraus - oscilMinGraus) * 0.5f
               + (oscilMaxGraus - oscilMinGraus) * 0.5f * sin(2 * PI * freqOscilacao * t);

    if (now - ultimoOscUpdateMs >= 20) { // ~50 Hz para o servo
      float dt = (now - ultimoOscUpdateMs) / 1000.0f;
      ultimoOscUpdateMs = now;

      const float tauBase = 0.40f; // constante de tempo nominal
      const float tauNearEdge = 0.20f; // acelera perto do extremo para não “segurar”
      float erro = fabsf(alvo - anguloFiltro);
      float tau = (erro < 1.0f) ? tauNearEdge : tauBase;
      float alpha = dt / (tau + dt);
      anguloFiltro += alpha * (alvo - anguloFiltro);
      anguloAtual = (int)roundf(anguloFiltro);
      escreverBase(anguloFiltro);
      baseCurrentAngle = anguloFiltro;
      baseTargetAngle = anguloFiltro;
    }
  } else {
    updateBasePosition();
  }

  updateStatusLed();
}

// Arredonda para múltiplos do passo (ex: 0.25)
static float roundToStep(float v, float step) {
  if (step <= 0.0f) return v;
  return roundf(v / step) * step;
}

// Converte nível (0.00..10.00) para PWM (0..255)  [RS385]
static int nivelParaPwm(float nivel) {
  float n = nivel;
  if (n < SPIN_LEVEL_MIN) n = SPIN_LEVEL_MIN;
  if (n > SPIN_LEVEL_MAX) n = SPIN_LEVEL_MAX;

  // 0.00 -> PWM 0 (motor solto). A partir de 0.25 -> PWM 15, até 10.00 -> 60
  if (n <= SPIN_LEVEL_MIN + SPIN_LEVEL_EPS) return 0;

  float t = (n - SPIN_LEVEL_START_ON) / (SPIN_LEVEL_MAX - SPIN_LEVEL_START_ON);
  t = constrain(t, 0.0f, 1.0f);
  float pwm = SPIN_PWM_MIN_ON + t * (SPIN_PWM_MAX - SPIN_PWM_MIN_ON);
  return ajustarVelocidade((int)roundf(pwm));
}

// Função para ajustar velocidade topspin e backspin dentro do limite de 0 a 255
int ajustarVelocidade(int velocidade) {
  if (velocidade > SPIN_PWM_MAX) return SPIN_PWM_MAX;
  if (velocidade < SPIN_PWM_MIN) return SPIN_PWM_MIN;
  return velocidade;
}

// Função para ajustar ângulo do servo motor dentro do limite de 60 a 120
int ajustarAngulo(int angulo) {
  float limitado = limitarAnguloBase((float)angulo);
  return (int)roundf(limitado);
}

static float limitarAnguloBase(float angulo) {
  const float minG = (float)(SERVO_BASE_MIN_GRAUS + SERVO_BASE_LEFT_GUARD_GRAUS);
  const float maxG = (float)(SERVO_BASE_MAX_GRAUS - SERVO_BASE_RIGHT_GUARD_GRAUS);
  return constrain(angulo, minG, maxG);
}

static void setBaseTarget(float anguloDesejado) {
  float limitado = limitarAnguloBase(anguloDesejado);
  baseTargetAngle = limitado;
  anguloAtual = (int)roundf(limitado);
}

static void updateBasePosition() {
  const unsigned long now = millis();
  if (now - lastBaseUpdateMs < BASE_UPDATE_MS) return;
  lastBaseUpdateMs = now;

  const float erro = baseTargetAngle - baseCurrentAngle;
  if (fabsf(erro) <= BASE_DEADBAND_DEG) {
    baseCurrentAngle = baseTargetAngle;
    return;
  }

  const float passo = constrain(erro, -BASE_MAX_STEP_DEG, BASE_MAX_STEP_DEG);
  baseCurrentAngle += passo;
  escreverBase(baseCurrentAngle);
}

void escreverBase(float anguloDesejado) {
  if (!servoBase.attached()) {
    servoBase.attach(9);
  }
  float anguloLimitado = limitarAnguloBase(anguloDesejado);
  int comandoGraus = (int)roundf(anguloLimitado + SERVO_BASE_TRIM_GRAUS);
  comandoGraus = constrain(comandoGraus, 0, 180);
  const int spanLeft = SERVO_BASE_PULSE_CENTER_US - SERVO_BASE_PULSE_MIN_US;
  const int spanRight = SERVO_BASE_PULSE_MAX_US - SERVO_BASE_PULSE_CENTER_US;
  const int span = min(spanLeft, spanRight);
  const float stepUs = (span > 0) ? ((float)span / 90.0f) : 0.0f;
  int comandoUs = (int)roundf((float)SERVO_BASE_PULSE_CENTER_US + (float)(comandoGraus - 90) * stepUs);
  comandoUs = constrain(comandoUs, SERVO_BASE_PULSE_MIN_US, SERVO_BASE_PULSE_MAX_US);
  servoBase.writeMicroseconds(comandoUs);
}


// Função para parar todos os motores
void pararMotores() {
  motorTopSpin->run(RELEASE);
  motorBackSpin->run(RELEASE);

  velocidadeTopSpin = 0;
  velocidadeBackSpin = 0;
  nivelTopSpin = 0.0f;
  nivelBackSpin = 0.0f;

  spinSeqLen = 0;
  spinStepIndex = 0;
  spinRandomEnabled = false;
  readingSpinRandom = false;
  spinRandomAcc = 0;
  spinTopSteps[0] = 0;
  spinBackSteps[0] = 0;
  spinTopSteps[1] = 0;
  spinBackSteps[1] = 0;
  spinTopSteps[2] = 0;
  spinBackSteps[2] = 0;

  pulsoReservatorio = pulsoReservatorioParado;
  estadoReservatorio = false;
  anguloAtual = 90;
  oscilando = false;

  // Importante: reseta o range para evitar acúmulo de deltas quando o app
  // aplica range sempre a partir do padrão (70..110).
  oscilMinGraus = OSC_DEFAULT_MIN_GRAUS;
  oscilMaxGraus = OSC_DEFAULT_MAX_GRAUS;

  servoReservatorio.writeMicroseconds(pulsoReservatorioParado);
  baseTargetAngle = (float)anguloAtual;
  baseCurrentAngle = (float)anguloAtual;
  escreverBase(anguloAtual);
}

// Função para limitar o pulso do servo do reservatório
int ajustarPulsoReservatorio(int pulso) {
  if (pulso > pulsoReservatorioMax) return pulsoReservatorioMax;
  if (pulso < pulsoReservatorioMin) return pulsoReservatorioMin;
  return pulso;
}

// Função para converter pulso (1000-1400) em percentual (100%-10%) para exibir no app
int calcularPercentualReservatorio(int pulso) {
  if (!estadoReservatorio) return 0; // parado = 0%

  pulso = ajustarPulsoReservatorio(pulso);
  float faixa = (float)(pulsoReservatorioMax - pulsoReservatorioMin); // 400 us
  float t = (float)(pulsoReservatorioMax - pulso) / faixa;            // 0 (lento) -> 1 (rápido)
  float percentualFloat = t * 100.0f;

  // Arredonda para o passo de 10
  int percentual = (int)(percentualFloat + 0.5f);
  percentual = (int)((percentual + 5) / 10) * 10;

  if (percentual > 100) percentual = 100;
  if (percentual < 10)  percentual = 10; // ligado, mas no mínimo
  return percentual;
}

void enviarPercentualReservatorio() {
  if (!estadoReservatorio) {
    BTSerial.println("*P0%*"); // desligado
    return;
  }
  int percentual = calcularPercentualReservatorio(pulsoReservatorio);
  BTSerial.print("*P");
  BTSerial.print(percentual);
  BTSerial.println("%*");
}

void enviarAnguloBase() {
  BTSerial.print("*Q");
  BTSerial.print(anguloAtual);
  BTSerial.println("*");
}

// Função para converter frequência (0.20-0.80) em percentual (10%-100%) para exibir no app
int calcularPercentualOscilacao(float freq) {
  if (!oscilando) return 0; // desligado = 0%
  float f = freq;
  if (f > freqMax) f = freqMax;
  if (f < freqMin) f = freqMin;
  const float faixa = freqMax - freqMin; // 0.60
  float percentualFloat = 10.0f + ((f - freqMin) * 90.0f / faixa); // 10..100
  int percentual = (int)(percentualFloat + 0.5f);
  // Arredonda para passo 10
  percentual = ((percentual + 5) / 10) * 10;
  if (percentual > 100) percentual = 100;
  if (percentual < 10)  percentual = 10;
  return percentual;
}

void enviarVelocidadeTopSpin() {
  // Agora enviamos "nível" (0.00 off; 0.25..10.00 ligado)
  BTSerial.print("*N");
  BTSerial.print(nivelTopSpin, 2);
  BTSerial.println("*");
}

void enviarVelocidadeBackSpin() {
  // Agora enviamos "nível" (0.00 off; 0.25..10.00 ligado)
  BTSerial.print("*O");
  BTSerial.print(nivelBackSpin, 2);
  BTSerial.println("*");
}

void enviarFreqOscilacao() {
  if (!oscilando) {
    BTSerial.println("*R0%*");
    return;
  }
  int percentual = calcularPercentualOscilacao(freqOscilacao);
  BTSerial.print("*R");
  BTSerial.print(percentual);
  BTSerial.println("%*");
}

// NOVO: Telemetria do toggle "oscilando"
void enviarEstadoOscilacao() {
  BTSerial.print("*S");
  BTSerial.print(oscilando ? 1 : 0);
  BTSerial.println("*");
}

void enviarRangeOscilacao() {
  BTSerial.print("*W");
  BTSerial.print(oscilMinGraus);
  BTSerial.print(",");
  BTSerial.print(oscilMaxGraus);
  BTSerial.println("*");
}

void enviarStatusCompleto() {
  enviarVelocidadeTopSpin();
  enviarVelocidadeBackSpin();
  enviarPercentualReservatorio();
  enviarAnguloBase();
  enviarFreqOscilacao();
  enviarEstadoOscilacao();
  enviarRangeOscilacao();
}

void desligarServos() {
  if (servoReservatorio.attached()) {
    servoReservatorio.detach();
  }
  if (servoBase.attached()) {
    servoBase.detach();
  }
  // Força atualização no próximo loop (evita estado inconsistente após detach)
  ultimoEstadoReservatorio = false;
  ultimoPulsoReservatorio = pulsoReservatorioParado;
}

void handleBallPulse() {
  unsigned long now = millis();
  if (now - lastBallIrqMs < BALL_IRQ_GUARD_MS) return;
  lastBallIrqMs = now;

  // A interrupção só marca um candidato; a confirmação acontece no loop
  // (reduz falsos positivos quando motores geram ruído no fio do sensor).
  if (!ballCandidatePending && !ballLatched) {
    ballCandidatePending = true;
    ballCandidateSinceMs = now;
  }
}

static void onBallConfirmed() {
  // Para treino combinado: agenda a mudança de direção com atraso.
  const unsigned long now = millis();
  if (combinedMode > 0 && now - lastCombinedToggleMs >= COMBINED_TOGGLE_MIN_INTERVAL_MS) {
    combinedToggleScheduled = true;
    combinedToggleDueMs = now + COMBINED_TOGGLE_DELAY_MS;
  }

  // Só conta "bola" quando o modo repetições está ativo.
  // Isso evita que o sensor continue somando após o treino finalizar (ballTarget = 0)
  // e também previne overshoot enquanto o loop ainda processa a finalização.
  if (ballTarget == 0 || ballTargetReached) return;

  ballCount++;
  if (ballCount >= ballTarget) {
    ballTargetReached = true;
  }
}

void enviarContagemBolas() {
  BTSerial.print("*C");
  BTSerial.print(ballCount);
  BTSerial.println("*");
}

void enviarFimRepeticao() {
  BTSerial.println("*C_DONE*");
}

void resetContagem(bool clearTarget) {
  noInterrupts();
  ballCount = 0;
  ballTargetReached = false;
  lastBallHitMs = 0;
  ballCandidatePending = false;
  ballCandidateSinceMs = 0;
  lastBallIrqMs = 0;
  combinedToggleScheduled = false;
  combinedToggleDueMs = 0;
  lastCombinedToggleMs = 0;
  if (clearTarget) {
    ballTarget = 0;
  }
  interrupts();

  ballLatched = false;
  ballReleaseSinceMs = 0;
}

// ===== LED RGB helpers =====
static void applyLedColor(uint8_t r, uint8_t g, uint8_t b) {
  const uint8_t sr = (uint16_t)r * LED_BRIGHTNESS / 255;
  const uint8_t sg = (uint16_t)g * LED_BRIGHTNESS / 255;
  const uint8_t sb = (uint16_t)b * LED_BRIGHTNESS / 255;

  if (LED_COMMON_ANODE) {
    analogWrite(LED_PIN_R, 255 - sr);
    analogWrite(LED_PIN_G, 255 - sg);
    analogWrite(LED_PIN_B, 255 - sb);
  } else {
    analogWrite(LED_PIN_R, sr);
    analogWrite(LED_PIN_G, sg);
    analogWrite(LED_PIN_B, sb);
  }
}

static void updateStatusLed() {
  const int stateRaw = digitalRead(BT_STATE_PIN);
  btConnected = BT_STATE_ACTIVE_HIGH ? (stateRaw == HIGH) : (stateRaw == LOW);

  const bool wheelsRunning = (velocidadeTopSpin > 0 || velocidadeBackSpin > 0);
  const bool reservoirRunning = estadoReservatorio;

  if (wheelsRunning && reservoirRunning) {
    // vermelho
    applyLedColor(255, 0, 0);
  } else if (wheelsRunning) {
    // amarelo
    applyLedColor(220, 80, 0);
  } else if (btConnected) {
    // azul
    applyLedColor(0, 0, 255);
  } else {
    // verde (robô ligado)
    applyLedColor(0, 255, 0);
  }
}
