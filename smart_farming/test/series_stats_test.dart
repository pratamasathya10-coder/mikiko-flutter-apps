import 'package:flutter_test/flutter_test.dart';
import 'package:smart_farming/analytics/series_stats.dart';

void main() {
  test('deret kosong menghasilkan null', () {
    expect(SeriesStats.of(<double>[]) == null, isTrue);
  });

  test('min, maks, rata-rata dihitung benar', () {
    final s = SeriesStats.of(<double>[10, 20, 30, 40])!;
    expect(s.count, equals(4));
    expect(s.min, equals(10.0));
    expect(s.max, equals(40.0));
    expect(s.mean, closeTo(25.0, 1e-9));
  });

  test('deret naik teratur: kemiringan 10 per titik, tren naik', () {
    final s = SeriesStats.of(<double>[10, 20, 30, 40])!;
    expect(s.slope, closeTo(10.0, 1e-9));
    expect(s.trendLabel, equals('naik'));
  });

  test('deret turun teratur: tren turun', () {
    final s = SeriesStats.of(<double>[40, 30, 20, 10])!;
    expect(s.trendLabel, equals('turun'));
  });

  test('deret datar: tren stabil', () {
    final s = SeriesStats.of(<double>[50, 50, 50])!;
    expect(s.slope, closeTo(0.0, 1e-9));
    expect(s.trendLabel, equals('stabil'));
  });

  test('satu titik: tidak error dan stabil', () {
    final s = SeriesStats.of(<double>[7])!;
    expect(s.trendLabel, equals('stabil'));
  });
}
