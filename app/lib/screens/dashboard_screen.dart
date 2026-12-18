import 'package:flutter/material.dart';
import '../main.dart' show app;
import '../models/models.dart';
import '../services/anomaly.dart';
import '../state/app_controller.dart';
import '../theme.dart';
import '../util.dart';
import '../widgets/glass.dart';
import '../widgets/neon_chart.dart';
import 'connect_sheet.dart';

enum _Metric { hr, spo2, temp }

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  _Metric _metric = _Metric.hr;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) {
        final live = app.isLive;
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
          children: [
            _header(),
            const SizedBox(height: 12),
            if (app.linkMessage != null) ...[
              GlassCard(
                accent: GG.warning,
                padding: const EdgeInsets.all(12),
                child: Row(children: [
                  const Icon(Icons.info_outline, color: GG.warning, size: 20),
                  const SizedBox(width: 10),
                  Expanded(child: Text(app.linkMessage!, style: GG.body(13))),
                ]),
              ),
              const SizedBox(height: 12),
            ],
            if (!live && app.link != LinkState.connecting) _connectCard(),
            if (app.link == LinkState.connecting)
              GlassCard(
                child: Row(children: [
                  const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: GG.neon)),
                  const SizedBox(width: 14),
                  Expanded(child: Text('Connexion à ${app.deviceLabel ?? 'GreenGlass'}…', style: GG.body(14))),
                ]),
              ),
            if (live) ...[
              _statusRow(),
              const SizedBox(height: 12),
              if (app.alert.level != AlertLevel.none) ...[_alertBanner(), const SizedBox(height: 12)],
              _hero(),
              const SizedBox(height: 12),
              _tiles(),
              const SizedBox(height: 12),
              _aiCard(),
              const SizedBox(height: 12),
              _chartCard(),
              if (app.link == LinkState.demo) ...[const SizedBox(height: 12), _demoControls()],
            ],
            const SizedBox(height: 16),
            Text(
              'Prototype pédagogique — ne remplace pas un dispositif médical ni un avis médical.',
              textAlign: TextAlign.center,
              style: GG.body(11, color: GG.muted),
            ),
          ],
        );
      },
    );
  }

  // ------------------------------------------------------------------ en-tête

  Widget _header() {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('GreenGlass', style: GG.title(24, color: GG.neon)),
              Text('Suivi des signes vitaux', style: GG.body(12.5, color: GG.muted)),
            ],
          ),
        ),
        if (app.isLive)
          IconButton(
            tooltip: 'Déconnecter',
            onPressed: () => app.disconnectDevice(),
            icon: const Icon(Icons.link_off, color: GG.muted),
          ),
      ],
    );
  }

  Widget _connectCard() {
    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            const Icon(Icons.bluetooth_searching, color: GG.neon, size: 28),
            const SizedBox(width: 12),
            Expanded(child: Text('Aucun appareil connecté', style: GG.title(15))),
          ]),
          const SizedBox(height: 10),
          Text(
            'Connectez le bracelet GreenGlass par Bluetooth, ou lancez le mode démo pour voir l’appli avec des données simulées.',
            style: GG.body(13.5, color: GG.muted),
          ),
          const SizedBox(height: 14),
          Row(children: [
            Expanded(
              child: GlassButton(
                label: 'Se connecter',
                icon: Icons.bluetooth,
                onPressed: () => showConnectSheet(context),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: GlassButton(
                label: 'Mode démo',
                icon: Icons.play_circle_outline,
                accent: GG.lime,
                onPressed: () => app.startDemo(),
              ),
            ),
          ]),
        ],
      ),
    );
  }

  Widget _statusRow() {
    final v = app.current;
    final chips = <Widget>[];
    switch (app.link) {
      case LinkState.demo:
        chips.add(const StatusChip(label: 'Mode démo', color: GG.lime, icon: Icons.play_arrow));
        break;
      case LinkState.reconnecting:
        chips.add(const StatusChip(label: 'Reconnexion…', color: GG.warning, icon: Icons.sync));
        break;
      default:
        chips.add(StatusChip(label: app.deviceLabel ?? 'Connecté', color: GG.neon, icon: Icons.bluetooth_connected));
    }
    if (v != null && app.link != LinkState.demo) {
      chips.add(v.finger
          ? const StatusChip(label: 'Doigt détecté', color: GG.neon, icon: Icons.fingerprint)
          : const StatusChip(label: 'Posez le doigt sur le capteur', color: GG.warning, icon: Icons.touch_app));
      if (v.demo) chips.add(const StatusChip(label: 'Données simulées', color: GG.lime, icon: Icons.science));
    }
    return Wrap(spacing: 8, runSpacing: 8, children: chips);
  }

  Widget _alertBanner() {
    final crit = app.alert.level == AlertLevel.critical;
    final color = crit ? GG.critical : GG.warning;
    return GlassCard(
      accent: color,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(crit ? Icons.error : Icons.warning_amber_rounded, color: color, size: 28),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(crit ? 'ALERTE CRITIQUE' : 'ATTENTION', style: GG.title(14, color: color)),
                const SizedBox(height: 4),
                for (final r in app.alert.reasons) Text('• $r', style: GG.body(13.5)),
                const SizedBox(height: 6),
                Text('Si vous vous sentez mal, contactez un professionnel de santé ou les urgences.',
                    style: GG.body(11.5, color: GG.muted)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ------------------------------------------------------------------ mesures

  Color get _alertColor {
    switch (app.alert.level) {
      case AlertLevel.critical:
        return GG.critical;
      case AlertLevel.warning:
        return GG.warning;
      case AlertLevel.none:
        return GG.lime;
    }
  }

  Widget _hero() {
    final v = app.current;
    final hr = v?.hr;
    final ratio = hr == null ? 0.0 : ((hr - 40) / 140).clamp(0.0, 1.0).toDouble();
    final color = _alertColor;
    return GlassCard(
      accent: color,
      child: Column(
        children: [
          RingGauge(
            value: ratio,
            color: color,
            size: 200,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                PulseIcon(
                  bpm: hr,
                  color: color,
                  size: 40,
                  mood: app.alert.level == AlertLevel.critical ? 2 : (app.alert.level == AlertLevel.warning ? 1 : 0),
                ),
                const SizedBox(height: 4),
                Text(fmtNum(hr), style: GG.title(46, color: GG.text)),
                Text('bpm', style: GG.body(13, color: color, weight: FontWeight.w600)),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Text('FRÉQUENCE CARDIAQUE', style: GG.title(11.5, color: GG.muted, weight: 600)),
        ],
      ),
    );
  }

  Widget _tile(IconData icon, String label, String value, String unit, Color color, {String? tag}) {
    return GlassCard(
      accent: color,
      cut: 22,
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Icon(icon, color: color, size: 18),
            const SizedBox(width: 6),
            Expanded(child: Text(label, style: GG.body(11.5, color: GG.muted, weight: FontWeight.w500))),
          ]),
          const SizedBox(height: 8),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(value, style: GG.title(24, color: GG.text)),
          ),
          Text(unit, style: GG.body(11.5, color: color, weight: FontWeight.w600)),
          if (tag != null) ...[
            const SizedBox(height: 4),
            Text(tag, style: GG.body(10.5, color: GG.muted)),
          ],
        ],
      ),
    );
  }

  Widget _tiles() {
    final v = app.current;
    final bpText = (v != null && v.hasBp) ? '${v.bpSys}/${v.bpDia}' : '--';
    final bpTag = v == null
        ? null
        : (v.bpSrc == 'manual' ? 'saisie manuelle' : (v.bpSrc == 'estimate' ? 'indicatif, non médical' : null));
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: _tile(Icons.air, 'SpO₂', fmtNum(v?.spo2), '%', GG.aqua)),
        const SizedBox(width: 10),
        Expanded(child: _tile(Icons.thermostat, 'Température', fmtNum(v?.temp, decimals: 1), '°C cutanée', GG.yellowGreen)),
        const SizedBox(width: 10),
        Expanded(child: _tile(Icons.speed, 'Tension', bpText, 'mmHg', GG.mint, tag: bpTag)),
      ],
    );
  }

  // ------------------------------------------------------------------ IA

  Widget _aiCard() {
    final d = app.detector;
    String title = '';
    String detail = '';
    Color color = GG.muted;
    switch (d.level) {
      case AiLevel.normal:
        title = 'Comportement normal';
        color = GG.neon;
        detail = 'Les mesures des dernières secondes sont cohérentes avec un état habituel.';
        break;
      case AiLevel.attention:
        title = 'Évolution inhabituelle';
        color = GG.warning;
        detail = 'Les mesures s’écartent de ce que le modèle considère comme normal.';
        break;
      case AiLevel.anomaly:
        title = 'Anomalie détectée';
        color = GG.critical;
        detail = 'Écart important par rapport au comportement appris par le réseau de neurones.';
        break;
      case AiLevel.learning:
        title = d.available ? 'Analyse en cours…' : 'Modèle IA indisponible';
        color = GG.muted;
        detail = d.available
            ? 'Collecte de ${d.stepsCollected}/${d.stepsNeeded} pas (24 s de mesures valides nécessaires).'
            : 'Le fichier du modèle est absent de l’appli.';
    }
    final score = d.lastScore;
    final bar = score == null ? 0.0 : (score / 3).clamp(0.0, 1.0).toDouble();
    return GlassCard(
      accent: color == GG.muted ? GG.neon : color,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Icon(Icons.psychology, color: color, size: 24),
            const SizedBox(width: 10),
            Expanded(child: Text('ANALYSE IA · DEEP LEARNING', style: GG.title(11.5, color: GG.muted, weight: 600))),
          ]),
          const SizedBox(height: 8),
          Text(title, style: GG.title(16, color: color)),
          const SizedBox(height: 4),
          Text(detail, style: GG.body(12.5, color: GG.muted)),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: bar,
              minHeight: 8,
              backgroundColor: GG.a(color == GG.muted ? GG.neon : color, 0.15),
              valueColor: AlwaysStoppedAnimation<Color>(color == GG.muted ? GG.neon : color),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            score == null ? 'Score : --' : 'Score ${score.toStringAsFixed(2)} (seuil = 1,00)',
            style: GG.body(11.5, color: GG.muted),
          ),
        ],
      ),
    );
  }

  // ------------------------------------------------------------------ courbe

  Widget _chartCard() {
    final pts = app.live.length > 120 ? app.live.sublist(app.live.length - 120) : app.live;
    List<double?> values = const [];
    Color color = GG.lime;
    String unit = '';
    int decimals = 0;
    double? lo;
    double? hi;
    switch (_metric) {
      case _Metric.hr:
        values = pts.map<double?>((v) => v.hr?.toDouble()).toList();
        color = GG.lime;
        unit = 'bpm';
        lo = 50;
        hi = 110;
        break;
      case _Metric.spo2:
        values = pts.map<double?>((v) => v.spo2?.toDouble()).toList();
        color = GG.aqua;
        unit = '%';
        lo = 90;
        hi = 100;
        break;
      case _Metric.temp:
        values = pts.map<double?>((v) => v.temp).toList();
        color = GG.yellowGreen;
        unit = '°C';
        decimals = 1;
        lo = 32;
        hi = 36;
        break;
    }
    Widget chip(String label, _Metric m, Color c) => ChoiceChip(
          label: Text(label, style: GG.body(12.5, color: _metric == m ? GG.onAccent : GG.text, weight: FontWeight.w600)),
          selected: _metric == m,
          selectedColor: c,
          backgroundColor: GG.a(c, 0.12),
          side: BorderSide(color: GG.a(c, 0.5)),
          showCheckmark: false,
          onSelected: (_) => setState(() => _metric = m),
        );
    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            const Icon(Icons.show_chart, color: GG.neon, size: 20),
            const SizedBox(width: 8),
            Expanded(child: Text('EN DIRECT · 2 DERNIÈRES MINUTES', style: GG.title(11.5, color: GG.muted, weight: 600))),
            Text(unit, style: GG.body(12, color: color, weight: FontWeight.w600)),
          ]),
          const SizedBox(height: 10),
          Wrap(spacing: 8, children: [
            chip('FC', _Metric.hr, GG.lime),
            chip('SpO₂', _Metric.spo2, GG.aqua),
            chip('Température', _Metric.temp, GG.yellowGreen),
          ]),
          const SizedBox(height: 12),
          NeonChart(values: values, color: color, decimals: decimals, minHint: lo, maxHint: hi),
        ],
      ),
    );
  }

  Widget _demoControls() {
    return GlassCard(
      accent: GG.lime,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('SIMULER UN ÉVÉNEMENT (30 s)', style: GG.title(11.5, color: GG.lime, weight: 600)),
          const SizedBox(height: 4),
          Text('Pour montrer les alertes et la détection d’anomalies au jury.', style: GG.body(12, color: GG.muted)),
          const SizedBox(height: 10),
          Wrap(spacing: 8, runSpacing: 8, children: [
            GlassButton(label: 'Tachycardie', icon: Icons.favorite, accent: GG.critical, compact: true,
                onPressed: () => app.demo.trigger('tachycardie')),
            GlassButton(label: 'Hypoxie', icon: Icons.air, accent: GG.critical, compact: true,
                onPressed: () => app.demo.trigger('hypoxie')),
            GlassButton(label: 'Fièvre', icon: Icons.thermostat, accent: GG.warning, compact: true,
                onPressed: () => app.demo.trigger('fievre')),
          ]),
        ],
      ),
    );
  }
}
