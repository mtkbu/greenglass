#define SIM_WOKWI 1   // <- simulation Wokwi (fichier généré à partir de GreenGlass.ino)
/*
 * ============================================================================
 *  GreenGlass — dispositif portable de surveillance de signes vitaux
 *  Prototype pédagogique (Thème 4 « Santé connectée », BNRcompany)
 * ----------------------------------------------------------------------------
 *  Carte      : ESP32-C3 SuperMini (alimentée en USB par un powerbank ou le PC)
 *  Capteurs   : MAX30102 (I2C)  -> fréquence cardiaque + SpO2
 *               LM35 (analogique) -> température cutanée
 *  Sortie     : LED verte qui pulse à chaque battement
 *  Liaison    : Bluetooth Low Energy (serveur GATT « GreenGlass »)
 *
 *  ATTENTION : ce code n'est PAS un dispositif médical. La SpO2 n'est pas
 *  calibrée et la tension affichée n'est qu'une valeur indicative.
 *
 *  Contrat de données (identique dans l'appli Flutter) : voir CONTRAT_BLE.md
 * ============================================================================
 */

#include <Arduino.h>
#include <Wire.h>
#include <ArduinoJson.h>

// ----------------------------------------------------------------------------
//  MODES DE COMPILATION
// ----------------------------------------------------------------------------
// SIM_WOKWI = 1 : simulation dans Wokwi (pas de BLE, pas de MAX30102 réel,
//                 données de démonstration, température lue sur un potentiomètre)
// SIM_WOKWI = 0 : matériel réel (BLE + MAX30102 + LM35)
#ifndef SIM_WOKWI
#define SIM_WOKWI 0
#endif

// DEMO_DEFAULT = 1 : démarre en mode démo (données simulées, même en BLE réel).
// L'appli peut aussi l'activer ou le couper par la commande {"demo":true}.
#ifndef DEMO_DEFAULT
#define DEMO_DEFAULT 0
#endif

#if !SIM_WOKWI
  #include <NimBLEDevice.h>
  #include "MAX30105.h"      // bibliothèque SparkFun MAX3010x (gère aussi le MAX30102)
#endif

// ----------------------------------------------------------------------------
//  BROCHES (à vérifier sur votre SuperMini)
// ----------------------------------------------------------------------------
const uint8_t PIN_SDA  = 8;   // I2C SDA -> MAX30102
const uint8_t PIN_SCL  = 9;   // I2C SCL -> MAX30102
const uint8_t PIN_LM35 = 4;   // sortie du LM35 (entrée ADC valide sur l'ESP32-C3)
const uint8_t PIN_LED  = 5;   // LED verte + résistance 220 ohms

// ----------------------------------------------------------------------------
//  UUID BLE (à reprendre à l'identique dans l'appli : lib/config.dart)
// ----------------------------------------------------------------------------
#define BLE_DEVICE_NAME  "GreenGlass"
#define SERVICE_UUID     "7a1c0001-6b5e-4b8e-9d3a-9c1f6a2b0001"
#define DATA_CHAR_UUID   "7a1c0002-6b5e-4b8e-9d3a-9c1f6a2b0001"   // NOTIFY + READ (JSON)
#define CMD_CHAR_UUID    "7a1c0003-6b5e-4b8e-9d3a-9c1f6a2b0001"   // WRITE (JSON)

// ----------------------------------------------------------------------------
//  RÉGLAGES DES MESURES
// ----------------------------------------------------------------------------
const uint32_t FINGER_IR_MIN   = 50000;  // signal IR minimal pour considérer le doigt posé
const float    TEMP_OFFSET     = 0.0f;   // correction de calibration du LM35 (°C), à régler
const uint16_t LM35_SAMPLES    = 32;     // moyenne de lectures ADC (l'ADC de l'ESP32 est bruité)
const uint32_t PUBLISH_MS      = 1000;   // période d'envoi BLE / Serial
const uint32_t BEAT_TIMEOUT_MS = 4000;   // sans battement pendant 4 s -> BPM inconnu
const uint16_t SPO2_WINDOW     = 400;    // 400 échantillons à 100 Hz = 4 s de signal
const float    BASELINE_ALPHA  = 0.025f; // filtre passe-haut (~0,4 s) : retire la dérive lente, garde le pouls
const uint8_t  LED_BRIGHTNESS  = 60;     // luminosité des LED du MAX30102 (0-255) : à ajuster si le signal est faible ou saturé
const float    BEAT_MIN_AMP    = 60.0f;  // amplitude minimale du pouls (unités brutes) pour détecter un battement

// Seuils d'alerte PAR DÉFAUT (à faire valider par un professionnel de santé).
const int   HR_WARN_HIGH = 120, HR_WARN_LOW = 50;
const int   HR_CRIT_HIGH = 150, HR_CRIT_LOW = 40;
const int   SPO2_WARN    = 95,  SPO2_CRIT   = 92;
const float TEMP_WARN    = 37.5f, TEMP_CRIT = 39.0f;  // température CUTANÉE

// ----------------------------------------------------------------------------
//  ÉTAT GLOBAL
// ----------------------------------------------------------------------------
struct Vitals {
  int   hr      = -1;       // -1 = inconnu (envoyé en null)
  int   spo2    = -1;
  float temp    = 0.0f;
  int   bpSys   = -1;
  int   bpDia   = -1;
  const char* bpSrc = "none";   // "none" | "estimate" | "manual"
  bool  finger  = false;
  const char* alert = "none";   // "none" | "warning" | "critical"
};

Vitals   vitals;
bool     demoMode        = (DEMO_DEFAULT != 0) || (SIM_WOKWI != 0);
int      manualSys       = -1;      // tension saisie dans l'appli (remplace l'estimation)
int      manualDia       = -1;
uint32_t lastPublish     = 0;
uint32_t ledOffAt        = 0;       // instant d'extinction de la LED (impulsion non bloquante)

#if !SIM_WOKWI
// --- Capteur ---
MAX30105 particleSensor;
bool     sensorOk        = false;
uint32_t lastSensorTry   = 0;

// --- Détection de battements ---
const uint8_t RATE_SIZE  = 4;
int      rates[RATE_SIZE] = {0};
uint8_t  rateSpot        = 0;
uint8_t  rateCount       = 0;
uint32_t lastBeatMs      = 0;
uint32_t lastIr          = 0;
float    lpY = 0, ampEnv = 0;      // signal filtré et enveloppe d'amplitude
bool     armed = false;            // détecteur armé (le signal est repassé sous zéro)
uint8_t  rejects = 0;              // intervalles incohérents consécutifs

// --- SpO2 (rapport de rapports, fenêtre glissante) ---
float    baseRed = 0, baseIr = 0;
bool     baseInit = false;
double   sumRed = 0, sumIr = 0, sqRed = 0, sqIr = 0;
uint16_t winCount = 0;
float    spo2Avg[4] = {0};
uint8_t  spo2Idx = 0, spo2Count = 0;
uint32_t spo2LastMs = 0;

// --- BLE ---
NimBLEServer*         bleServer = nullptr;
NimBLECharacteristic* dataChar  = nullptr;
bool                  bleConnected = false;
#endif

// --- Générateur du mode démo ---
uint32_t nextDemoBeat = 0;
float    demoHr = 72, demoSpo2 = 97.5f, demoTemp = 33.8f;

// ============================================================================
//  OUTILS
// ============================================================================
const uint32_t LED_PULSE_MS = 80;   // durée de l'impulsion de la LED à chaque battement
void pulseLed(uint32_t now) { ledOffAt = now + LED_PULSE_MS; }

void updateLed(uint32_t now) {
  digitalWrite(PIN_LED, (int32_t)(ledOffAt - now) > 0 ? HIGH : LOW);
}

// Convertit un entier (ou -1) en "123" ou "null" pour le JSON.
void fmtInt(char* out, size_t n, int v) {
  if (v < 0) snprintf(out, n, "null"); else snprintf(out, n, "%d", v);
}

// ============================================================================
//  TEMPÉRATURE (LM35 : 10 mV par degré Celsius)
// ============================================================================
float readTemperatureC() {
#if SIM_WOKWI
  // Wokwi : un potentiomètre simule la sortie du capteur (30 à 40 °C).
  return 30.0f + (analogRead(PIN_LM35) / 4095.0f) * 10.0f;
#else
  uint32_t acc = 0;
  for (uint16_t i = 0; i < LM35_SAMPLES; i++) acc += analogReadMilliVolts(PIN_LM35);
  float mv = acc / (float)LM35_SAMPLES;
  return mv / 10.0f + TEMP_OFFSET;
#endif
}

// ============================================================================
//  TENSION : valeur INDICATIVE, NON MÉDICALE.
//  Aucun capteur ne la mesure. On en donne une estimation grossière à partir de
//  la fréquence cardiaque, uniquement pour alimenter l'interface. La vraie
//  valeur doit venir d'un tensiomètre du commerce, saisie dans l'appli.
// ============================================================================
void estimateBloodPressure(int hr, int& sys, int& dia) {
  float s = 112.0f + (hr - 72) * 0.30f;
  float d = 72.0f  + (hr - 72) * 0.15f;
  sys = constrain((int)(s + 0.5f), 90, 160);
  dia = constrain((int)(d + 0.5f), 55, 100);
}

// ============================================================================
//  ALERTES
// ============================================================================
const char* computeAlert(const Vitals& v) {
  if (!v.finger) return "none";   // pas de mesure fiable sans doigt
  bool crit = false, warn = false;
  if (v.spo2 >= 0) {
    if (v.spo2 < SPO2_CRIT) crit = true; else if (v.spo2 < SPO2_WARN) warn = true;
  }
  if (v.hr >= 0) {
    if (v.hr >= HR_CRIT_HIGH || v.hr <= HR_CRIT_LOW) crit = true;
    else if (v.hr > HR_WARN_HIGH || v.hr < HR_WARN_LOW) warn = true;
  }
  if (v.temp >= TEMP_CRIT) crit = true; else if (v.temp >= TEMP_WARN) warn = true;
  return crit ? "critical" : (warn ? "warning" : "none");
}

// ============================================================================
//  MODE DÉMO : données simulées réalistes (FC 60-100, SpO2 95-100, T 32-35)
// ============================================================================
void demoStep(uint32_t now) {
  float t = now / 1000.0f;
  demoHr   = 76 + 9 * sinf(t / 23.0f) + (random(-20, 21) / 10.0f);
  demoSpo2 = 97.5f + 1.2f * sinf(t / 41.0f) + (random(-5, 6) / 10.0f);
  demoTemp = 33.8f + 0.4f * sinf(t / 67.0f) + (random(-3, 4) / 100.0f);
  vitals.hr     = constrain((int)(demoHr + 0.5f), 60, 100);
  vitals.spo2   = constrain((int)(demoSpo2 + 0.5f), 95, 100);
#if !SIM_WOKWI
  vitals.temp   = constrain(demoTemp, 32.0f, 35.0f);   // (sous Wokwi, la température vient du potentiomètre)
#endif
  vitals.finger = true;
}

// ============================================================================
//  CAPTEUR MAX30102 (matériel réel uniquement)
// ============================================================================
#if !SIM_WOKWI

bool initSensor() {
  if (!particleSensor.begin(Wire, I2C_SPEED_FAST)) return false;
  // moyenne 4, mode rouge+IR (2), 400 Hz brut -> 100 échantillons/s,
  // largeur d'impulsion 411 µs, plage ADC 4096
  particleSensor.setup(LED_BRIGHTNESS, 4, 2, 400, 411, 4096);
  return true;
}

void resetMeasurements() {
  rateSpot = 0; rateCount = 0; lastBeatMs = 0; lpY = 0; ampEnv = 0; armed = false; rejects = 0;
  baseInit = false; sumRed = sumIr = sqRed = sqIr = 0; winCount = 0;
  spo2Idx = 0; spo2Count = 0;
}

// Calcule la SpO2 sur une fenêtre complète (rapport de rapports, formule de Maxim).
void finishSpo2Window(uint32_t now) {
  double dcR = sumRed / winCount, dcI = sumIr / winCount;
  double acR = sqrt(sqRed / winCount), acI = sqrt(sqIr / winCount);
  sumRed = sumIr = sqRed = sqIr = 0; winCount = 0;
  if (dcR <= 0 || dcI <= 0 || acI <= 0) return;
  double R = (acR / dcR) / (acI / dcI);
  double s = -45.060 * R * R + 30.354 * R + 94.845;   // approximation NON calibrée
  if (s < 70 || s > 100.5) {                           // valeur aberrante : fenêtre ignorée
    if (s > 100.5) s = 100;
    else return;
  }
  spo2Avg[spo2Idx] = (float)s;
  spo2Idx = (spo2Idx + 1) % 4;
  if (spo2Count < 4) spo2Count++;
  spo2LastMs = now;
}

// Détecteur de battements : filtre passe-bas (~3 Hz) puis franchissement montant d'un seuil
// proportionnel à l'amplitude du pouls (fonctionne quelle que soit la luminosité de la LED).
bool detectBeat(float ac, uint32_t now) {
  lpY += 0.2f * (ac - lpY);
  float a = fabsf(lpY);
  ampEnv = (a > ampEnv) ? a : ampEnv * 0.998f;          // l'enveloppe décroît en ~5 s
  if (ampEnv < BEAT_MIN_AMP) { armed = false; return false; }   // signal trop faible : doigt mal posé
  if (lpY < 0) armed = true;                            // ré-armement : le signal repasse sous zéro
  if (armed && lpY > 0.3f * ampEnv && (now - lastBeatMs) > 300) { armed = false; return true; }
  return false;
}

// Enregistre l'intervalle entre deux battements (rejette les valeurs incohérentes).
void registerBeat(uint32_t now) {
  if (lastBeatMs != 0) {
    float bpm = 60000.0f / (float)(now - lastBeatMs);
    bool ok = (bpm > 30 && bpm < 220);
    if (ok && rateCount >= 3) {
      float avg = 0;
      for (uint8_t i = 0; i < rateCount; i++) avg += rates[i];
      avg /= rateCount;
      if (fabsf(bpm - avg) > 0.4f * avg) ok = false;    // saut > 40 % : probablement une erreur
    }
    if (ok) {
      rates[rateSpot++] = (int)bpm;
      rateSpot %= RATE_SIZE;
      if (rateCount < RATE_SIZE) rateCount++;
      rejects = 0;
    } else if (++rejects >= 3) {                        // 3 rejets de suite : le rythme a vraiment changé
      rateCount = 0; rateSpot = 0; rejects = 0;
    }
  }
  lastBeatMs = now;
  pulseLed(now);
}

// Traite UN échantillon (appelé pour chaque point du FIFO du capteur).
void onSample(uint32_t red, uint32_t ir, uint32_t now) {
  lastIr = ir;
  vitals.finger = (ir > FINGER_IR_MIN);
  if (!vitals.finger) { resetMeasurements(); return; }

  // --- Composante continue (filtre lent) ---
  if (!baseInit) { baseRed = red; baseIr = ir; baseInit = true; }
  baseRed += BASELINE_ALPHA * ((float)red - baseRed);
  baseIr  += BASELINE_ALPHA * ((float)ir  - baseIr);
  float acR = (float)red - baseRed, acI = (float)ir - baseIr;

  // --- Battements ---
  if (detectBeat(acI, now)) registerBeat(now);

  // --- SpO2 : accumulation sur une fenêtre de 4 s ---
  sumRed += red; sumIr += ir; sqRed += (double)acR * acR; sqIr += (double)acI * acI;
  if (++winCount >= SPO2_WINDOW) finishSpo2Window(now);
}

// Lecture NON BLOQUANTE du FIFO du capteur.
void pollSensor(uint32_t now) {
  if (!sensorOk) {
    if (now - lastSensorTry > 5000) {
      lastSensorTry = now;
      sensorOk = initSensor();
      Serial.println(sensorOk ? F("MAX30102 initialisé") : F("MAX30102 NON détecté (vérifier câblage SDA/SCL/3V3/GND)"));
    }
    vitals.finger = false;
    return;
  }
  particleSensor.check();
  while (particleSensor.available()) {
    uint32_t red = particleSensor.getFIFORed();
    uint32_t ir  = particleSensor.getFIFOIR();
    particleSensor.nextSample();
    onSample(red, ir, now);
  }
}

// Met à jour hr / spo2 dans la structure Vitals à partir des mesures accumulées.
void computeSensorVitals(uint32_t now) {
  vitals.hr = -1;
  vitals.spo2 = -1;
  if (!vitals.finger) return;
  if (rateCount > 0 && (now - lastBeatMs) < BEAT_TIMEOUT_MS) {
    int sum = 0;
    for (uint8_t i = 0; i < rateCount; i++) sum += rates[i];
    vitals.hr = sum / rateCount;
  }
  if (spo2Count > 0 && (now - spo2LastMs) < 12000) {
    float s = 0;
    for (uint8_t i = 0; i < spo2Count; i++) s += spo2Avg[i];
    vitals.spo2 = constrain((int)(s / spo2Count + 0.5f), 70, 100);
  }
}

// ============================================================================
//  BLE
// ============================================================================
// Commande JSON reçue de l'appli : {"demo":true} | {"bp_sys":120,"bp_dia":80} | {"clear_bp":true}
void handleCommand(const char* text, size_t len) {
  JsonDocument doc;
  if (deserializeJson(doc, text, len)) return;
  if (doc["demo"].is<bool>()) demoMode = doc["demo"].as<bool>();
  if (doc["bp_sys"].is<int>() && doc["bp_dia"].is<int>()) {
    manualSys = doc["bp_sys"].as<int>();
    manualDia = doc["bp_dia"].as<int>();
  }
  if (doc["clear_bp"].is<bool>() && doc["clear_bp"].as<bool>()) { manualSys = -1; manualDia = -1; }
}

class ServerCallbacks : public NimBLEServerCallbacks {
  void onConnect(NimBLEServer* s, ble_gap_conn_desc* desc) override { bleConnected = true; }
  void onDisconnect(NimBLEServer* s) override {
    bleConnected = false;
    NimBLEDevice::startAdvertising();       // reconnexion automatique : on se ré-annonce
  }
};

class CmdCallbacks : public NimBLECharacteristicCallbacks {
  void onWrite(NimBLECharacteristic* c) override {
    std::string v = c->getValue();
    handleCommand(v.c_str(), v.length());
  }
};

void setupBle() {
  NimBLEDevice::init(BLE_DEVICE_NAME);
  NimBLEDevice::setMTU(247);                // le JSON dépasse les 20 octets du MTU par défaut
  bleServer = NimBLEDevice::createServer();
  bleServer->setCallbacks(new ServerCallbacks());

  NimBLEService* svc = bleServer->createService(SERVICE_UUID);
  dataChar = svc->createCharacteristic(DATA_CHAR_UUID, NIMBLE_PROPERTY::READ | NIMBLE_PROPERTY::NOTIFY);
  NimBLECharacteristic* cmd = svc->createCharacteristic(
      CMD_CHAR_UUID, NIMBLE_PROPERTY::WRITE | NIMBLE_PROPERTY::WRITE_NR);
  cmd->setCallbacks(new CmdCallbacks());
  svc->start();

  NimBLEAdvertising* adv = NimBLEDevice::getAdvertising();
  adv->addServiceUUID(SERVICE_UUID);
  adv->setScanResponse(true);
  adv->start();
}
#endif  // !SIM_WOKWI

// ============================================================================
//  CONSTRUCTION ET ENVOI DU JSON
// ============================================================================
// {"hr":72,"spo2":98,"temp":33.5,"bp_sys":118,"bp_dia":76,"bp_src":"estimate",
//  "finger":true,"alert":"none","demo":false,"ts":12345}
size_t buildJson(char* out, size_t n, const Vitals& v, uint32_t nowMs) {
  char hr[8], sp[8], bs[8], bd[8];
  fmtInt(hr, sizeof hr, v.hr);
  fmtInt(sp, sizeof sp, v.spo2);
  fmtInt(bs, sizeof bs, v.bpSys);
  fmtInt(bd, sizeof bd, v.bpDia);
  return snprintf(out, n,
    "{\"hr\":%s,\"spo2\":%s,\"temp\":%.1f,\"bp_sys\":%s,\"bp_dia\":%s,\"bp_src\":\"%s\","
    "\"finger\":%s,\"alert\":\"%s\",\"demo\":%s,\"ts\":%lu}",
    hr, sp, v.temp, bs, bd, v.bpSrc,
    v.finger ? "true" : "false", v.alert, demoMode ? "true" : "false",
    (unsigned long)(nowMs / 1000));
}

void publish(uint32_t now) {
  // 1) Mesures
  vitals.temp = readTemperatureC();
  if (demoMode) {
    demoStep(now);
  } else {
#if !SIM_WOKWI
    computeSensorVitals(now);
#endif
  }

  // 2) Tension : saisie manuelle prioritaire, sinon estimation (si on a une FC)
  if (manualSys > 0 && manualDia > 0) {
    vitals.bpSys = manualSys; vitals.bpDia = manualDia; vitals.bpSrc = "manual";
  } else if (vitals.finger && vitals.hr >= 0) {
    estimateBloodPressure(vitals.hr, vitals.bpSys, vitals.bpDia); vitals.bpSrc = "estimate";
  } else {
    vitals.bpSys = -1; vitals.bpDia = -1; vitals.bpSrc = "none";
  }

  // 3) Alerte
  vitals.alert = computeAlert(vitals);

  // 4) Envoi
  char buf[200];
  size_t len = buildJson(buf, sizeof buf, vitals, now);
  (void)len;
  Serial.println(buf);
#if !SIM_WOKWI
  if (bleConnected && dataChar) {
    dataChar->setValue((const uint8_t*)buf, len);
    dataChar->notify();
  }
#endif
}

// ============================================================================
//  SETUP / LOOP
// ============================================================================
void setup() {
  Serial.begin(115200);
  uint32_t t0 = millis();
  while (!Serial && millis() - t0 < 1500) { }   // attend le moniteur série (USB CDC)
  Serial.println(F("GreenGlass — démarrage"));

  pinMode(PIN_LED, OUTPUT);
  digitalWrite(PIN_LED, LOW);

#if SIM_WOKWI
  pinMode(PIN_LM35, INPUT);
  Serial.println(F("Mode simulation Wokwi : pas de BLE, données de démonstration"));
#else
  analogSetPinAttenuation(PIN_LM35, ADC_0db);   // plage ~0-0,9 V : plus précis pour un LM35
  Wire.begin(PIN_SDA, PIN_SCL);
  sensorOk = initSensor();
  Serial.println(sensorOk ? F("MAX30102 initialisé") : F("MAX30102 NON détecté (vérifier câblage)"));
  setupBle();
  Serial.println(F("BLE prêt : appareil « " BLE_DEVICE_NAME " »"));
#endif
  randomSeed(micros());
}

void loop() {
  uint32_t now = millis();

  if (demoMode) {
    // Impulsion LED au rythme du BPM simulé
    if ((int32_t)(now - nextDemoBeat) >= 0) {
      pulseLed(now);
      nextDemoBeat = now + 60000UL / (uint32_t)max(40, (int)demoHr);
    }
  } else {
#if !SIM_WOKWI
    pollSensor(now);
#endif
  }

  updateLed(now);

  if (now - lastPublish >= PUBLISH_MS) {
    lastPublish = now;
    publish(now);
  }
}
