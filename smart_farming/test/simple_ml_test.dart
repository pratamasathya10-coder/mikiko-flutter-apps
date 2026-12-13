import 'package:flutter_test/flutter_test.dart';
import 'package:smart_farming/ml/simple_ml.dart';

void main() {
  group('regresi linear', () {
    test('menemukan garis y = 2x + 1 dengan tepat', () {
      final m = LinearModel.fit(<double>[1, 3, 5, 7, 9]);
      expect(m.slope, closeTo(2.0, 1e-9));
      expect(m.intercept, closeTo(1.0, 1e-9));
      expect(m.predict(5), closeTo(11.0, 1e-9));
    });

    test('kurang dari 2 titik ditolak', () {
      expect(() => LinearModel.fit(<double>[1]), throwsArgumentError);
    });
  });

  group('ukuran kesalahan', () {
    test('MAE dan RMSE dihitung benar', () {
      final e = errorMetrics(<double>[1, 2, 3], <double>[1, 2, 5]);
      expect(e.mae, closeTo(2 / 3, 1e-9));
      expect(e.rmse, closeTo(1.1547005383792515, 1e-9));
    });

    test('panjang tidak sama ditolak', () {
      expect(
        () => errorMetrics(<double>[1, 2], <double>[1]),
        throwsArgumentError,
      );
    });
  });

  group('evaluasi prakiraan', () {
    test('deret naik teratur: regresi mengalahkan baseline', () {
      final s = List<double>.generate(20, (i) => 10 + 2.0 * i);
      final ev = evaluateForecast(s)!;
      expect(ev.trainCount, equals(16));
      expect(ev.testCount, equals(4));
      expect(ev.model.rmse, closeTo(0.0, 1e-9));
      expect(ev.baseline.rmse > 1, isTrue);
      expect(ev.modelBeatsBaseline, isTrue);
    });

    test('deret datar: kedua kesalahan nol', () {
      final ev = evaluateForecast(List<double>.filled(10, 5))!;
      expect(ev.model.mae, closeTo(0.0, 1e-9));
      expect(ev.baseline.mae, closeTo(0.0, 1e-9));
    });

    test('data terlalu sedikit menghasilkan null', () {
      expect(evaluateForecast(<double>[1, 2]) == null, isTrue);
    });
  });

  group('deteksi anomali skor-z', () {
    test('menandai satu nilai yang menyimpang jauh', () {
      final values = <double>[
        for (var i = 0; i < 30; i++) 10 + (i % 3) * 0.1,
        100,
      ];
      final found = detectAnomalies(values);
      expect(found.length, equals(1));
      expect(found.first.index, equals(30));
      expect(found.first.value, equals(100.0));
    });

    test('deret datar tidak menghasilkan anomali', () {
      expect(detectAnomalies(List<double>.filled(10, 5)).isEmpty, isTrue);
    });

    test('data terlalu sedikit tidak menghasilkan anomali', () {
      expect(detectAnomalies(<double>[1, 100]).isEmpty, isTrue);
    });
  });
}
