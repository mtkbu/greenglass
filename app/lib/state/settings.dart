import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/models.dart';

/// Réglages persistants (SharedPreferences).
class Settings extends ChangeNotifier {
  SharedPreferences? _p;

  Thresholds thresholds = Thresholds();
  bool reduceEffects = false;
  bool disclaimerAccepted = false;
  bool cloudSync = true;
  String profileName = '';
  String profileNotes = '';
  int? birthYear;
  String cloudUrl = '';
  String cloudKey = '';
  int uploadedUntil = 0; // horodatage du dernier point envoyé au cloud
  int? manualSys;
  int? manualDia;
  int manualAt = 0;

  Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    _p = p;
    final th = p.getString('thresholds');
    if (th != null) {
      try {
        thresholds = Thresholds.fromJson(jsonDecode(th) as Map<String, dynamic>);
      } catch (_) {}
    }
    reduceEffects = p.getBool('reduceEffects') ?? false;
    disclaimerAccepted = p.getBool('disclaimer') ?? false;
    cloudSync = p.getBool('cloudSync') ?? true;
    profileName = p.getString('profileName') ?? '';
    profileNotes = p.getString('profileNotes') ?? '';
    birthYear = p.getInt('birthYear');
    cloudUrl = p.getString('cloudUrl') ?? '';
    cloudKey = p.getString('cloudKey') ?? '';
    uploadedUntil = p.getInt('uploadedUntil') ?? 0;
    manualSys = p.getInt('manualSys');
    manualDia = p.getInt('manualDia');
    manualAt = p.getInt('manualAt') ?? 0;
    notifyListeners();
  }

  Future<void> saveThresholds() async {
    await _p?.setString('thresholds', jsonEncode(thresholds.toJson()));
    notifyListeners();
  }

  Future<void> setReduceEffects(bool v) async {
    reduceEffects = v;
    await _p?.setBool('reduceEffects', v);
    notifyListeners();
  }

  Future<void> acceptDisclaimer() async {
    disclaimerAccepted = true;
    await _p?.setBool('disclaimer', true);
    notifyListeners();
  }

  Future<void> setCloudSync(bool v) async {
    cloudSync = v;
    await _p?.setBool('cloudSync', v);
    notifyListeners();
  }

  Future<void> saveProfile(String name, int? year, String notes) async {
    profileName = name;
    birthYear = year;
    profileNotes = notes;
    await _p?.setString('profileName', name);
    await _p?.setString('profileNotes', notes);
    if (year == null) {
      await _p?.remove('birthYear');
    } else {
      await _p?.setInt('birthYear', year);
    }
    notifyListeners();
  }

  Future<void> saveCloud(String url, String key) async {
    cloudUrl = url.trim();
    cloudKey = key.trim();
    await _p?.setString('cloudUrl', cloudUrl);
    await _p?.setString('cloudKey', cloudKey);
    notifyListeners();
  }

  Future<void> setUploadedUntil(int t) async {
    uploadedUntil = t;
    await _p?.setInt('uploadedUntil', t);
  }

  Future<void> saveManualBp(int? sys, int? dia) async {
    manualSys = sys;
    manualDia = dia;
    manualAt = DateTime.now().millisecondsSinceEpoch;
    if (sys == null || dia == null) {
      await _p?.remove('manualSys');
      await _p?.remove('manualDia');
      await _p?.remove('manualAt');
    } else {
      await _p?.setInt('manualSys', sys);
      await _p?.setInt('manualDia', dia);
      await _p?.setInt('manualAt', manualAt);
    }
    notifyListeners();
  }
}
