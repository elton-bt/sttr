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

// Ajuste fino do zero do servo da base.
// Se ao mandar 90° a base fica ~10° para a ESQUERDA, use +10 aqui.
// Se ficar para a DIREITA, use um valor negativo.
const int SERVO_BASE_TRIM_GRAUS = -10;

const int SERVO_BASE_MIN_GRAUS = 60;
const int SERVO_BASE_MAX_GRAUS = 120;

// ====== Escala nova (app): 0.00 -> 10.00 (passo 0.25)
// Mapeamento interno (PWM do shield): 0 -> 60
static const float SPIN_LEVEL_MIN = 0.0f;
static const float SPIN_LEVEL_MAX = 10.0f;
static const float SPIN_LEVEL_STEP = 0.25f;
static const float SPIN_LEVEL_EPS = 1e-3f; // para tratar 0 com tolerância
static const float SPIN_LEVEL_START_ON = 0.25f; // nível mínimo para acionar motor

static const int SPIN_PWM_MIN = 0;
static const int SPIN_PWM_MAX = 60;
static const int SPIN_PWM_MIN_ON = 15; // PWM mínimo efetivo (roda começa a girar)

// Variáveis e estados iniciais dos motores
int velocidadeTopSpin = 0;   // PWM efetivo (15..60 quando ligado)
int velocidadeBackSpin = 0;  // PWM efetivo (15..60 quando ligado)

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

int oscilMinGraus = 75;   // padrão inicial
int oscilMaxGraus = 105;  // padrão inicial
const int oscilRangeMin = 60;
const int oscilRangeMax = 120;
const int oscilRangeStep = 2;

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

void escreverBase(int anguloDesejado);

// Variável para receber os comandos via serial
char comando = 0;

// Controle de oscilação
float freqOscilacao = 0.2; // passa a ser o mínimo ligado (10%)
const float freqMin = 0.20; // 10%
const float freqMax = 0.80; // 100%
const float freqStep = 0.02; // mantém passo
unsigned long tempoInicioOscilacao = 0;
float faseOscilacao = 0.0;

void setup() {
  // Inicializa a comunicação serial
  Serial.begin(9600);
  BTSerial.begin(38400);     // Comunicação com o módulo HC-05
  BTSerial.println("Pronto para receber comandos via bluetooth.");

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
}

void loop() {
  // Escreve no servo do reservatório só quando muda estado ou pulso
  if (estadoReservatorio != ultimoEstadoReservatorio ||
      pulsoReservatorio != ultimoPulsoReservatorio) {
    if (estadoReservatorio) {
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

      // Controle do servo motor para movimento horizontal
      case 'I': // Girar base para a direita
        {
          int novoAngulo = ajustarAngulo(anguloAtual - stepAngulacao);
          if (novoAngulo != anguloAtual) {
            anguloAtual = novoAngulo;
            escreverBase(anguloAtual);
            Serial.print("Base direita ângulo: ");
            Serial.println(anguloAtual);
          }
          enviarAnguloBase();
        }
        break;
        
      case 'J': // Girar base para a esquerda
        {
          int novoAngulo = ajustarAngulo(anguloAtual + stepAngulacao);
          if (novoAngulo != anguloAtual) {
            anguloAtual = novoAngulo;
            escreverBase(anguloAtual);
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
      case 'T': // Configurar para posição P1
        configurarPosicao(50, 50, 105);
        break;

      case 'V': // Configurar para posição P2
        configurarPosicao(45, 45, 90);
        break;
 
      case 'X': // Configurar para posição P3
        configurarPosicao(50, 50, 75);
        break;

      case '4': // Configurar para posição P4
        configurarPosicao(80, 80, 105);
        break;

      case 'Y': // Configurar para posição P5
        configurarPosicao(75, 75, 90);
        break;

      case '6': // Configurar para posição P6
        configurarPosicao(80, 80, 75);
        break;

      case '7': // Configurar para posição P7
        configurarPosicao(120, 120, 105);
        break;

      case '8': // Configurar para posição P8
        configurarPosicao(115, 115, 90);
        break;

      case '9': // Configurar para posição P9
        configurarPosicao(120, 120, 75);
        break;
    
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

  if (oscilando) {
    float t = (millis() - tempoInicioOscilacao) / 1000.0;
    float alvo = oscilMinGraus + (oscilMaxGraus - oscilMinGraus) * 0.5f
               + (oscilMaxGraus - oscilMinGraus) * 0.5f * sin(2 * PI * freqOscilacao * t);
    anguloAtual = anguloAtual + 0.20f * (alvo - anguloAtual);
    escreverBase((int)anguloAtual);
  }  
}

// Arredonda para múltiplos do passo (ex: 0.25)
static float roundToStep(float v, float step) {
  if (step <= 0.0f) return v;
  return roundf(v / step) * step;
}

// Converte nível (0.00..10.00) para PWM (0..60)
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

static float pwmParaNivel(int pwm) {
  int p = ajustarVelocidade(pwm);
  if (p <= 0) return 0.0f;
  float t = (float)(p - SPIN_PWM_MIN_ON) / (float)(SPIN_PWM_MAX - SPIN_PWM_MIN_ON);
  t = constrain(t, 0.0f, 1.0f);
  float nivel = SPIN_LEVEL_START_ON + t * (SPIN_LEVEL_MAX - SPIN_LEVEL_START_ON);
  return roundToStep(nivel, SPIN_LEVEL_STEP);
}

// Função para ajustar velocidade topspin e backspin dentro do limite de 0 a 60
int ajustarVelocidade(int velocidade) {
  if (velocidade > SPIN_PWM_MAX) return SPIN_PWM_MAX;
  if (velocidade < SPIN_PWM_MIN) return SPIN_PWM_MIN;
  return velocidade;
}

// Função para ajustar ângulo do servo motor dentro do limite de 75 a 105
int ajustarAngulo(int angulo) {
  if (angulo > SERVO_BASE_MAX_GRAUS) return SERVO_BASE_MAX_GRAUS;
  if (angulo < SERVO_BASE_MIN_GRAUS) return SERVO_BASE_MIN_GRAUS;
  return angulo;
}

void escreverBase(int anguloDesejado) {
  int anguloLimitado = ajustarAngulo(anguloDesejado);
  int comandoServo = constrain(anguloLimitado + SERVO_BASE_TRIM_GRAUS, 0, 180);
  servoBase.write(comandoServo);
}


// Função para ajustar velocidade e angulo para posições específicas
void configurarPosicao(int topSpin, int backSpin, int angulo) {
  velocidadeTopSpin = ajustarVelocidade(topSpin);
  velocidadeBackSpin = ajustarVelocidade(backSpin);
  anguloAtual = ajustarAngulo(angulo);

  // Mantém os níveis coerentes com o PWM setado por preset
  nivelTopSpin = pwmParaNivel(velocidadeTopSpin);
  nivelBackSpin = pwmParaNivel(velocidadeBackSpin);

  motorTopSpin->setSpeed(velocidadeTopSpin);
  motorTopSpin->run(BACKWARD);

  motorBackSpin->setSpeed(velocidadeBackSpin);
  motorBackSpin->run(FORWARD);

  escreverBase(anguloAtual);

  Serial.println("Configuração de posição realizada:");
  Serial.print("TopSpin PWM: ");
  Serial.print(velocidadeTopSpin);
  Serial.print("  nivel: ");
  Serial.println(nivelTopSpin, 1);

  Serial.print("BackSpin PWM: ");
  Serial.print(velocidadeBackSpin);
  Serial.print("  nivel: ");
  Serial.println(nivelBackSpin, 1);

  Serial.print("Ângulo: ");
  Serial.println(anguloAtual);

  // Telemetria p/ sincronizar o app após presets
  enviarVelocidadeTopSpin();
  enviarVelocidadeBackSpin();
  enviarAnguloBase();
}

// Função para parar todos os motores
void pararMotores() {
  motorTopSpin->run(RELEASE);
  motorBackSpin->run(RELEASE);

  velocidadeTopSpin = 0;
  velocidadeBackSpin = 0;
  nivelTopSpin = 0.0f;
  nivelBackSpin = 0.0f;

  pulsoReservatorio = pulsoReservatorioParado;
  estadoReservatorio = false;
  anguloAtual = 90;
  oscilando = false;

  servoReservatorio.writeMicroseconds(pulsoReservatorioParado);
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
