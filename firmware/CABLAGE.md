# Câblage GreenGlass (plaque d'essai) — ESP32-C3 SuperMini

Alimentation : câble USB-C vers un powerbank ou le PC. Pas de batterie.

| Composant | Broche du composant | Broche ESP32-C3 SuperMini | Remarque |
|---|---|---|---|
| MAX30102 | VIN | **3V3** | 3,3 V (pas 5 V) |
| MAX30102 | GND | **GND** | |
| MAX30102 | SDA | **GPIO8** | bus I2C, adresse 0x57 |
| MAX30102 | SCL | **GPIO9** | bus I2C |
| LM35 | broche 1 (+Vs) | **5V** | le LM35 demande au moins 4 V |
| LM35 | broche 2 (sortie) | **GPIO4** | entrée ADC ; sortie ≈ 0,33 V à 33 °C |
| LM35 | broche 3 | **GND** | |
| LED verte | anode (+, patte longue) | **GPIO5** via résistance **220 Ω** | |
| LED verte | cathode (−) | **GND** | |

Optionnel : condensateur 100 nF entre la sortie du LM35 et GND (mesure plus stable).

LM35, face plate vers vous, pattes vers le bas : de gauche à droite **+Vs, Sortie, GND**.

## Conseils
- Fils souples et longs (20-30 cm) entre la plaque et le MAX30102 pour le poser au bout du doigt ou au poignet ;
  fixer le capteur avec un morceau de ruban adhésif, **sans serrer**, et **ne pas bouger** pendant la mesure.
- LM35 : le coller contre la peau (ruban adhésif). Il mesure la température cutanée (≈ 32-35 °C), pas la température centrale.
- Si le MAX30102 n'est pas détecté : vérifier 3V3/GND/SDA/SCL, essayer d'autres broches I2C (modifier `PIN_SDA`/`PIN_SCL`).
- Calibration température : comparer avec un thermomètre et régler `TEMP_OFFSET` dans le code.

## Réglages Arduino IDE (si vous n'utilisez pas PlatformIO)
- Gestionnaire de cartes : « esp32 by Espressif Systems » **version 2.0.17**.
- Carte : **ESP32C3 Dev Module**. Option **USB CDC On Boot : Enabled** (sinon le moniteur série reste vide).
- Bibliothèques (Croquis > Inclure une bibliothèque > Gérer) : **NimBLE-Arduino 1.4.3**, **SparkFun MAX3010x Pulse and Proximity Sensor Library**, **ArduinoJson 7.x**.
- Téléversement impossible ? Maintenir le bouton BOOT en branchant la carte.

## Erreurs fréquentes
| Symptôme | Cause probable / remède |
|---|---|
| « MAX30102 NON détecté » | câblage SDA/SCL inversé, 3V3 non relié, clone défectueux (garder le MAX30102 de rechange) |
| Moniteur série vide | activer **USB CDC On Boot** |
| Carte non détectée au téléversement | maintenir BOOT en branchant ; essayer un autre câble USB (certains ne font que charger) |
| Température instable ou aberrante | LM35 alimenté en 3,3 V au lieu de 5 V ; ajouter le condensateur 100 nF ; régler `TEMP_OFFSET` |
| FC `null` alors que le doigt est posé | pression trop forte/faible, doigt qui bouge ; ajuster `LED_BRIGHTNESS` (30-120) |
| SpO2 aberrante | valeur NON calibrée : ne l'interpréter que comme « indicative » |
| Le powerbank se coupe seul | choisir un powerbank avec mode « faible courant », ou tester avant la soutenance |
| Signal Bluetooth faible | rester à moins de 2-3 m du téléphone (antenne du SuperMini) |
