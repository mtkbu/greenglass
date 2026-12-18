import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import '../main.dart' show app;
import '../models/models.dart';
import '../theme.dart';
import '../util.dart';
import '../widgets/glass.dart';
import '../widgets/neon_chart.dart';

enum _HMetric { hr, spo2, temp }

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  DateTime _day = DateTime.now();
  _HMetric _metric = _HMetric.hr;
  late Future<List<Sample>> _future;

  @override
  void initState() {
    super.initState();
    _future = app.store.loadDay(_day);
  }

  void _reload() => setState(() => _future = app.store.loadDay(_day));

  void _shift(int days) {
    final d = _day.add(Duration(days: days));
    if (d.isAfter(DateTime.now())) return;
    _day = d;
    _reload();
  }

  Future<void> _export() async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final path = await app.store.exportCsv();
      await Share.shareXFiles([XFile(path)], text: 'Historique GreenGlass');
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('Export impossible : $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
      children: [
        Text('HISTORIQUE', style: GG.title(22, color: GG.neon)),
        Text('Moyennes sur ~10 s, conservées 60 jours sur le téléphone', style: GG.body(12.5, color: GG.muted)),
        const SizedBox(height: 14),
        GlassCard(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
          child: Row(children: [
            IconButton(onPressed: () => _shift(-1), icon: const Icon(Icons.chevron_left, color: GG.neon)),
            Expanded(
              child: Text(fmtDay(_day), textAlign: TextAlign.center, style: GG.body(14, weight: FontWeight.w600)),
            ),
            IconButton(
              onPressed: sameDay(_day, DateTime.now()) ? null : () => _shift(1),
              icon: Icon(Icons.chevron_right, color: sameDay(_day, DateTime.now()) ? GG.muted : GG.neon),
            ),
            IconButton(onPressed: _reload, icon: const Icon(Icons.refresh, color: GG.neon)),
          ]),
        ),
        const SizedBox(height: 12),
        FutureBuilder<List<Sample>>(
          future: _future,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) {
              return const Padding(
                padding: EdgeInsets.all(30),
                child: Center(child: CircularProgressIndicator(color: GG.neon)),
              );
            }
            final data = snap.data ?? <Sample>[];
            if (data.isEmpty) {
              return GlassCard(
                child: Text('Aucune mesure enregistrée ce jour-là. Connectez le bracelet ou lancez le mode démo.',
                    style: GG.body(14)),
              );
            }
            return _content(data);
          },
        ),
        const SizedBox(height: 14),
        GlassButton(label: 'Exporter tout l’historique (CSV)', icon: Icons.ios_share, onPressed: _export),
      ],
    );
  }

  Widget _content(List<Sample> data) {
    final withVitals = data.where((s) => s.hr != null || s.spo2 != null || s.temp != null).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _stats(withVitals),
        const SizedBox(height: 12),
        _chart(withVitals),
        const SizedBox(height: 12),
        _bpList(data),
        _alertList(data),
      ],
    );
  }

  Widget _statCard(String label, IconData icon, Color color, String unit, List<double> xs, int dec) {
    // List<double> (et non List<num>) : reduce sur une List<int> typée List<num> plantait à l'exécution.
    String f(double v) => v.toStringAsFixed(dec);
    final has = xs.isNotEmpty;
    final mn = has ? xs.reduce((a, b) => a < b ? a : b) : 0.0;
    final mx = has ? xs.reduce((a, b) => a > b ? a : b) : 0.0;
    final avg = has ? xs.reduce((a, b) => a + b) / xs.length : 0.0;
    return GlassCard(
      accent: color,
      cut: 22,
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Icon(icon, color: color, size: 18),
            const SizedBox(width: 6),
            Expanded(child: Text(label, style: GG.body(11.5, color: GG.muted, weight: FontWeight.w500))),
          ]),
          const SizedBox(height: 6),
          Text(has ? f(avg) : '--', style: GG.title(22)),
          Text('moy. · $unit', style: GG.body(11, color: color)),
          const SizedBox(height: 4),
          Text(has ? 'min ${f(mn)} · max ${f(mx)}' : 'pas de données', style: GG.body(10.5, color: GG.muted)),
        ],
      ),
    );
  }

  Widget _stats(List<Sample> d) {
    final hr = d.map((s) => s.hr).whereType<int>().map((e) => e.toDouble()).toList();
    final sp = d.map((s) => s.spo2).whereType<int>().map((e) => e.toDouble()).toList();
    final tp = d.map((s) => s.temp).whereType<double>().toList();
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: _statCard('FC', Icons.favorite, GG.lime, 'bpm', hr, 0)),
        const SizedBox(width: 10),
        Expanded(child: _statCard('SpO₂', Icons.air, GG.aqua, '%', sp, 0)),
        const SizedBox(width: 10),
        Expanded(child: _statCard('Temp.', Icons.thermostat, GG.yellowGreen, '°C', tp, 1)),
      ],
    );
  }

  /// Réduit à ~150 points pour garder un graphique fluide.
  List<double?> _series(List<Sample> d, double? Function(Sample) pick) {
    final vals = d.map(pick).toList();
    if (vals.length <= 150) return vals;
    final out = <double?>[];
    final stepSize = vals.length / 150;
    for (var i = 0; i < 150; i++) {
      final from = (i * stepSize).floor();
      final to = ((i + 1) * stepSize).floor().clamp(from + 1, vals.length).toInt();
      final chunk = vals.sublist(from, to).whereType<double>().toList();
      out.add(chunk.isEmpty ? null : chunk.reduce((a, b) => a + b) / chunk.length);
    }
    return out;
  }

  Widget _chart(List<Sample> d) {
    if (d.isEmpty) return const SizedBox.shrink(); // jour avec seulement des tensions saisies
    List<double?> values = const [];
    Color color = GG.lime;
    int dec = 0;
    switch (_metric) {
      case _HMetric.hr:
        values = _series(d, (s) => s.hr?.toDouble());
        color = GG.lime;
        break;
      case _HMetric.spo2:
        values = _series(d, (s) => s.spo2?.toDouble());
        color = GG.aqua;
        break;
      case _HMetric.temp:
        values = _series(d, (s) => s.temp);
        color = GG.yellowGreen;
        dec = 1;
        break;
    }
    Widget chip(String label, _HMetric m, Color c) => ChoiceChip(
          label: Text(label, style: GG.body(12.5, color: _metric == m ? GG.onAccent : GG.text, weight: FontWeight.w600)),
          selected: _metric == m,
          selectedColor: c,
          backgroundColor: GG.a(c, 0.12),
          side: BorderSide(color: GG.a(c, 0.5)),
          showCheckmark: false,
          onSelected: (_) => setState(() => _metric = m),
        );
    final first = d.first.time;
    final last = d.last.time;
    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(spacing: 8, children: [
            chip('FC', _HMetric.hr, GG.lime),
            chip('SpO₂', _HMetric.spo2, GG.aqua),
            chip('Température', _HMetric.temp, GG.yellowGreen),
          ]),
          const SizedBox(height: 12),
          NeonChart(values: values, color: color, decimals: dec),
          const SizedBox(height: 6),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Text(fmtTime(first), style: GG.body(11, color: GG.muted)),
            Text(fmtTime(last), style: GG.body(11, color: GG.muted)),
          ]),
        ],
      ),
    );
  }

  Widget _bpList(List<Sample> d) {
    final bp = d.where((s) => s.bpSrc == 'manual' && s.bpSys != null && s.hr == null).toList();
    if (bp.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: GlassCard(
        accent: GG.mint,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('TENSION SAISIE', style: GG.title(11.5, color: GG.mint, weight: 600)),
            const SizedBox(height: 8),
            for (final s in bp)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(children: [
                  Text(fmtTime(s.time), style: GG.body(13, color: GG.muted)),
                  const SizedBox(width: 12),
                  Text('${s.bpSys}/${s.bpDia} mmHg', style: GG.body(14, weight: FontWeight.w600)),
                ]),
              ),
          ],
        ),
      ),
    );
  }

  Widget _alertList(List<Sample> d) {
    // regroupe les points d'alerte consécutifs
    final events = <List<Sample>>[];
    List<Sample>? cur;
    for (final s in d) {
      if (s.alert != 'none') {
        cur ??= <Sample>[];
        cur.add(s);
      } else if (cur != null) {
        events.add(cur);
        cur = null;
      }
    }
    if (cur != null) events.add(cur);
    if (events.isEmpty) {
      return GlassCard(
        child: Row(children: [
          const Icon(Icons.check_circle_outline, color: GG.neon),
          const SizedBox(width: 10),
          Expanded(child: Text('Aucune alerte ce jour-là.', style: GG.body(14))),
        ]),
      );
    }
    return GlassCard(
      accent: GG.warning,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('ALERTES (${events.length})', style: GG.title(11.5, color: GG.warning, weight: 600)),
          const SizedBox(height: 8),
          for (final e in events.take(30))
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Icon(
                  e.any((s) => s.alert == 'critical') ? Icons.error : Icons.warning_amber_rounded,
                  size: 18,
                  color: e.any((s) => s.alert == 'critical') ? GG.critical : GG.warning,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '${fmtTime(e.first.time)}–${fmtTime(e.last.time)} · '
                    '${e.any((s) => s.alert == 'critical') ? 'critique' : 'avertissement'}'
                    '${_peak(e)}',
                    style: GG.body(13),
                  ),
                ),
              ]),
            ),
        ],
      ),
    );
  }

  String _peak(List<Sample> e) {
    final hrs = e.map((s) => s.hr).whereType<int>().toList();
    final sps = e.map((s) => s.spo2).whereType<int>().toList();
    final parts = <String>[];
    if (hrs.isNotEmpty) parts.add('FC max ${hrs.reduce((a, b) => a > b ? a : b)}');
    if (sps.isNotEmpty) parts.add('SpO₂ min ${sps.reduce((a, b) => a < b ? a : b)}');
    return parts.isEmpty ? '' : ' (${parts.join(', ')})';
  }
}
