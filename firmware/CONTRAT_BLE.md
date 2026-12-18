# Contrat de données GreenGlass (firmware <-> appli Flutter)

> À garder IDENTIQUE des deux côtés. Côté firmware : constantes en tête de `GreenGlass.ino`.
> Côté appli : `app/lib/config.dart`.

## Appareil
- Nom BLE annoncé : **GreenGlass**
- Rôle : le bracelet/montage est le **serveur GATT** ; le téléphone est le **client**.

## UUID
| Élément | UUID | Propriétés |
|---|---|---|
| Service | `7a1c0001-6b5e-4b8e-9d3a-9c1f6a2b0001` | — |
| Données (mesures) | `7a1c0002-6b5e-4b8e-9d3a-9c1f6a2b0001` | NOTIFY + READ |
| Commandes | `7a1c0003-6b5e-4b8e-9d3a-9c1f6a2b0001` | WRITE |

## Mesures (caractéristique « Données ») — une notification JSON (texte UTF-8) par seconde
```json
{"hr":72,"spo2":98,"temp":33.5,"bp_sys":118,"bp_dia":76,"bp_src":"estimate","finger":true,"alert":"none","demo":false,"ts":12345}
```
| Clé | Type | Sens |
|---|---|---|
| `hr` | entier ou `null` | fréquence cardiaque (bpm) ; `null` sans doigt ou sans signal |
| `spo2` | entier ou `null` | saturation en oxygène (%), valeur **non calibrée** ; `null` pendant les ~4 premières secondes |
| `temp` | nombre (1 décimale) | température **cutanée** en °C (LM35). Ce n'est pas la température centrale du corps |
| `bp_sys`, `bp_dia` | entier ou `null` | tension (mmHg) |
| `bp_src` | texte | `"none"`, `"estimate"` (calcul grossier, NON médical) ou `"manual"` (saisie dans l'appli) |
| `finger` | booléen | doigt posé sur le MAX30102 |
| `alert` | texte | `"none"`, `"warning"` ou `"critical"` (seuils par défaut du firmware) |
| `demo` | booléen | `true` si le firmware envoie des données simulées |
| `ts` | entier | secondes écoulées depuis le démarrage de la carte |

Pas de champ « pas » (fonction retirée).

## Commandes (caractéristique « Commandes ») — JSON texte, une commande par écriture
| Commande | Effet |
|---|---|
| `{"demo":true}` / `{"demo":false}` | active / coupe le mode démo du firmware |
| `{"bp_sys":125,"bp_dia":82}` | impose une tension saisie à la main (`bp_src` devient `"manual"`) |
| `{"clear_bp":true}` | efface la saisie manuelle |

## Tester l'appli SANS le bracelet, avec un second téléphone (nRF Connect)
1. Installer **nRF Connect for Mobile** (Nordic, gratuit) sur un 2ᵉ téléphone Android.
2. Onglet **Advertiser** -> « + » : nom `GreenGlass`, ajouter un service avec l'UUID du service ci-dessus,
   puis une caractéristique **Données** (Read + Notify) avec l'UUID ci-dessus et une caractéristique **Commandes** (Write).
   (Fonction à vérifier dans la version installée.)
3. Démarrer l'annonce. Dans l'appli GreenGlass du 1ᵉʳ téléphone : « Se connecter » -> choisir `GreenGlass`.
4. Pour envoyer une mesure, modifier la valeur de la caractéristique Données (type **Text**) et coller l'exemple de JSON ci-dessus.
   Si cette méthode pose problème, utiliser simplement le **mode démo de l'appli** (aucun matériel requis).

## Limites connues
- MTU : le JSON fait ~140 octets ; le firmware demande un MTU de 247 et l'appli aussi. Si les mesures arrivent tronquées,
  vérifier que l'appli est bien en Android 8+ et reconnecter.
