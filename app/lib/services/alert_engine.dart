import '../models/models.dart';

class AlertResult {
  final AlertLevel level;
  final List<String> reasons;
  const AlertResult(this.level, this.reasons);
  static const AlertResult none = AlertResult(AlertLevel.none, <String>[]);
}

/// Évalue une mesure par rapport aux seuils réglables (alertes rouge / ambre).
class AlertEngine {
  static AlertResult evaluate(Vitals v, Thresholds t) {
    // Sans doigt, FC et SpO2 ne sont pas fiables ; le LM35 est un capteur séparé : la température reste évaluée.
    final reliable = v.finger || v.demo;

    var level = AlertLevel.none;
    final reasons = <String>[];

    void raise(AlertLevel l, String why) {
      if (l.index > level.index) level = l;
      reasons.add(why);
    }

    final hr = v.hr;
    if (reliable && hr != null) {
      if (hr >= t.hrCritHigh) {
        raise(AlertLevel.critical, 'Fréquence cardiaque très élevée ($hr bpm)');
      } else if (hr <= t.hrCritLow) {
        raise(AlertLevel.critical, 'Fréquence cardiaque très basse ($hr bpm)');
      } else if (hr > t.hrWarnHigh) {
        raise(AlertLevel.warning, 'Fréquence cardiaque élevée ($hr bpm)');
      } else if (hr < t.hrWarnLow) {
        raise(AlertLevel.warning, 'Fréquence cardiaque basse ($hr bpm)');
      }
    }

    final sp = v.spo2;
    if (reliable && sp != null) {
      if (sp < t.spo2Crit) {
        raise(AlertLevel.critical, 'SpO₂ très basse ($sp %)');
      } else if (sp < t.spo2Warn) {
        raise(AlertLevel.warning, 'SpO₂ basse ($sp %)');
      }
    }

    final tp = v.temp;
    if (tp != null) {
      if (tp >= t.tempCrit) {
        raise(AlertLevel.critical, 'Température cutanée très élevée (${tp.toStringAsFixed(1)} °C)');
      } else if (tp >= t.tempWarn) {
        raise(AlertLevel.warning, 'Température cutanée élevée (${tp.toStringAsFixed(1)} °C)');
      }
    }

    // La tension n'est évaluée que si elle a été SAISIE (mesure réelle), jamais l'estimation.
    if (v.bpSrc == 'manual' && v.bpSys != null && v.bpDia != null) {
      final s = v.bpSys!;
      final d = v.bpDia!;
      if (s >= 180 || d >= 120) {
        raise(AlertLevel.critical, 'Tension très élevée ($s/$d mmHg)');
      } else if (s >= t.sysWarn || d >= t.diaWarn) {
        raise(AlertLevel.warning, 'Tension élevée ($s/$d mmHg)');
      } else if (s < 90) {
        raise(AlertLevel.warning, 'Tension basse ($s/$d mmHg)');
      }
    }

    return AlertResult(level, reasons);
  }
}
