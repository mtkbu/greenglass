# Rapport du modèle d'anomalies

- Architecture : 24 -> 16 -> 6 -> 16 -> 24 (tanh)
- Fenêtre : 8 pas x 3 s = 24 s
- Données : simulées (78880 fenêtres d'entraînement, 19720 de validation)
- Seuil : 0.027453 (99,5e centile des erreurs normales)
- Fausses alertes (normal > seuil) : 0.50 %
- Détection « pic de FC » : 100.0 %
- Détection « bradycardie » : 96.6 %
- Détection « chute de SpO2 » : 100.0 %
- Détection « pic de température » : 100.0 %
- Détection « capteur bruité » : 100.0 %
- Détection « tachycardie soutenue » : 99.1 %
- Détection « hypoxie soutenue » : 100.0 %
- Détection moyenne : 99.4 %
