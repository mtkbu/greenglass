import 'dart:async';
import 'dart:math' as math;
import '../models/models.dart';

/// Simulateur de bracelet pour présenter l'appli sans matériel.
/// Même format de données que le firmware (voir CONTRAT_BLE.md).
class DemoService {
  final StreamController<Vitals> _c = StreamController<Vitals>.broadcast();
  Stream<Vitals> get vitals => _c.stream;

  Timer? _timer;
  final math.Random _r = math.Random();
  double _hr = 74;
  double _sp = 97.5;
  double _t = 33.8;
  int _tick = 0;
  String? scenario; // tachycardie | hypoxie | fievre
  int _left = 0;

  bool get running => _timer != null;

  void start() {
    if (_timer != null) return;
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _step());
  }

  void stop() {
    _timer?.cancel();
    _timer = null;
    scenario = null;
    _left = 0;
  }

  /// Simule un événement anormal pendant ~30 s (pour montrer alertes et score IA).
  void trigger(String name) {
    scenario = name;
    _left = 30;
  }

  int _ci(num v, int lo, int hi) => v.round().clamp(lo, hi).toInt();

  void _step() {
    _tick++;
    var tHr = 74 + 9 * math.sin(_tick / 23.0);
    var tSp = 97.5 + 1.0 * math.sin(_tick / 41.0);
    var tT = 33.8 + 0.4 * math.sin(_tick / 67.0);

    if (scenario != null) {
      switch (scenario) {
        case 'tachycardie':
          tHr = 138;
          break;
        case 'hypoxie':
          tSp = 88;
          tHr += 12;
          break;
        case 'fievre':
          tT = 38.4;
          tHr += 8;
          break;
      }
      _left--;
      if (_left <= 0) scenario = null;
    }

    _hr += (tHr - _hr) * 0.30 + (_r.nextDouble() - 0.5) * 1.6;
    _sp += (tSp - _sp) * 0.30 + (_r.nextDouble() - 0.5) * 0.5;
    _t += (tT - _t) * 0.20 + (_r.nextDouble() - 0.5) * 0.06;

    final hr = _ci(_hr, 40, 200);
    final sp = _ci(_sp, 70, 100);
    final bpS = _ci(112 + (hr - 72) * 0.30, 90, 160);
    final bpD = _ci(72 + (hr - 72) * 0.15, 55, 100);

    _c.add(Vitals(
      hr: hr,
      spo2: sp,
      temp: double.parse(_t.toStringAsFixed(1)),
      bpSys: bpS,
      bpDia: bpD,
      bpSrc: 'estimate',
      finger: true,
      demo: true,
      time: DateTime.now(),
    ));
  }
}
