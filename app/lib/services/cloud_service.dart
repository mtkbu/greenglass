import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/models.dart';

/// Sauvegarde optionnelle dans Supabase (comptes + mesures). L'appli fonctionne sans.
class CloudService extends ChangeNotifier {
  bool ready = false;
  String? error;
  DateTime? lastSync;

  SupabaseClient? get _client => ready ? Supabase.instance.client : null;
  bool get loggedIn => _client?.auth.currentUser != null;
  String? get email => _client?.auth.currentUser?.email;

  Future<void> init(String url, String anonKey) async {
    if (ready) return;
    try {
      await Supabase.initialize(url: url.trim(), anonKey: anonKey.trim());
      ready = true;
      error = null;
    } catch (e) {
      ready = false;
      error = 'Connexion au cloud impossible : $e';
    }
    notifyListeners();
  }

  Future<String?> signIn(String email, String password) async {
    final c = _client;
    if (c == null) return 'Cloud non configuré.';
    try {
      await c.auth.signInWithPassword(email: email.trim(), password: password);
      notifyListeners();
      return null;
    } on AuthException catch (e) {
      return e.message;
    } catch (e) {
      return 'Erreur : $e';
    }
  }

  Future<String?> signUp(String email, String password) async {
    final c = _client;
    if (c == null) return 'Cloud non configuré.';
    try {
      final res = await c.auth.signUp(email: email.trim(), password: password);
      notifyListeners();
      if (res.session == null) {
        return 'Compte créé. Confirmez l’e-mail reçu (ou désactivez « Confirm email » dans Supabase), puis connectez-vous.';
      }
      return null;
    } on AuthException catch (e) {
      return e.message;
    } catch (e) {
      return 'Erreur : $e';
    }
  }

  Future<void> signOut() async {
    try {
      await _client?.auth.signOut();
    } catch (_) {}
    notifyListeners();
  }

  Future<String?> saveProfile({required String name, int? birthYear, required String notes}) async {
    final c = _client;
    final u = c?.auth.currentUser;
    if (c == null || u == null) return 'Non connecté.';
    try {
      await c.from('profiles').upsert({
        'id': u.id,
        'full_name': name,
        'birth_year': birthYear,
        'notes': notes,
      });
      return null;
    } catch (e) {
      return 'Profil non enregistré : $e';
    }
  }

  /// Envoie des points d'historique. Lève une exception en cas d'échec (l'appelant réessaiera).
  Future<int> upload(List<Sample> samples) async {
    final c = _client;
    if (c == null || c.auth.currentUser == null) return 0;
    final rows = samples
        .map((s) => {
              'ts': s.time.toUtc().toIso8601String(),
              'hr': s.hr,
              'spo2': s.spo2,
              'temp': s.temp,
              'bp_sys': s.bpSys,
              'bp_dia': s.bpDia,
              'bp_src': s.bpSrc,
              'alert': s.alert,
              'anomaly_score': s.score,
              'demo': s.demo,
            })
        .toList();
    if (rows.isEmpty) return 0;
    await c.from('measurements').insert(rows);
    lastSync = DateTime.now();
    error = null;
    notifyListeners();
    return rows.length;
  }
}
