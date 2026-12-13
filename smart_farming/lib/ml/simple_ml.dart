import 'dart:math' as math;

/// Model regresi linear sederhana: y = intercept + slope * x.
/// Dilatih dengan metode kuadrat terkecil pada deret y dengan x = 0, 1, 2, ...
class LinearModel {
  const LinearModel(this.intercept, this.slope);

  final double intercept;
  final double slope;

  double predict(double x) => intercept + slope * x;

  /// Melatih model dari [ys]. Memerlukan minimal 2 titik.
  static LinearModel fit(List<double> ys) {
    final n = ys.length;
    if (n < 2) {
      throw ArgumentError('Regresi linear memerlukan minimal 2 titik data');
    }
    final xMean = (n - 1) / 2;
    final yMean = ys.reduce((a, b) => a + b) / n;
    var num = 0.0;
    var den = 0.0;
    for (var i = 0; i < n; i++) {
      num += (i - xMean) * (ys[i] - yMean);
      den += (i - xMean) * (i - xMean);
    }
    final slope = num / den;
    return LinearModel(yMean - slope * xMean, slope);
  }
}

/// Ukuran kesalahan prediksi.
class ErrorMetrics {
  const ErrorMetrics({required this.mae, required this.rmse});

  /// Mean Absolute Error: rata-rata selisih mutlak.
  final double mae;

  /// Root Mean Squared Error: akar rata-rata kuadrat selisih.
  final double rmse;
}

ErrorMetrics errorMetrics(List<double> actual, List<double> predicted) {
  if (actual.length != predicted.length || actual.isEmpty) {
    throw ArgumentError('Panjang data aktual dan prediksi harus sama dan > 0');
  }
  var abs = 0.0;
  var sq = 0.0;
  for (var i = 0; i < actual.length; i++) {
    final e = actual[i] - predicted[i];
    abs += e.abs();
    sq += e * e;
  }
  final n = actual.length;
  return ErrorMetrics(mae: abs / n, rmse: math.sqrt(sq / n));
}

/// Hasil evaluasi: model regresi dibandingkan dengan baseline.
class ForecastEvaluation {
  const ForecastEvaluation({
    required this.trainCount,
    required this.testCount,
    required this.model,
    required this.baseline,
  });

  final int trainCount;
  final int testCount;

  /// Kesalahan regresi linear pada data uji.
  final ErrorMetrics model;

  /// Kesalahan baseline "nilai terakhir data latih" pada data uji.
  final ErrorMetrics baseline;

  bool get modelBeatsBaseline => model.rmse < baseline.rmse;
}

/// Membagi deret berdasarkan urutan waktu (bagian awal untuk latih, bagian
/// akhir untuk uji; bukan acak), melatih regresi linear pada data latih, lalu
/// memprediksi data uji. Pembandingnya baseline: semua titik uji diprediksi
/// sama dengan nilai terakhir data latih.
///
/// Mengembalikan null bila data terlalu sedikit (latih < 2 atau uji < 1).
ForecastEvaluation? evaluateForecast(
  List<double> series, {
  double trainFraction = 0.8,
}) {
  final trainCount = (series.length * trainFraction).floor();
  final testCount = series.length - trainCount;
  if (trainCount < 2 || testCount < 1) return null;

  final train = series.sublist(0, trainCount);
  final test = series.sublist(trainCount);
  final model = LinearModel.fit(train);

  final modelPred = <double>[
    for (var i = 0; i < testCount; i++) model.predict((trainCount + i).toDouble()),
  ];
  final basePred = List<double>.filled(testCount, train.last);

  return ForecastEvaluation(
    trainCount: trainCount,
    testCount: testCount,
    model: errorMetrics(test, modelPred),
    baseline: errorMetrics(test, basePred),
  );
}

/// Titik data yang dianggap menyimpang.
class Anomaly {
  const Anomaly({required this.index, required this.value, required this.z});

  final int index;
  final double value;

  /// Skor-z: jarak dari rata-rata dalam satuan simpangan baku.
  final double z;
}

/// Deteksi anomali dengan skor-z: titik dengan |z| >= [zThreshold] ditandai.
/// Ambang 3 adalah konvensi umum (asumsi data mendekati normal), bukan nilai
/// yang divalidasi untuk data kebun.
List<Anomaly> detectAnomalies(List<double> values, {double zThreshold = 3.0}) {
  if (values.length < 3) return const <Anomaly>[];
  final n = values.length;
  final mean = values.reduce((a, b) => a + b) / n;
  var sq = 0.0;
  for (final v in values) {
    sq += (v - mean) * (v - mean);
  }
  final std = math.sqrt(sq / n);
  if (std == 0) return const <Anomaly>[];

  final result = <Anomaly>[];
  for (var i = 0; i < n; i++) {
    final z = (values[i] - mean) / std;
    if (z.abs() >= zThreshold) {
      result.add(Anomaly(index: i, value: values[i], z: z));
    }
  }
  return result;
}
