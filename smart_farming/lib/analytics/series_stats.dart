/// Statistik ringkas untuk deret nilai sensor (riwayat per jam).
class SeriesStats {
  const SeriesStats({
    required this.count,
    required this.min,
    required this.max,
    required this.mean,
    required this.slope,
  });

  /// Jumlah titik data.
  final int count;
  final double min;
  final double max;
  final double mean;

  /// Kemiringan garis tren (regresi linear) per titik data.
  final double slope;

  /// Perubahan total sepanjang deret menurut garis tren.
  double get change => slope * (count - 1);

  /// 'naik', 'turun', atau 'stabil'. Perubahan di bawah 2% dari rata-rata
  /// dianggap stabil (ambang contoh, belum divalidasi).
  String get trendLabel {
    final limit = 0.02 * (mean.abs() < 1 ? 1 : mean.abs());
    if (change.abs() <= limit) return 'stabil';
    return change > 0 ? 'naik' : 'turun';
  }

  /// Menghitung statistik; null bila [values] kosong.
  static SeriesStats? of(List<double> values) {
    if (values.isEmpty) return null;
    final n = values.length;
    var min = values.first;
    var max = values.first;
    var sum = 0.0;
    for (final v in values) {
      if (v < min) min = v;
      if (v > max) max = v;
      sum += v;
    }
    final mean = sum / n;

    // Regresi linear terhadap indeks 0..n-1.
    var slope = 0.0;
    if (n > 1) {
      final xMean = (n - 1) / 2;
      var num = 0.0;
      var den = 0.0;
      for (var i = 0; i < n; i++) {
        num += (i - xMean) * (values[i] - mean);
        den += (i - xMean) * (i - xMean);
      }
      slope = num / den;
    }
    return SeriesStats(count: n, min: min, max: max, mean: mean, slope: slope);
  }
}
