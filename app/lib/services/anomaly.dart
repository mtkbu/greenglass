import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/services.dart' show rootBundle;
import '../models/models.dart';

class _Layer {
  final List<List<double>> w; // w[entrée][sortie]
  final List<double> b;
  final bool tanh;
  _Layer(this.w, this.b, this.tanh);
}

/// Autoencodeur dense exécuté en Dart pur (pas de bibliothèque native, fonctionne hors ligne).
/// Le fichier JSON est produit par ia/train_anomaly.py (ou le notebook Colab).
class AnomalyModel {
  final int windowSteps;
  final int stepSeconds;
  final List<double> mean;
  final List<double> std;
  final double threshold;
  final List<_Layer> _layers;
  final Map<String, dynamic> metrics;
  final List<dynamic> selftest;

  AnomalyModel._(this.windowSteps, this.stepSeconds, this.mean, this.std, this.threshold, this._layers,
      this.metrics, this.selftest);

  factory AnomalyModel.fromJson(Map<String, dynamic> j) {
    List<double> dl(dynamic l) => (l as List).map((e) => (e as num).toDouble()).toList();
    final layers = <_Layer>[];
    for (final l in (j['layers'] as List)) {
      final m = l as Map<String, dynamic>;
      final w = (m['w'] as List).map((row) => dl(row)).toList();
      layers.add(_Layer(w, dl(m['b']), m['act'] == 'tanh'));
    }
    final norm = j['norm'] as Map<String, dynamic>;
    return AnomalyModel._(
      (j['window_steps'] as num).toInt(),
      (j['step_seconds'] as num).toInt(),
      dl(norm['mean']),
      dl(norm['std']),
      (j['threshold'] as num).toDouble(),
      layers,
      (j['metrics'] as Map<String, dynamic>?) ?? <String, dynamic>{},
      (j['selftest'] as List?) ?? <dynamic>[],
    );
  }

  static Future<AnomalyModel> loadAsset(String path) async {
    final s = await rootBundle.loadString(path);
    return AnomalyModel.fromJson(jsonDecode(s) as Map<String, dynamic>);
  }

  /// [raw] : windowSteps x 3 valeurs brutes, ordre « par pas » [hr, spo2, temp, hr, spo2, temp, ...].
  double mse(List<double> raw) {
    final n = raw.length;
    final input = List<double>.filled(n, 0);
    for (var i = 0; i < n; i++) {
      final c = i % 3;
      input[i] = (raw[i] - mean[c]) / std[c];
    }
    var a = input;
    for (final layer in _layers) {
      final outN = layer.b.length;
      final out = List<double>.filled(outN, 0);
      for (var j = 0; j < outN; j++) {
        var s = layer.b[j];
        for (var i = 0; i < a.length; i++) {
          s += a[i] * layer.w[i][j];
        }
        out[j] = layer.tanh ? _tanh(s) : s;
      }
      a = out;
    }
    var e = 0.0;
    for (var i = 0; i < n; i++) {
      final d = a[i] - input[i];
      e += d * d;
    }
    return e / n;
  }

  /// Score d'anomalie : 1,0 = seuil.
  double score(List<double> raw) => mse(raw) / threshold;

  static double _tanh(double x) {
    if (x > 20) return 1.0;
    if (x < -20) return -1.0;
    final e2 = math.exp(2 * x);
    return (e2 - 1) / (e2 + 1);
  }
}

enum AiLevel { learning, normal, attention, anomaly }

/// Alimenté une fois par seconde : regroupe les mesures par pas de 3 s, puis calcule le score sur 8 pas (24 s).
class AnomalyDetector {
  final AnomalyModel? model;
  AnomalyDetector(this.model);

  final List<List<double>> _acc = [];
  final List<List<double>> _steps = [];
  double? lastScore;
  AiLevel level = AiLevel.learning;
  double _prev = 0;

  bool get available => model != null;

  int get stepsCollected => _steps.length;
  int get stepsNeeded => model?.windowSteps ?? 8;

  void reset() {
    _acc.clear();
    _steps.clear();
    lastScore = null;
    level = AiLevel.learning;
    _prev = 0;
  }

  /// Retourne true si le score vient d'être mis à jour.
  bool add(Vitals v) {
    final m = model;
    if (m == null) return false;
    final hr = v.hr;
    final sp = v.spo2;
    final tp = v.temp;
    if ((!v.finger && !v.demo) || hr == null || sp == null || tp == null) {
      // données manquantes : on repart de zéro plutôt que de scorer une fenêtre trouée
      if (_acc.isNotEmpty || _steps.isNotEmpty) reset();
      return false;
    }
    _acc.add([hr.toDouble(), sp.toDouble(), tp]);
    if (_acc.length < m.stepSeconds) return false;

    final step = [0.0, 0.0, 0.0];
    for (final s in _acc) {
      for (var c = 0; c < 3; c++) {
        step[c] += s[c] / _acc.length;
      }
    }
    _acc.clear();
    _steps.add(step);
    if (_steps.length > m.windowSteps) _steps.removeAt(0);
    if (_steps.length < m.windowSteps) return false;

    final raw = <double>[for (final s in _steps) ...s];
    final sc = m.score(raw);
    lastScore = sc;
    final both = math.min(sc, _prev); // il faut 2 pas consécutifs au-dessus du seuil
    _prev = sc;
    level = both >= 2.0 ? AiLevel.anomaly : (both >= 1.0 ? AiLevel.attention : AiLevel.normal);
    return true;
  }
}
