import 'dart:async';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import '../config.dart';
import '../models/models.dart';
import '../services/alert_engine.dart';
import '../services/anomaly.dart';
import '../services/ble_service.dart';
import '../services/cloud_service.dart';
import '../services/demo_service.dart';
import '../services/history_store.dart';
import 'settings.dart';

enum LinkState { disconnected, connecting, connected, reconnecting, demo }

/// Cerveau de l'appli : relie Bluetooth / démo, alertes, IA, historique et cloud.
class AppController extends ChangeNotifier {
  final Settings settings = Settings();
  final HistoryStore store = HistoryStore();
  final CloudService cloud = CloudService();
  final BleService ble = BleService();
  final DemoService demo = DemoService();
  AnomalyDetector detector = AnomalyDetector(null);

  bool ready = false;
  LinkState link = LinkState.disconnected;
  String? deviceLabel;
  String? linkMessage; // message d'information ou d'erreur à afficher

  Vitals? current;
  final List<Vitals> live = []; // 5 dernières minutes (1 point / s)
  AlertResult alert = AlertResult.none;
  ManualBp? manualBp;

  AlertLevel _lastRaw = AlertLevel.none;
  int _streak = 0;

  // fenêtre d'enregistrement (~10 s)
  final List<Vitals> _win = [];
  DateTime? _winStart;
  AlertLevel _winWorst = AlertLevel.none;

  Timer? _syncTimer;
  bool _syncing = false;

  Future<void> init() async {
    await settings.load();
    await store.init();
    try {
      detector = AnomalyDetector(await AnomalyModel.loadAsset('assets/models/anomaly_model.json'));
    } catch (_) {
      detector = AnomalyDetector(null);
    }
    if (settings.manualSys != null && settings.manualDia != null) {
      manualBp = ManualBp(settings.manualSys!, settings.manualDia!,
          DateTime.fromMillisecondsSinceEpoch(settings.manualAt));
    }

    ble.vitals.listen((v) {
      if (link == LinkState.connected || link == LinkState.reconnecting) onVitals(v);
    });
    demo.vitals.listen((v) {
      if (link == LinkState.demo) onVitals(v);
    });
    ble.events.listen(_onBleEvent);

    // Cloud : clés de compilation ou clés saisies dans l'appli
    final url = AppConfig.supabaseUrl.isNotEmpty ? AppConfig.supabaseUrl : settings.cloudUrl;
    final key = AppConfig.supabaseAnonKey.isNotEmpty ? AppConfig.supabaseAnonKey : settings.cloudKey;
    if (url.isNotEmpty && key.isNotEmpty) {
      await cloud.init(url, key);
    }
    _syncTimer = Timer.periodic(const Duration(seconds: 60), (_) => syncCloud());

    ready = true;
    notifyListeners();
  }

  // ------------------------------------------------------------------ connexion

  bool get isLive => link == LinkState.connected || link == LinkState.reconnecting || link == LinkState.demo;

  Future<void> startDemo() async {
    await disconnectDevice(quiet: true);
    detector.reset();
    live.clear();
    current = null;
    alert = AlertResult.none;
    link = LinkState.demo;
    deviceLabel = 'Mode démo';
    linkMessage = null;
    demo.start();
    notifyListeners();
  }

  Future<void> connectDevice(BluetoothDevice d, String label) async {
    demo.stop();
    detector.reset();
    live.clear();
    current = null;
    alert = AlertResult.none;
    link = LinkState.connecting;
    deviceLabel = label;
    linkMessage = null;
    notifyListeners();
    try {
      await ble.connect(d);
      // la connexion est confirmée par l'événement BleLinkEvent.connected
    } catch (e) {
      link = LinkState.disconnected;
      linkMessage = 'Connexion impossible : $e';
      notifyListeners();
    }
  }

  /// Arrête le mode démo ou la liaison Bluetooth.
  Future<void> disconnectDevice({bool quiet = false}) async {
    demo.stop();
    await ble.disconnect();
    await _flushWindow();
    link = LinkState.disconnected;
    deviceLabel = null;
    if (!quiet) linkMessage = null;
    detector.reset();
    alert = AlertResult.none;
    notifyListeners();
  }

  void _onBleEvent(BleLinkEvent e) {
    switch (e) {
      case BleLinkEvent.connected:
        link = LinkState.connected;
        linkMessage = null;
        break;
      case BleLinkEvent.lost:
        link = LinkState.reconnecting;
        linkMessage = 'Liaison perdue, reconnexion…';
        break;
      case BleLinkEvent.reconnected:
        link = LinkState.connected;
        linkMessage = null;
        break;
      case BleLinkEvent.failed:
        link = LinkState.disconnected;
        linkMessage = 'Reconnexion impossible. Rapprochez le bracelet puis reconnectez-vous.';
        break;
      case BleLinkEvent.badData:
        linkMessage = 'Mesures illisibles (messages tronqués ?). Reconnectez-vous ; vérifiez le MTU (CONTRAT_BLE.md).';
        break;
    }
    notifyListeners();
  }

  // ------------------------------------------------------------------ mesures

  void onVitals(Vitals raw) {
    var v = raw;
    final m = manualBp;
    if (m != null && !_bpExpired(m)) {
      v = raw.withBp(m.sys, m.dia, 'manual'); // la saisie remplace l'estimation, mais seulement pendant 6 h
    } else if (m != null && raw.bpSrc == 'manual') {
      ble.sendCommand({'clear_bp': true}); // saisie expirée : le bracelet repasse à l'estimation
    }

    current = v;
    live.add(v);
    if (live.length > 300) live.removeAt(0);

    final res = AlertEngine.evaluate(v, settings.thresholds);
    if (res.level == _lastRaw) {
      _streak++;
    } else {
      _lastRaw = res.level;
      _streak = 1;
    }
    if (_streak >= 2) {
      final before = alert.level;
      alert = res; // il faut 2 mesures consécutives pour changer l'état
      if (res.level.index > before.index) _signal(res.level);
    }

    detector.add(v);
    _record(v, res.level);
    notifyListeners();
  }

  /// Durée de validité d'une tension saisie : au-delà, elle n'est plus appliquée aux nouvelles mesures.
  static const Duration bpValidity = Duration(hours: 6);
  bool _bpExpired(ManualBp m) => DateTime.now().difference(m.at) > bpValidity;
  bool get manualBpActive => manualBp != null && !_bpExpired(manualBp!);

  /// Alerte sonore + vibration (appli au premier plan uniquement).
  void _signal(AlertLevel level) {
    if (level == AlertLevel.none) return;
    if (level == AlertLevel.critical) {
      HapticFeedback.heavyImpact();
      SystemSound.play(SystemSoundType.alert);
    } else {
      HapticFeedback.mediumImpact();
    }
  }

  void _record(Vitals v, AlertLevel level) {
    _winStart ??= v.time;
    if (v.finger || v.demo) _win.add(v);
    if (level.index > _winWorst.index) _winWorst = level;
    if (v.time.difference(_winStart!).inSeconds >= 10) {
      _flushWindow();
    }
  }

  Future<void> _flushWindow() async {
    if (_win.isNotEmpty) {
      double? avgI(Iterable<int?> xs) {
        final l = xs.whereType<int>().toList();
        if (l.isEmpty) return null;
        return l.reduce((a, b) => a + b) / l.length;
      }

      final hr = avgI(_win.map((v) => v.hr));
      final sp = avgI(_win.map((v) => v.spo2));
      final temps = _win.map((v) => v.temp).whereType<double>().toList();
      final temp = temps.isEmpty ? null : temps.reduce((a, b) => a + b) / temps.length;
      final last = _win.last;
      store.add(Sample(
        t: DateTime.now().millisecondsSinceEpoch,
        hr: hr?.round(),
        spo2: sp?.round(),
        temp: temp == null ? null : double.parse(temp.toStringAsFixed(1)),
        bpSys: last.bpSys,
        bpDia: last.bpDia,
        bpSrc: last.bpSrc,
        alert: alertName(_winWorst),
        score: detector.lastScore,
        demo: last.demo,
      ));
    }
    _win.clear();
    _winStart = null;
    _winWorst = AlertLevel.none;
  }

  // ------------------------------------------------------------------ tension saisie

  Future<void> saveManualBp(int sys, int dia) async {
    manualBp = ManualBp(sys, dia, DateTime.now());
    await settings.saveManualBp(sys, dia);
    await ble.sendCommand({'bp_sys': sys, 'bp_dia': dia});
    final v = Vitals(bpSys: sys, bpDia: dia, bpSrc: 'manual', finger: true, time: DateTime.now());
    final res = AlertEngine.evaluate(v, settings.thresholds);
    store.add(Sample(
      t: DateTime.now().millisecondsSinceEpoch,
      bpSys: sys,
      bpDia: dia,
      bpSrc: 'manual',
      alert: alertName(res.level),
      demo: link == LinkState.demo,
    ));
    notifyListeners();
  }

  Future<void> clearManualBp() async {
    manualBp = null;
    await settings.saveManualBp(null, null);
    await ble.sendCommand({'clear_bp': true});
    notifyListeners();
  }

  // ------------------------------------------------------------------ cloud

  Future<void> syncCloud() async {
    if (_syncing || !cloud.ready || !cloud.loggedIn || !settings.cloudSync) return;
    _syncing = true;
    try {
      await store.flush();
      final pending = await store.loadSince(settings.uploadedUntil, limit: 500);
      if (pending.isNotEmpty) {
        await cloud.upload(pending);
        await settings.setUploadedUntil(pending.last.t);
      }
    } catch (e) {
      cloud.error = 'Synchronisation en attente (hors ligne ?) : $e';
    } finally {
      _syncing = false;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _syncTimer?.cancel();
    super.dispose();
  }
}
