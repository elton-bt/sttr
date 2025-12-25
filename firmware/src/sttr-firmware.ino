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

const int SERVO_BASE_MIN_GRAUS = 75;
const int SERVO_BASE_MAX_GRAUS = 105;

// Variáveis e estados iniciais dos motores
int velocidadeTopSpin = 0;
int velocidadeBackSpin = 0;
const int pulsoReservatorioParado = 1500;
const int pulsoReservatorioMin = 1000; // 100% da velocidade
const int pulsoReservatorioMax = 1400; // 10% da velocidade
int pulsoReservatorio = pulsoReservatorioParado;
bool estadoReservatorio = false;
int stepVelocidade = 2; // Changed from float to int to avoid float truncation
int stepAngulacao = 2;
const int stepServoReservatorio = 25;

void enviarPercentualReservatorio();
void enviarAnguloBase();
void enviarVelocidadeTopSpin();
void enviarVelocidadeBackSpin();
void enviarFreqOscilacao();

void escreverBase(int anguloDesejado);

// Variável para receber os comandos via serial
char comando = 0;

// Controle de oscilação
float freqOscilacao = 0.2; // Frequência inicial (Hz)
const float freqMin = 0.05; // Frequência mínima (mais lento)
const float freqMax = 0.8;  // Frequência máxima (mais rápido)
const float freqStep = 0.02; // Passo de ajuste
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
}

void loop() {
  // Controle simples do servo do reservatório (parado em 1500us)
  if (estadoReservatorio) {
    servoReservatorio.writeMicroseconds(pulsoReservatorio);
  } else {
    servoReservatorio.writeMicroseconds(pulsoReservatorioParado);
  }

 
  // Verifica se há dados recebidos via bluetooth
  if (BTSerial.available() > 0) {
    comando = BTSerial.read();

    switch (comando) {
      // Controles dos motores de lançamento
      
      case 'A': // Aumentar velocidade do motor topspin
        velocidadeTopSpin = ajustarVelocidade(velocidadeTopSpin + stepVelocidade);
        motorTopSpin->setSpeed(velocidadeTopSpin);
        motorTopSpin->run(BACKWARD);
        Serial.print("Velocidade topspin: ");
        Serial.println(velocidadeTopSpin);
        enviarVelocidadeTopSpin();
        break;
        
      case 'B': // Diminuir velocidade do motor topspin
        velocidadeTopSpin = ajustarVelocidade(velocidadeTopSpin - stepVelocidade);
        motorTopSpin->setSpeed(velocidadeTopSpin);
        motorTopSpin->run(BACKWARD);
        Serial.print("Velocidade topspin: ");
        Serial.println(velocidadeTopSpin);
        enviarVelocidadeTopSpin();
        break;
        
      case 'Z': // Aumentar velocidade do motor backspin
        velocidadeBackSpin = ajustarVelocidade(velocidadeBackSpin + stepVelocidade);
        motorBackSpin->setSpeed(velocidadeBackSpin);
        motorBackSpin->run(FORWARD);
        Serial.print("Velocidade backspin: ");
        Serial.println(velocidadeBackSpin);
        enviarVelocidadeBackSpin();
        break;
        
      case 'D': // Diminuir velocidade do motor backspin
        velocidadeBackSpin = ajustarVelocidade(velocidadeBackSpin - stepVelocidade);
        motorBackSpin->setSpeed(velocidadeBackSpin);
        motorBackSpin->run(FORWARD);
        Serial.print("Velocidade backspin: ");
        Serial.println(velocidadeBackSpin);
        enviarVelocidadeBackSpin();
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
        break;
        
      case 'F': { // Aumentar velocidade do reservatório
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
        
      case 'G': { // Diminuir velocidade do reservatório
        int novoPulso = ajustarPulsoReservatorio(pulsoReservatorio + stepServoReservatorio);
        if (novoPulso == pulsoReservatorio) { // já no mínimo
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

      // Botão de emergência
      case 'H':
        pararMotores();
        Serial.println("Parada de emergência ativada.");
        break;

      // Controle da oscilação do servo da base
      case 'K':
        oscilando = !oscilando;
        if (oscilando) {
          // Calcula a fase para manter o ângulo atual
          float t = (millis() - tempoInicioOscilacao) / 1000.0;
          float v = constrain((anguloAtual - 90.0f) / 15.0f, -1.0f, 1.0f);
          faseOscilacao = asin(v); // 15.0 = amplitude
          tempoInicioOscilacao = millis() - (faseOscilacao / (2 * PI * freqOscilacao)) * 1000.0;
        }
        Serial.println(oscilando ? "Oscilação ativada." : "Oscilação desativada.");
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
/*
 Mapa de posições específicas para lançamento

            MESA
            
          P1| P4 P7
 Robo     P2| P5 P8
          P3| P6 P9
          
 */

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
    
      default:
        break;
    }
  }
  if (oscilando) {
    float t = (millis() - tempoInicioOscilacao) / 1000.0; // tempo em segundos
    float amplitude = 15.0; // metade da variação total (30 graus de 75 a 105)
    float offset = 90.0;    // ângulo central
    float alvo = offset + amplitude * sin(2 * PI * freqOscilacao * t);
    anguloAtual = anguloAtual + 0.20f * (alvo - anguloAtual); // filtro para suavizar
    escreverBase((int)anguloAtual);
  }  
}

// Função para ajustar velocidade topspin e backspin dentro do limite de 0 a 140
int ajustarVelocidade(int velocidade) {
  if (velocidade > 60) return 60;
  if (velocidade < 20) return 20;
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

  motorTopSpin->setSpeed(velocidadeTopSpin);
  motorTopSpin->run(BACKWARD);

  motorBackSpin->setSpeed(velocidadeBackSpin);
  motorBackSpin->run(FORWARD);

  escreverBase(anguloAtual);

  Serial.println("Configuração de posição realizada:");
  Serial.print("TopSpin: ");
  Serial.println(velocidadeTopSpin);
  Serial.print("BackSpin: ");
  Serial.println(velocidadeBackSpin);
  Serial.print("Ângulo: ");
  Serial.println(anguloAtual);
}

// Função para parar todos os motores
void pararMotores() {
  motorTopSpin->run(RELEASE);
  motorBackSpin->run(RELEASE);

  velocidadeTopSpin = 0;
  velocidadeBackSpin = 0;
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
  pulso = ajustarPulsoReservatorio(pulso);
  float faixa = (float)(pulsoReservatorioMax - pulsoReservatorioMin);
  float percentualFloat = 10.0f + ((pulsoReservatorioMax - pulso) * 90.0f) / faixa;
  int percentual = (int)((percentualFloat / 5.0f) + 0.5f) * 5; // arredonda para múltiplos de 5
  if (percentual > 100) percentual = 100;
  if (percentual < 10) percentual = 10;
  return percentual;
}

void enviarPercentualReservatorio() {
  if (!estadoReservatorio) {
    BTSerial.println("*P0%*");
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

// Função para converter frequência (freqMin-freqMax) em percentual (10%-100%) para exibir no app
int calcularPercentualOscilacao(float freq) {
  float f = freq;
  if (f > freqMax) f = freqMax;
  if (f < freqMin) f = freqMin;
  float faixa = freqMax - freqMin;
  float percentualFloat = 10.0 + ((f - freqMin) * 90.0 / faixa);
  int percentual = (int)percentualFloat;
  if (percentual > 100) percentual = 100;
  if (percentual < 10) percentual = 10;
  return percentual;
}

void enviarVelocidadeTopSpin() {
  BTSerial.print("*N");
  BTSerial.print(velocidadeTopSpin);
  BTSerial.println("*");
}

void enviarVelocidadeBackSpin() {
  BTSerial.print("*O");
  BTSerial.print(velocidadeBackSpin);
  BTSerial.println("*");
}

void enviarFreqOscilacao() {
  int percentual = calcularPercentualOscilacao(freqOscilacao);
  BTSerial.print("*R");
  BTSerial.print(percentual);
  BTSerial.println("%*");
}
