import 'package:flutter/material.dart';
import '../main.dart' show app;
import '../models/models.dart';
import '../theme.dart';
import '../util.dart';
import '../widgets/glass.dart';

/// « Gestion de la santé » : profil, tension saisie, seuils d'alerte, affichage, compte cloud, données.
class HealthScreen extends StatefulWidget {
  const HealthScreen({super.key});

  @override
  State<HealthScreen> createState() => _HealthScreenState();
}

class _HealthScreenState extends State<HealthScreen> {
  final _name = TextEditingController(text: app.settings.profileName);
  final _year = TextEditingController(text: app.settings.birthYear?.toString() ?? '');
  final _notes = TextEditingController(text: app.settings.profileNotes);
  final _sys = TextEditingController();
  final _dia = TextEditingController();
  final _url = TextEditingController(text: app.settings.cloudUrl);
  final _key = TextEditingController(text: app.settings.cloudKey);
  final _mail = TextEditingController();
  final _pass = TextEditingController();
  String? _cloudMsg;

  @override
  void dispose() {
    for (final c in [_name, _year, _notes, _sys, _dia, _url, _key, _mail, _pass]) {
      c.dispose();
    }
    super.dispose();
  }

  void _toast(String m) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([app, app.settings, app.cloud]),
      builder: (context, _) {
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
          children: [
            Text('SANTÉ', style: GG.title(22, color: GG.neon)),
            Text('Profil, tension, seuils et compte', style: GG.body(12.5, color: GG.muted)),
            const SizedBox(height: 14),
            _profile(),
            const SizedBox(height: 14),
            _bloodPressure(),
            const SizedBox(height: 14),
            _thresholds(),
            const SizedBox(height: 14),
            _display(),
            const SizedBox(height: 14),
            _cloud(),
            const SizedBox(height: 14),
            _data(),
          ],
        );
      },
    );
  }

  // ------------------------------------------------------------------ profil

  Widget _profile() {
    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionTitle('Profil patient', icon: Icons.person_outline),
          TextField(controller: _name, style: GG.body(15), decoration: ggInput('Nom')),
          const SizedBox(height: 6),
          TextField(
            controller: _year,
            keyboardType: TextInputType.number,
            style: GG.body(15),
            decoration: ggInput('Année de naissance', hint: 'ex. 2001'),
          ),
          const SizedBox(height: 6),
          TextField(
            controller: _notes,
            maxLines: 3,
            style: GG.body(15),
            decoration: ggInput('Antécédents / remarques', hint: 'ex. hypertension, allergies…'),
          ),
          const SizedBox(height: 14),
          GlassButton(
            label: 'Enregistrer le profil',
            icon: Icons.save_outlined,
            onPressed: () async {
              final y = int.tryParse(_year.text.trim());
              await app.settings.saveProfile(_name.text.trim(), y, _notes.text.trim());
              String? err;
              if (app.cloud.loggedIn) {
                err = await app.cloud.saveProfile(name: _name.text.trim(), birthYear: y, notes: _notes.text.trim());
              }
              _toast(err ?? 'Profil enregistré.');
            },
          ),
        ],
      ),
    );
  }

  // ------------------------------------------------------------------ tension

  Widget _bloodPressure() {
    final m = app.manualBp;
    return GlassCard(
      accent: GG.mint,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionTitle('Tension artérielle', icon: Icons.speed),
          Text(
            'Le bracelet ne mesure pas la tension. Saisissez ici une mesure faite avec un tensiomètre du commerce : '
            'elle remplace l’estimation indicative pendant 6 h et déclenche des alertes si elle est anormale.',
            style: GG.body(12.5, color: GG.muted),
          ),
          if (m != null) ...[
            const SizedBox(height: 10),
            Text('Dernière saisie : ${m.sys}/${m.dia} mmHg à ${fmtTime(m.at)}${app.manualBpActive ? '' : ' (expirée, plus appliquée)'}',
                style: GG.body(14, color: GG.mint, weight: FontWeight.w600)),
          ],
          const SizedBox(height: 8),
          Row(children: [
            Expanded(
              child: TextField(
                controller: _sys,
                keyboardType: TextInputType.number,
                style: GG.body(15),
                decoration: ggInput('Systolique', suffix: 'mmHg'),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: TextField(
                controller: _dia,
                keyboardType: TextInputType.number,
                style: GG.body(15),
                decoration: ggInput('Diastolique', suffix: 'mmHg'),
              ),
            ),
          ]),
          const SizedBox(height: 14),
          Row(children: [
            Expanded(
              child: GlassButton(
                label: 'Enregistrer',
                icon: Icons.check,
                accent: GG.mint,
                onPressed: () async {
                  final s = int.tryParse(_sys.text.trim());
                  final d = int.tryParse(_dia.text.trim());
                  if (s == null || d == null || s < 60 || s > 260 || d < 30 || d > 160 || d >= s) {
                    _toast('Valeurs invalides (ex. 120 et 80, la systolique doit dépasser la diastolique).');
                    return;
                  }
                  await app.saveManualBp(s, d);
                  _sys.clear();
                  _dia.clear();
                  _toast('Tension enregistrée.');
                },
              ),
            ),
            if (m != null) ...[
              const SizedBox(width: 10),
              Expanded(
                child: GlassButton(
                  label: 'Effacer',
                  icon: Icons.delete_outline,
                  accent: GG.warning,
                  onPressed: () async {
                    await app.clearManualBp();
                    _toast('Saisie effacée.');
                  },
                ),
              ),
            ],
          ]),
        ],
      ),
    );
  }

  // ------------------------------------------------------------------ seuils

  Widget _stepper(String label, String value, VoidCallback minus, VoidCallback plus) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(children: [
        Expanded(child: Text(label, style: GG.body(13.5))),
        IconButton(
          visualDensity: VisualDensity.compact,
          onPressed: minus,
          icon: const Icon(Icons.remove_circle_outline, color: GG.neon),
        ),
        SizedBox(width: 62, child: Text(value, textAlign: TextAlign.center, style: GG.title(14, weight: 600))),
        IconButton(
          visualDensity: VisualDensity.compact,
          onPressed: plus,
          icon: const Icon(Icons.add_circle_outline, color: GG.neon),
        ),
      ]),
    );
  }

  Widget _thresholds() {
    final t = app.settings.thresholds;
    void change(VoidCallback f) {
      setState(f);
      app.settings.saveThresholds();
    }

    return GlassCard(
      accent: GG.warning,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionTitle('Seuils d’alerte', icon: Icons.tune),
          Text('Ambre = avertissement, rouge = critique. Valeurs par défaut à faire valider par un professionnel de santé.',
              style: GG.body(12.5, color: GG.muted)),
          const SizedBox(height: 8),
          _stepper('FC élevée (ambre) >', '${t.hrWarnHigh}', () => change(() => t.hrWarnHigh = (t.hrWarnHigh - 5).clamp(80, 200).toInt()),
              () => change(() => t.hrWarnHigh = (t.hrWarnHigh + 5).clamp(80, 200).toInt())),
          _stepper('FC très élevée (rouge) ≥', '${t.hrCritHigh}', () => change(() => t.hrCritHigh = (t.hrCritHigh - 5).clamp(100, 230).toInt()),
              () => change(() => t.hrCritHigh = (t.hrCritHigh + 5).clamp(100, 230).toInt())),
          _stepper('FC basse (ambre) <', '${t.hrWarnLow}', () => change(() => t.hrWarnLow = (t.hrWarnLow - 5).clamp(30, 80).toInt()),
              () => change(() => t.hrWarnLow = (t.hrWarnLow + 5).clamp(30, 80).toInt())),
          _stepper('FC très basse (rouge) ≤', '${t.hrCritLow}', () => change(() => t.hrCritLow = (t.hrCritLow - 5).clamp(20, 60).toInt()),
              () => change(() => t.hrCritLow = (t.hrCritLow + 5).clamp(20, 60).toInt())),
          _stepper('SpO₂ basse (ambre) <', '${t.spo2Warn} %', () => change(() => t.spo2Warn = (t.spo2Warn - 1).clamp(85, 99).toInt()),
              () => change(() => t.spo2Warn = (t.spo2Warn + 1).clamp(85, 99).toInt())),
          _stepper('SpO₂ très basse (rouge) <', '${t.spo2Crit} %', () => change(() => t.spo2Crit = (t.spo2Crit - 1).clamp(80, 97).toInt()),
              () => change(() => t.spo2Crit = (t.spo2Crit + 1).clamp(80, 97).toInt())),
          _stepper('Température (ambre) ≥', '${t.tempWarn.toStringAsFixed(1)} °C',
              () => change(() => t.tempWarn = double.parse((t.tempWarn - 0.1).clamp(34.0, 40.0).toStringAsFixed(1))),
              () => change(() => t.tempWarn = double.parse((t.tempWarn + 0.1).clamp(34.0, 40.0).toStringAsFixed(1)))),
          _stepper('Température (rouge) ≥', '${t.tempCrit.toStringAsFixed(1)} °C',
              () => change(() => t.tempCrit = double.parse((t.tempCrit - 0.1).clamp(35.0, 42.0).toStringAsFixed(1))),
              () => change(() => t.tempCrit = double.parse((t.tempCrit + 0.1).clamp(35.0, 42.0).toStringAsFixed(1)))),
          const SizedBox(height: 10),
          GlassButton(
            label: 'Rétablir les valeurs par défaut',
            icon: Icons.restore,
            accent: GG.warning,
            compact: true,
            onPressed: () {
              app.settings.thresholds = Thresholds();
              app.settings.saveThresholds();
              setState(() {});
            },
          ),
        ],
      ),
    );
  }

  // ------------------------------------------------------------------ affichage

  Widget _display() {
    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionTitle('Affichage', icon: Icons.auto_awesome),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            activeColor: GG.neon,
            title: Text('Réduire les effets lumineux', style: GG.body(14.5)),
            subtitle: Text('Désactive le flou et les lueurs (téléphones modestes, meilleure lisibilité).',
                style: GG.body(12, color: GG.muted)),
            value: app.settings.reduceEffects,
            onChanged: (v) => app.settings.setReduceEffects(v),
          ),
        ],
      ),
    );
  }

  // ------------------------------------------------------------------ cloud

  Widget _cloud() {
    final c = app.cloud;
    Widget body;
    if (!c.ready) {
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Facultatif. Sauvegardez vos mesures dans votre projet Supabase gratuit (voir LISEZ-MOI). '
            'Collez l’URL du projet et la clé « anon » (clé publique).',
            style: GG.body(12.5, color: GG.muted),
          ),
          const SizedBox(height: 6),
          TextField(controller: _url, style: GG.body(14), decoration: ggInput('URL du projet', hint: 'https://xxxx.supabase.co')),
          const SizedBox(height: 6),
          TextField(controller: _key, style: GG.body(14), decoration: ggInput('Clé anon (publique)')),
          if (c.error != null) ...[
            const SizedBox(height: 8),
            Text(c.error!, style: GG.body(12.5, color: GG.critical)),
          ],
          const SizedBox(height: 12),
          GlassButton(
            label: 'Activer le cloud',
            icon: Icons.cloud_outlined,
            onPressed: () async {
              if (_url.text.trim().isEmpty || _key.text.trim().isEmpty) {
                _toast('Renseignez l’URL et la clé.');
                return;
              }
              await app.settings.saveCloud(_url.text, _key.text);
              await c.init(_url.text, _key.text);
              _toast(c.ready ? 'Cloud activé.' : (c.error ?? 'Échec.'));
            },
          ),
        ],
      );
    } else if (!c.loggedIn) {
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(controller: _mail, keyboardType: TextInputType.emailAddress, style: GG.body(14), decoration: ggInput('E-mail')),
          const SizedBox(height: 6),
          TextField(controller: _pass, obscureText: true, style: GG.body(14), decoration: ggInput('Mot de passe (6 caractères min.)')),
          if (_cloudMsg != null) ...[
            const SizedBox(height: 8),
            Text(_cloudMsg!, style: GG.body(12.5, color: GG.warning)),
          ],
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
              child: GlassButton(
                label: 'Connexion',
                icon: Icons.login,
                compact: true,
                onPressed: () async {
                  final e = await c.signIn(_mail.text, _pass.text);
                  if (!mounted) return;
                  setState(() => _cloudMsg = e);
                  if (e == null) app.syncCloud();
                },
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: GlassButton(
                label: 'Créer un compte',
                icon: Icons.person_add_alt,
                compact: true,
                accent: GG.lime,
                onPressed: () async {
                  final e = await c.signUp(_mail.text, _pass.text);
                  if (!mounted) return;
                  setState(() => _cloudMsg = e ?? 'Compte créé et connecté.');
                },
              ),
            ),
          ]),
        ],
      );
    } else {
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Connecté : ${c.email ?? ''}', style: GG.body(14, weight: FontWeight.w600)),
          Text(
            c.lastSync == null ? 'Aucune synchronisation pour l’instant.' : 'Dernière synchronisation : ${fmtTimeSec(c.lastSync!)}',
            style: GG.body(12.5, color: GG.muted),
          ),
          if (c.error != null) Text(c.error!, style: GG.body(12, color: GG.warning)),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            activeColor: GG.neon,
            title: Text('Synchronisation automatique', style: GG.body(14)),
            value: app.settings.cloudSync,
            onChanged: (v) => app.settings.setCloudSync(v),
          ),
          Row(children: [
            Expanded(
              child: GlassButton(
                label: 'Synchroniser',
                icon: Icons.cloud_sync,
                compact: true,
                onPressed: () async {
                  await app.syncCloud();
                  _toast(c.error == null ? 'Synchronisation terminée.' : 'Échec, réessai automatique plus tard.');
                },
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: GlassButton(
                label: 'Déconnexion',
                icon: Icons.logout,
                compact: true,
                accent: GG.warning,
                onPressed: () => c.signOut(),
              ),
            ),
          ]),
        ],
      );
    }
    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [const SectionTitle('Compte cloud (Supabase)', icon: Icons.cloud_queue), body],
      ),
    );
  }

  // ------------------------------------------------------------------ données

  Widget _data() {
    return GlassCard(
      accent: GG.critical,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionTitle('Données locales', icon: Icons.storage),
          Text('L’historique est stocké sur ce téléphone. Les données du cloud ne sont pas supprimées.',
              style: GG.body(12.5, color: GG.muted)),
          const SizedBox(height: 10),
          GlassButton(
            label: 'Effacer l’historique local',
            icon: Icons.delete_forever,
            accent: GG.critical,
            compact: true,
            onPressed: () async {
              final ok = await showDialog<bool>(
                context: context,
                builder: (ctx) => AlertDialog(
                  backgroundColor: GG.bg2,
                  title: Text('Effacer l’historique ?', style: GG.title(16)),
                  content: Text('Cette action est définitive.', style: GG.body(14)),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annuler')),
                    TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Effacer')),
                  ],
                ),
              );
              if (ok == true) {
                await app.store.clear();
                await app.settings.setUploadedUntil(0);
                _toast('Historique effacé.');
              }
            },
          ),
        ],
      ),
    );
  }
}
