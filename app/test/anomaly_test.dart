import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:sante_connectee/services/anomaly.dart';

void main() {
  test('le modèle Dart reproduit les valeurs calculées à l\'entraînement (Python)', () {
    final j = jsonDecode(File('assets/models/anomaly_model.json').readAsStringSync()) as Map<String, dynamic>;
    final model = AnomalyModel.fromJson(j);
    expect(model.selftest, isNotEmpty);
    for (final t in model.selftest) {
      final input = (t['input'] as List).map((e) => (e as num).toDouble()).toList();
      final expected = (t['mse'] as num).toDouble();
      expect(model.mse(input), closeTo(expected, 1e-5), reason: t['name'].toString());
    }
  });
}
