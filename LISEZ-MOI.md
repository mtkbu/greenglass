# GreenGlass ♡ — Santé connectée (style Kawaii Glass) (Thème 4, BNRcompany)

Dispositif portable IoT (ESP32-C3 + MAX30102 + LM35) → Bluetooth → application Android (Flutter) avec
historique, alertes, saisie de tension et analyse IA des anomalies. **Tout est gratuit** (sauf le matériel).

```
LISEZ-MOI.md            ce fichier
.github/workflows/      compilation automatique de l'APK (GitHub Actions)
app/                    application Flutter (Android)
firmware/               code ESP32-C3, simulation Wokwi, contrat BLE, câblage
supabase/schema.sql     base de données cloud (facultative)
ia/                     entraînement du modèle (Colab) + résultats
docs/                   guide PDF du projet
```

> **Honnêteté** : ce code a été écrit et vérifié par lecture et par simulation sur PC (le firmware a été compilé et
> testé sur PC avec un signal simulé). L'APK et le firmware n'ont **pas** été essayés sur un vrai téléphone / une vraie
> carte. Attendez-vous à de petites corrections : envoyez le message d'erreur exact et il sera corrigé.
> Le modèle d'IA est entraîné sur des données **simulées** ; la SpO₂ n'est pas calibrée ; la tension n'est pas mesurée.
> Alertes : l'appli fait vibrer et émet un son à l'apparition d'une alerte **uniquement quand elle est ouverte au premier plan**.
> Pas de notification ni de surveillance en arrière-plan (limite assumée du prototype).
> Prototype pédagogique, **pas un dispositif médical**.

---

## 1. Obtenir l'APK (sans rien installer) — GitHub Actions

1. Créez un compte gratuit sur github.com, puis **New repository** (privé ou public), nom : `greenglass`.
2. Envoyez-y **tout le contenu de ce ZIP** : sur la page du dépôt, **Add file > Upload files**, glissez
   les dossiers décompressés (n'oubliez pas le dossier caché `.github` : s'il ne passe pas par glisser-déposer,
   créez le fichier à la main avec **Add file > Create new file**, nom `.github/workflows/build-apk.yml`, et collez le contenu).
3. Onglet **Actions** > « Construire l'APK GreenGlass » > **Run workflow**. Attendre 8 à 15 minutes.
4. Ouvrez l'exécution terminée > section **Artifacts** > téléchargez **GreenGlass-apk** (un ZIP contenant `app-release.apk`).
5. Envoyez l'APK sur le téléphone, ouvrez-le, autorisez « installer des applications inconnues », installez.
6. Au premier lancement, acceptez les autorisations Bluetooth.

Si l'étape de compilation échoue : ouvrez l'étape en rouge, copiez les ~20 dernières lignes d'erreur et envoyez-les.

### Alternative : compiler sur PC
Installez Flutter (docs.flutter.dev/get-started/install) puis, dans `app/` :
```
flutter create --platforms=android --project-name sante_connectee --org com.bnrcompany ../_tmp
cp -r ../_tmp/android ./android        (Windows : xcopy /E /I ..\_tmp\android android)
python tools/patch_android.py android/app/src/main/AndroidManifest.xml
flutter pub get
flutter build apk --release
```
L'APK est dans `build/app/outputs/flutter-apk/app-release.apk`.

### Avant la soutenance (important)
- **Compilez l'APK dès maintenant**, pas la veille : si la compilation échoue (versions de paquets), il faut le temps de corriger.
  Le workflow fixe Flutter 3.24.5 pour limiter ce risque.
- **Gardez le MÊME fichier APK pour la soutenance.** Chaque compilation GitHub est signée avec une clé de test différente :
  installer une nouvelle version par-dessus l'ancienne peut être refusé (il faut alors désinstaller, ce qui **efface l'historique local**).
- Testez sur le vrai montage : FC, SpO₂, température, reconnexion Bluetooth.

## 2. Tester l'appli sans bracelet
Onglet **Direct** > **Mode démo** : valeurs simulées. Boutons Tachycardie / Hypoxie / Fièvre : alertes et analyse IA.
Onglet **Santé** : profil, saisie de tension, seuils.

## 3. Firmware (ESP32-C3 SuperMini)
- Câblage : `firmware/CABLAGE.md`. Contrat Bluetooth : `firmware/CONTRAT_BLE.md`.
- **Sans carte** : simulation sur wokwi.com (gratuit) : nouveau projet ESP32-C3, copiez `firmware/wokwi/` (voir son LISEZ-MOI).
- **PlatformIO** (VS Code, gratuit) : ouvrir `firmware/`, environnement `esp32c3_ble`, Upload.
- **Arduino IDE** : réglages dans `CABLAGE.md`, ouvrir `firmware/GreenGlass/GreenGlass.ino`.
- Test du Bluetooth sans l'appli : application **nRF Connect** (voir `CONTRAT_BLE.md`).

## 4. Cloud Supabase (facultatif)
1. supabase.com > compte gratuit > New project.
2. SQL Editor > New query > collez `supabase/schema.sql` > Run.
3. Authentication > Providers > Email : **désactivez « Confirm email »** (sinon il faut valider chaque compte).
4. Project Settings > API : copiez **Project URL** et la clé **anon public**.
5. Dans l'appli : onglet **Santé > Compte cloud** : collez-les, « Activer le cloud », puis créez un compte.
   (Ou, à la compilation : secrets GitHub `SUPABASE_URL` et `SUPABASE_ANON_KEY`.)
Ne jamais utiliser la clé `service_role` dans l'appli.

## 5. Modèle d'IA
`ia/Entrainement_Anomalies_Colab.ipynb` : ouvrir dans colab.research.google.com (gratuit), tout exécuter.
Il produit `anomaly_model.json` ; remplacez `app/assets/models/anomaly_model.json` puis recompilez.
Résultats actuels : `ia/sortie/rapport_modele.md` et `evaluation.png`. Le modèle tourne en Dart pur (pas de TFLite).

## 6. Dépannage
| Problème | Piste |
|---|---|
| Aucun appareil trouvé | Bluetooth + autorisations activés ; carte alimentée ; moniteur série : « BLE prêt » ; rapprocher |
| FC « -- » | doigt non posé / trop serré / bouge |
| Échec `flutter pub get` | envoyer le message ; versions de paquets à ajuster dans `app/pubspec.yaml` |
| Téléversement ESP32 impossible | maintenir BOOT en branchant ; changer de câble USB |
