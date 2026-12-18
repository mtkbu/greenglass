import 'dart:convert';
import 'dart:io';
import 'package:path_provider/path_provider.dart';
import '../models/models.dart';
import '../util.dart';

/// Historique local : un fichier texte (une ligne JSON par point, moyenne sur ~10 s).
class HistoryStore {
  File? _file;
  final List<Sample> _buffer = [];
  Future<void> _chain = Future<void>.value();

  static const int keepDays = 60;

  bool get ready => _file != null;

  Future<void> init() async {
    final dir = await getApplicationDocumentsDirectory();
    final f = File('${dir.path}/history.jsonl');
    if (!await f.exists()) await f.create(recursive: true);
    _file = f;
    await _prune();
  }

  void add(Sample s) {
    _buffer.add(s);
    if (_buffer.length >= 6) {
      flush();
    }
  }

  Future<void> flush() {
    final f = _file;
    if (f == null || _buffer.isEmpty) return _chain;
    final lines = _buffer.map((s) => jsonEncode(s.toJson())).join('\n') + '\n';
    _buffer.clear();
    _chain = _chain.then((_) async {
      try {
        await f.writeAsString(lines, mode: FileMode.append, flush: true);
      } catch (_) {}
    });
    return _chain;
  }

  Future<List<Sample>> loadAll() async {
    await flush();
    await _chain;
    final f = _file;
    if (f == null) return [];
    final out = <Sample>[];
    try {
      final lines = await f.readAsLines();
      for (final l in lines) {
        if (l.trim().isEmpty) continue;
        try {
          out.add(Sample.fromJson(jsonDecode(l) as Map<String, dynamic>));
        } catch (_) {}
      }
    } catch (_) {}
    return out;
  }

  Future<List<Sample>> loadDay(DateTime day) async {
    final all = await loadAll();
    return all.where((s) => sameDay(s.time, day)).toList();
  }

  /// Points plus récents que [sinceMs] (pour la synchronisation cloud).
  Future<List<Sample>> loadSince(int sinceMs, {int limit = 500}) async {
    final all = await loadAll();
    final r = all.where((s) => s.t > sinceMs).toList();
    return r.length > limit ? r.sublist(0, limit) : r;
  }

  Future<void> clear() async {
    _buffer.clear();
    await _chain;
    final f = _file;
    if (f != null) await f.writeAsString('');
  }

  Future<void> _prune() async {
    final f = _file;
    if (f == null) return;
    final cutoff = DateTime.now().subtract(const Duration(days: keepDays)).millisecondsSinceEpoch;
    final all = await loadAll();
    final kept = all.where((s) => s.t >= cutoff).toList();
    if (kept.length != all.length) {
      final body = kept.map((s) => jsonEncode(s.toJson())).join('\n');
      await f.writeAsString(kept.isEmpty ? '' : '$body\n');
    }
  }

  /// Écrit un CSV dans le dossier temporaire et renvoie son chemin (pour le partage).
  Future<String> exportCsv() async {
    final all = await loadAll();
    final dir = await getTemporaryDirectory();
    final out = File('${dir.path}/greenglass_historique.csv');
    final sb = StringBuffer('date_heure,fc_bpm,spo2_pct,temp_cutanee_c,tension_sys,tension_dia,tension_source,alerte,score_ia,demo\n');
    for (final s in all) {
      final d = s.time;
      sb.writeln('${d.year}-${two(d.month)}-${two(d.day)} ${fmtTimeSec(d)},'
          '${s.hr ?? ''},${s.spo2 ?? ''},${s.temp?.toStringAsFixed(1) ?? ''},'
          '${s.bpSys ?? ''},${s.bpDia ?? ''},${s.bpSrc},${s.alert},'
          '${s.score?.toStringAsFixed(2) ?? ''},${s.demo ? 'oui' : 'non'}');
    }
    await out.writeAsString(sb.toString());
    return out.path;
  }
}
