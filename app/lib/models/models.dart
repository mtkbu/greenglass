import 'dart:convert';

enum AlertLevel { none, warning, critical }

String alertName(AlertLevel l) => l == AlertLevel.critical ? 'critical' : (l == AlertLevel.warning ? 'warning' : 'none');

AlertLevel alertFromName(String? s) =>
    s == 'critical' ? AlertLevel.critical : (s == 'warning' ? AlertLevel.warning : AlertLevel.none);

int? _asInt(dynamic v) => v is num ? v.round() : null;
double? _asDouble(dynamic v) => v is num ? v.toDouble() : null;

/// Une mesure instantanée (une notification BLE, ou une valeur du mode démo).
class Vitals {
  final int? hr;
  final int? spo2;
  final double? temp;
  final int? bpSys;
  final int? bpDia;
  final String bpSrc; // none | estimate | manual
  final bool finger;
  final String deviceAlert;
  final bool demo;
  final DateTime time;

  const Vitals({
    this.hr,
    this.spo2,
    this.temp,
    this.bpSys,
    this.bpDia,
    this.bpSrc = 'none',
    this.finger = false,
    this.deviceAlert = 'none',
    this.demo = false,
    required this.time,
  });

  factory Vitals.fromJson(Map<String, dynamic> j) => Vitals(
        hr: _asInt(j['hr']),
        spo2: _asInt(j['spo2']),
        temp: _asDouble(j['temp']),
        bpSys: _asInt(j['bp_sys']),
        bpDia: _asInt(j['bp_dia']),
        bpSrc: (j['bp_src'] as String?) ?? 'none',
        finger: j['finger'] == true,
        deviceAlert: (j['alert'] as String?) ?? 'none',
        demo: j['demo'] == true,
        time: DateTime.now(),
      );

  /// Décode le JSON reçu par Bluetooth ; renvoie null si le texte est invalide ou tronqué.
  static Vitals? tryParse(String text) {
    try {
      final d = jsonDecode(text);
      if (d is Map<String, dynamic>) return Vitals.fromJson(d);
    } catch (_) {}
    return null;
  }

  bool get hasBp => bpSys != null && bpDia != null;

  Vitals withBp(int sys, int dia, String src) => Vitals(
        hr: hr,
        spo2: spo2,
        temp: temp,
        bpSys: sys,
        bpDia: dia,
        bpSrc: src,
        finger: finger,
        deviceAlert: deviceAlert,
        demo: demo,
        time: time,
      );
}

/// Un point de l'historique (moyenne sur ~10 s).
class Sample {
  final int t; // millisecondes depuis 1970
  final int? hr;
  final int? spo2;
  final double? temp;
  final int? bpSys;
  final int? bpDia;
  final String bpSrc;
  final String alert; // none | warning | critical
  final double? score; // score d'anomalie IA
  final bool demo;

  const Sample({
    required this.t,
    this.hr,
    this.spo2,
    this.temp,
    this.bpSys,
    this.bpDia,
    this.bpSrc = 'none',
    this.alert = 'none',
    this.score,
    this.demo = false,
  });

  DateTime get time => DateTime.fromMillisecondsSinceEpoch(t);

  Map<String, dynamic> toJson() => {
        't': t,
        'hr': hr,
        'spo2': spo2,
        'temp': temp,
        'bs': bpSys,
        'bd': bpDia,
        'src': bpSrc,
        'al': alert,
        'sc': score,
        'demo': demo,
      };

  factory Sample.fromJson(Map<String, dynamic> j) => Sample(
        t: (j['t'] as num).toInt(),
        hr: _asInt(j['hr']),
        spo2: _asInt(j['spo2']),
        temp: _asDouble(j['temp']),
        bpSys: _asInt(j['bs']),
        bpDia: _asInt(j['bd']),
        bpSrc: (j['src'] as String?) ?? 'none',
        alert: (j['al'] as String?) ?? 'none',
        score: _asDouble(j['sc']),
        demo: j['demo'] == true,
      );
}

/// Seuils d'alerte réglables (valeurs par défaut à faire valider par un professionnel de santé).
class Thresholds {
  int hrWarnHigh;
  int hrWarnLow;
  int hrCritHigh;
  int hrCritLow;
  int spo2Warn;
  int spo2Crit;
  double tempWarn;
  double tempCrit;
  int sysWarn;
  int diaWarn;

  Thresholds({
    this.hrWarnHigh = 120,
    this.hrWarnLow = 50,
    this.hrCritHigh = 150,
    this.hrCritLow = 40,
    this.spo2Warn = 95,
    this.spo2Crit = 92,
    this.tempWarn = 37.5,
    this.tempCrit = 39.0,
    this.sysWarn = 140,
    this.diaWarn = 90,
  });

  Map<String, dynamic> toJson() => {
        'hrWarnHigh': hrWarnHigh,
        'hrWarnLow': hrWarnLow,
        'hrCritHigh': hrCritHigh,
        'hrCritLow': hrCritLow,
        'spo2Warn': spo2Warn,
        'spo2Crit': spo2Crit,
        'tempWarn': tempWarn,
        'tempCrit': tempCrit,
        'sysWarn': sysWarn,
        'diaWarn': diaWarn,
      };

  factory Thresholds.fromJson(Map<String, dynamic> j) {
    final d = Thresholds();
    return Thresholds(
      hrWarnHigh: _asInt(j['hrWarnHigh']) ?? d.hrWarnHigh,
      hrWarnLow: _asInt(j['hrWarnLow']) ?? d.hrWarnLow,
      hrCritHigh: _asInt(j['hrCritHigh']) ?? d.hrCritHigh,
      hrCritLow: _asInt(j['hrCritLow']) ?? d.hrCritLow,
      spo2Warn: _asInt(j['spo2Warn']) ?? d.spo2Warn,
      spo2Crit: _asInt(j['spo2Crit']) ?? d.spo2Crit,
      tempWarn: _asDouble(j['tempWarn']) ?? d.tempWarn,
      tempCrit: _asDouble(j['tempCrit']) ?? d.tempCrit,
      sysWarn: _asInt(j['sysWarn']) ?? d.sysWarn,
      diaWarn: _asInt(j['diaWarn']) ?? d.diaWarn,
    );
  }
}

/// Tension saisie à la main (mesurée avec un tensiomètre du commerce).
class ManualBp {
  final int sys;
  final int dia;
  final DateTime at;
  const ManualBp(this.sys, this.dia, this.at);
}
