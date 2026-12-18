# %% [markdown]
# # GreenGlass — Détection d'anomalies par Deep Learning (autoencodeur)
#
# **Idée.** Un petit réseau de neurones *autoencodeur* apprend à reconstruire des fenêtres de mesures
# **normales** (fréquence cardiaque, SpO2, température). Quand une fenêtre est anormale (pic de fréquence cardiaque,
# chute de SpO2, capteur défaillant...), le réseau la reconstruit mal : l'**erreur de reconstruction** devient grande.
# Cette erreur, divisée par un seuil, donne le **score d'anomalie** affiché dans l'appli (1,0 = seuil).
#
# **Données.** Aucune base de mesures réelles n'est disponible : le modèle est entraîné sur des **données SIMULÉES**
# (physiologie normale plausible). Cette limite doit être annoncée au jury. Pour améliorer le modèle, on peut
# ajouter ses propres enregistrements (voir la section « Aller plus loin »).
#
# **Sortie.** Un fichier `anomaly_model.json` (poids du réseau) à copier dans `app/assets/models/` de l'appli Flutter.
# L'appli exécute le réseau directement (aucune bibliothèque native, fonctionne hors ligne).
#
# Utilisation : sur **Google Colab** (gratuit) ou sur PC (`python train_anomaly.py`, nécessite numpy, scikit-learn, matplotlib).

# %%
import json, os, math
import numpy as np
from numpy.lib.stride_tricks import sliding_window_view
from sklearn.neural_network import MLPRegressor

SEED = 42
rng = np.random.default_rng(SEED)

# --- Paramètres COMMUNS avec l'appli (lib/services/anomaly_model.dart) : ne pas modifier sans mettre à jour l'appli
WINDOW_STEPS = 8          # nombre de pas dans une fenêtre
STEP_SECONDS = 3          # un pas = moyenne de 3 secondes de mesures (soit 24 s par fenêtre)
CHANNELS = ["hr", "spo2", "temp"]
NORM_MEAN = np.array([75.0, 97.5, 33.8])   # normalisation fixe (valeurs typiques)
NORM_STD  = np.array([15.0, 2.0, 1.0])
HIDDEN = (16, 6, 16)      # architecture : 24 -> 16 -> 6 -> 16 -> 24 (goulot de 6 neurones)

OUT_DIR = "sortie"
os.makedirs(OUT_DIR, exist_ok=True)

# %% [markdown]
# ## 1. Simulation de données normales
# Chaque « sujet » a ses valeurs de base, des variations lentes, des épisodes d'effort (montée puis retour de la
# fréquence cardiaque) et du bruit de mesure.

# %%
def sim_normal_subject(rng, n):
    hr0 = np.clip(rng.normal(74, 9), 55, 95)
    sp0 = np.clip(rng.normal(97.5, 0.8), 95.5, 99)
    t0  = np.clip(rng.normal(33.8, 0.7), 32.2, 35.2)

    dev = np.zeros(n)
    for i in range(1, n):
        dev[i] = 0.97 * dev[i - 1] + rng.normal(0, 0.9)

    effort = np.zeros(n)
    k = 0
    while True:
        k += int(rng.exponential(250))
        if k >= n:
            break
        dur = int(rng.integers(20, 60))
        amp = rng.uniform(8, 28)
        shape = np.sin(np.linspace(0, np.pi, dur))
        end = min(n, k + dur)
        effort[k:end] += amp * shape[: end - k]
        k += dur

    hr = np.clip(hr0 + 2.0 * dev + effort + rng.normal(0, 1.0, n), 48, 115)

    sp_dev = np.zeros(n)
    for i in range(1, n):
        sp_dev[i] = 0.98 * sp_dev[i - 1] + rng.normal(0, 0.06)
    sp = np.clip(sp0 + sp_dev + rng.normal(0, 0.35, n), 94, 100)

    period = rng.uniform(200, 500)
    t_dev = np.zeros(n)
    for i in range(1, n):
        t_dev[i] = 0.99 * t_dev[i - 1] + rng.normal(0, 0.02)
    temp = t0 + 0.25 * np.sin(2 * np.pi * np.arange(n) / period + rng.uniform(0, 6.28)) + t_dev + rng.normal(0, 0.05, n)

    return np.stack([hr, sp, temp], axis=1)          # (n, 3)


def make_windows(series):
    """series (n,3) -> fenêtres (n-W+1, W*3), ordre « par pas » : [hr,spo2,temp, hr,spo2,temp, ...]"""
    w = sliding_window_view(series, (WINDOW_STEPS, 3))[:, 0]      # (m, W, 3)
    return w.reshape(w.shape[0], -1)


def normalize(x):
    return (x.reshape(x.shape[0], WINDOW_STEPS, 3) - NORM_MEAN) / NORM_STD


def n_subjects_windows(rng, n_subjects, n_steps):
    return np.concatenate([make_windows(sim_normal_subject(rng, n_steps)) for _ in range(n_subjects)])


X_train_raw = n_subjects_windows(rng, 160, 500)
X_val_raw   = n_subjects_windows(rng, 40, 500)       # sujets différents de l'entraînement
print("fenêtres d'entraînement :", X_train_raw.shape, "| validation :", X_val_raw.shape)

# %% [markdown]
# ## 2. Entraînement de l'autoencodeur
# Le réseau apprend à restituer son entrée (24 valeurs normalisées) en passant par un goulot de 6 neurones.

# %%
def flat_norm(x):
    return normalize(x).reshape(x.shape[0], -1)

Xtr, Xva = flat_norm(X_train_raw), flat_norm(X_val_raw)
model = MLPRegressor(hidden_layer_sizes=HIDDEN, activation="tanh", solver="adam",
                     learning_rate_init=0.003, alpha=1e-5, batch_size=256,
                     max_iter=60, tol=1e-6, n_iter_no_change=8, random_state=SEED, verbose=False)
model.fit(Xtr, Xtr)
print("itérations :", model.n_iter_, "| perte finale :", round(model.loss_, 5))

def recon_mse(x_raw):
    xn = flat_norm(x_raw)
    return np.mean((model.predict(xn) - xn) ** 2, axis=1)

err_val = recon_mse(X_val_raw)
THRESHOLD = float(np.percentile(err_val, 99.5))      # 0,5 % de fausses alertes sur données normales
print("seuil d'erreur (99,5e centile) :", round(THRESHOLD, 5))

# %% [markdown]
# ## 3. Évaluation sur des anomalies simulées
# On part de fenêtres normales et on injecte un événement au milieu : pic de fréquence cardiaque, bradycardie,
# chute de SpO2, pic de température, capteur bruité, tachycardie soutenue, hypoxie soutenue.

# %%
def inject(x_raw, kind, rng):
    x = x_raw.reshape(-1, WINDOW_STEPS, 3).copy()
    for w in x:
        s = int(rng.integers(2, 6))
        if kind == "pic de FC":
            w[s:, 0] += rng.uniform(35, 60)
        elif kind == "bradycardie":
            w[s:, 0] = rng.uniform(36, 46)
        elif kind == "chute de SpO2":
            w[s:, 1] = rng.uniform(85, 91)
        elif kind == "pic de température":
            w[s:, 2] += rng.uniform(2.5, 4.0)
        elif kind == "capteur bruité":
            w[s:, 0] += rng.choice([-1, 1], WINDOW_STEPS - s) * rng.uniform(20, 40, WINDOW_STEPS - s)
            w[s:, 1] += rng.choice([-1, 1], WINDOW_STEPS - s) * rng.uniform(3, 6, WINDOW_STEPS - s)
        elif kind == "tachycardie soutenue":
            w[:, 0] = rng.uniform(135, 160) + rng.normal(0, 1, WINDOW_STEPS)
        elif kind == "hypoxie soutenue":
            w[:, 1] = rng.uniform(86, 91) + rng.normal(0, 0.3, WINDOW_STEPS)
    return x.reshape(x.shape[0], -1)

KINDS = ["pic de FC", "bradycardie", "chute de SpO2", "pic de température",
         "capteur bruité", "tachycardie soutenue", "hypoxie soutenue"]
base = X_val_raw[rng.choice(len(X_val_raw), 1500, replace=False)]
results = {}
anom_err = {}
for k in KINDS:
    e = recon_mse(inject(base, k, rng))
    anom_err[k] = e
    results[k] = float(np.mean(e > THRESHOLD))
fp_rate = float(np.mean(err_val > THRESHOLD))
print(f"Fausses alertes (fenêtres normales au-dessus du seuil) : {fp_rate*100:.2f} %")
for k, v in results.items():
    print(f"  détection « {k} » : {v*100:5.1f} %")
mean_detect = float(np.mean(list(results.values())))
print(f"Détection moyenne : {mean_detect*100:.1f} %")

# %% [markdown]
# ## 4. Graphiques pour le rapport

# %%
try:
    import matplotlib
    matplotlib.use("Agg")
    import matplotlib.pyplot as plt

    plt.rcParams.update({"figure.facecolor": "#04110A", "axes.facecolor": "#0B2E18", "axes.edgecolor": "#22FF88",
                         "text.color": "#E8FFF1", "axes.labelcolor": "#E8FFF1", "xtick.color": "#E8FFF1",
                         "ytick.color": "#E8FFF1", "axes.grid": True, "grid.color": (0.13, 1, 0.53, 0.15)})
    fig, ax = plt.subplots(1, 2, figsize=(11, 3.8))
    bins = np.logspace(-3.5, 1.2, 70)
    ax[0].hist(np.clip(err_val, bins[0], bins[-1]), bins=bins, color="#22FF88", alpha=.85, label="normal", density=False)
    ax[0].hist(np.clip(np.concatenate(list(anom_err.values())), bins[0], bins[-1]), bins=bins, color="#FF4D6D",
               alpha=.65, label="anomalies simulées", weights=np.full(sum(len(v) for v in anom_err.values()),
               len(err_val) / sum(len(v) for v in anom_err.values())))
    ax[0].set_xscale("log")
    ax[0].axvline(THRESHOLD, color="#FFB020", ls="--", label="seuil")
    ax[0].set_xlabel("erreur de reconstruction (MSE, échelle log)"); ax[0].set_ylabel("nombre de fenêtres")
    ax[0].set_title("Séparation normal / anomalie"); ax[0].legend()

    sample = inject(base[:1], "pic de FC", np.random.default_rng(3))
    rec = model.predict(flat_norm(sample)).reshape(WINDOW_STEPS, 3) * NORM_STD + NORM_MEAN
    orig = sample.reshape(WINDOW_STEPS, 3)
    t = np.arange(WINDOW_STEPS) * STEP_SECONDS
    ax[1].plot(t, orig[:, 0], "o-", color="#A3FF12", label="FC mesurée")
    ax[1].plot(t, rec[:, 0], "s--", color="#2DE2C4", label="FC reconstruite par le réseau")
    ax[1].set_xlabel("temps (s)"); ax[1].set_ylabel("bpm"); ax[1].set_title("Exemple : pic de FC mal reconstruit"); ax[1].legend()
    plt.tight_layout(); plt.savefig(os.path.join(OUT_DIR, "evaluation.png"), dpi=140, facecolor=fig.get_facecolor())
    print("figure enregistrée : sortie/evaluation.png")
except Exception as e:                                # pas de matplotlib : on continue
    print("graphique ignoré :", e)

# %% [markdown]
# ## 5. Export vers l'appli (JSON)
# Le fichier contient les poids, la normalisation, le seuil, les métriques et trois exemples de vérification
# (utilisés par le test de l'appli pour s'assurer que le calcul en Dart donne le même résultat qu'ici).

# %%
def forward(x_raw_row):
    """Calcul explicite du réseau (identique à ce que fait l'appli)."""
    a = ((x_raw_row.reshape(WINDOW_STEPS, 3) - NORM_MEAN) / NORM_STD).reshape(-1)
    inp = a.copy()
    for i, (W, b) in enumerate(zip(model.coefs_, model.intercepts_)):
        a = a @ W + b
        if i < len(model.coefs_) - 1:
            a = np.tanh(a)
    return float(np.mean((a - inp) ** 2))

layers = []
for i, (W, b) in enumerate(zip(model.coefs_, model.intercepts_)):
    layers.append({"w": np.round(W, 6).tolist(), "b": np.round(b, 6).tolist(),
                   "act": "tanh" if i < len(model.coefs_) - 1 else "linear"})

tests = []
for name, x in [("normal", base[0:1]), ("pic de FC", inject(base[1:2], "pic de FC", np.random.default_rng(5))),
                ("chute de SpO2", inject(base[2:3], "chute de SpO2", np.random.default_rng(6)))]:
    row = np.round(x[0], 3)
    tests.append({"name": name, "input": row.tolist(), "mse": round(forward(row), 8)})

assert abs(tests[0]["mse"] - recon_mse(np.array([tests[0]["input"]]))[0]) < 1e-5, "écart entre calcul explicite et scikit-learn"

export = {
    "version": 1,
    "description": "Autoencodeur dense pour la détection d'anomalies (FC, SpO2, température). Entraîné sur données simulées.",
    "window_steps": WINDOW_STEPS, "step_seconds": STEP_SECONDS, "channels": CHANNELS,
    "norm": {"mean": NORM_MEAN.tolist(), "std": NORM_STD.tolist()},
    "threshold": round(THRESHOLD, 8),
    "layers": layers,
    "metrics": {"false_alarm_rate": round(fp_rate, 4), "mean_detection": round(mean_detect, 4),
                "detection": {k: round(v, 4) for k, v in results.items()}, "training": "données simulées"},
    "selftest": tests,
}
with open(os.path.join(OUT_DIR, "anomaly_model.json"), "w", encoding="utf-8") as f:
    json.dump(export, f, ensure_ascii=False, separators=(",", ":"))
print("modèle exporté : sortie/anomaly_model.json  (", os.path.getsize(os.path.join(OUT_DIR, "anomaly_model.json")), "octets )")

with open(os.path.join(OUT_DIR, "rapport_modele.md"), "w", encoding="utf-8") as f:
    f.write("# Rapport du modèle d'anomalies\n\n")
    f.write(f"- Architecture : {WINDOW_STEPS*3} -> {' -> '.join(map(str, HIDDEN))} -> {WINDOW_STEPS*3} (tanh)\n")
    f.write(f"- Fenêtre : {WINDOW_STEPS} pas x {STEP_SECONDS} s = {WINDOW_STEPS*STEP_SECONDS} s\n")
    f.write(f"- Données : simulées ({len(X_train_raw)} fenêtres d'entraînement, {len(X_val_raw)} de validation)\n")
    f.write(f"- Seuil : {THRESHOLD:.6f} (99,5e centile des erreurs normales)\n")
    f.write(f"- Fausses alertes (normal > seuil) : {fp_rate*100:.2f} %\n")
    for k, v in results.items():
        f.write(f"- Détection « {k} » : {v*100:.1f} %\n")
    f.write(f"- Détection moyenne : {mean_detect*100:.1f} %\n")

# %% [markdown]
# ## 6. (Colab) Télécharger les fichiers
# Sur Colab, la cellule ci-dessous propose le téléchargement de `anomaly_model.json`. Copiez-le ensuite dans
# `app/assets/models/anomaly_model.json` (remplace le modèle fourni) puis recompilez l'appli.
#
# **Aller plus loin :** remplacez la simulation par vos propres enregistrements (fenêtres de 24 valeurs, même ordre
# `[hr, spo2, temp]` par pas) ou par un jeu public (ex. PhysioNet) rééchantillonné toutes les 3 s.

# %%
try:
    from google.colab import files        # n'existe que sur Colab
    files.download(os.path.join(OUT_DIR, "anomaly_model.json"))
except Exception:
    print("Hors Colab : récupérez le fichier dans le dossier", OUT_DIR)
