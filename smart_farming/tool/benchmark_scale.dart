// Benchmark waktu hitung modul murni Dart (tanpa Flutter) pada data sintetis.
//
// Jalankan dari folder smart_farming:
//   dart run tool/benchmark_scale.dart
//
// Hasil ditulis ke tool/hasil_uji_waktu.md.
//
// Yang diukur hanya panggilan fungsi inti. Pembuatan data, pembuatan JSON
// aturan, dan penulisan file TIDAK ikut dihitung.
//
// Catatan: seluruh data di sini sintetis (dibuat program), bukan data kebun
// nyata. Angka waktu sangat bergantung pada komputer yang menjalankan skrip.

import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:smart_farming/analytics/series_stats.dart';
import 'package:smart_farming/expert/inference_engine.dart';
import 'package:smart_farming/expert/rule.dart';
import 'package:smart_farming/ml/simple_ml.dart';

/// Menyimpan hasil terakhir agar panggilan tidak dibuang oleh optimizer.
Object? _sink;

/// Jumlah eksekusi terverifikasi (dipakai juga sebagai pengaman dead-code).
int _executed = 0;

const int warmupRuns = 1;
const int measuredRuns = 5;

/// Fakta sensor tetap untuk seluruh pengukuran mesin inferensi.
const Map<String, Object> sensorFacts = <String, Object>{
  'soil_moisture': 22.0,
  'moisture_threshold': 30.0,
  'temperature': 31.0,
  'humidity': 58.0,
  'light': 720.0,
};

/// Panjang rantai aturan turunan per blok (aturan berantai).
const int chainDepth = 6;

void main() {
  final startedAt = DateTime.now();
  stdout.writeln('Benchmark modul murni Dart — data sintetis');
  stdout.writeln('');

  final seriesRows = <_SeriesRow>[];
  for (final n in <int>[1000, 10000, 100000, 1000000]) {
    stdout.writeln('Deret sintetis n = $n');
    final values = syntheticSeries(n);

    final statsMs = benchmark('SeriesStats.of', () {
      _sink = SeriesStats.of(values);
      _executed++;
    });
    final forecastMs = benchmark('evaluateForecast', () {
      _sink = evaluateForecast(values);
      _executed++;
    });
    final anomalyMs = benchmark('detectAnomalies', () {
      _sink = detectAnomalies(values);
      _executed++;
    });

    seriesRows.add(_SeriesRow(n, statsMs, forecastMs, anomalyMs));
    stdout.writeln('');
  }

  final inferenceRows = <_InferenceRow>[];
  for (final ruleCount in <int>[11, 110, 1100, 11000]) {
    stdout.writeln('Mesin inferensi, $ruleCount aturan');
    final rules = buildSyntheticRules(ruleCount);

    // Satu kali jalan untuk memastikan rangkaian aturan benar-benar aktif.
    final sanity = InferenceEngine(rules).run(sensorFacts);
    final chainOk = sanity.conclusions.containsKey('chain_0_${chainDepth - 1}');
    if (!chainOk) {
      stderr.writeln(
        'PERINGATAN: rantai aturan diperkirakan tidak selesai pada '
        '$ruleCount aturan.',
      );
    }

    final engine = InferenceEngine(rules);
    final runMs = benchmark('InferenceEngine.run', () {
      _sink = engine.run(sensorFacts);
      _executed++;
    });

    inferenceRows.add(
      _InferenceRow(
        ruleCount: ruleCount,
        chainOk: chainOk,
        derivedFacts: sanity.conclusions.length,
        firedRules: sanity.fired.length,
        runMs: runMs,
      ),
    );
    stdout.writeln('');
  }

  final finishedAt = DateTime.now();
  final md = buildMarkdown(
    startedAt: startedAt,
    finishedAt: finishedAt,
    seriesRows: seriesRows,
    inferenceRows: inferenceRows,
  );
  final out = resolveOutputFile();
  out.writeAsStringSync(md);
  stdout.writeln('Hasil ditulis ke: ${out.path}');
  stdout.writeln('Eksekusi terverifikasi: $_executed (sink: ${_sink.runtimeType})');
}

// ---------------------------------------------------------------------------
// Pengukuran
// ---------------------------------------------------------------------------

/// Menjalankan [action] dan mengembalikan waktu dalam milidetik.
double _timeOnce(void Function() action) {
  final sw = Stopwatch()..start();
  action();
  sw.stop();
  return sw.elapsedMicroseconds / 1000.0;
}

/// 1 pemanasan dibuang, lalu [measuredRuns] pengukuran; hasil = median.
double benchmark(String label, void Function() action) {
  _timeOnce(action); // pemanasan, tidak dicatat
  final samples = <double>[
    for (var i = 0; i < measuredRuns; i++) _timeOnce(action),
  ];
  final med = _median(samples);
  final shown = samples.map((s) => s.toStringAsFixed(3)).join(', ');
  stdout.writeln(
    '  ${label.padRight(20)} median ${med.toStringAsFixed(3)} ms '
    '(sampel: $shown)',
  );
  return med;
}

double _median(List<double> values) {
  final sorted = List<double>.from(values)..sort();
  final n = sorted.length;
  if (n == 0) return 0.0;
  if (n.isOdd) return sorted[n ~/ 2];
  return (sorted[n ~/ 2 - 1] + sorted[n ~/ 2]) / 2.0;
}

// ---------------------------------------------------------------------------
// Data sintetis
// ---------------------------------------------------------------------------

/// Deret sintetis deterministik: tren kecil + gelombang + derau.
List<double> syntheticSeries(int n) {
  final values = List<double>.filled(n, 0.0);
  var seed = 20261214;
  for (var i = 0; i < n; i++) {
    seed = (seed * 1103515245 + 12345) & 0x7fffffff;
    final noise = (seed / 0x7fffffff - 0.5) * 0.6;
    values[i] = 24.0 + 0.0002 * i + 2.5 * math.sin(i / 180.0) + noise;
  }
  return values;
}

/// Membangun aturan sintetis lewat JSON (dibuat program), lalu mem-parse-nya
/// dengan [parseRules] seperti aturan asli.
///
/// Sekitar 30% aturan membentuk rantai turunan: fakta sensor -> chain_0 ->
/// chain_1 -> ... -> chain_5. Sisanya aturan sederhana satu/dua kondisi,
/// sebagian memicu (benar) dan sebagian tidak memicu (salah).
List<Rule> buildSyntheticRules(int count) {
  final jsonRules = <Map<String, Object?>>[];

  final targetChain = (count * 3) ~/ 10;
  var chainRules = 0;
  var block = 0;
  while (chainRules + chainDepth <= count &&
      (chainRules < targetChain || block == 0)) {
    for (var depth = 0; depth < chainDepth; depth++) {
      final fact = 'chain_${block}_$depth';
      final condition = depth == 0
          ? <String, Object?>{
              'fact': 'soil_moisture',
              'op': '<',
              'value': <String, Object?>{'fact': 'moisture_threshold'},
            }
          : <String, Object?>{
              'fact': 'chain_${block}_${depth - 1}',
              'op': '==',
              'value': true,
            };
      jsonRules.add(
        _ruleJson(
          id: 'chain_${block}_$depth',
          topic: 'irigasi',
          ifs: <Map<String, Object?>>[condition],
          fact: fact,
          cf: depth == 0 ? 0.9 : 0.85,
        ),
      );
      chainRules++;
    }
    block++;
  }

  var simple = 0;
  while (jsonRules.length < count) {
    final id = 'simple_$simple';
    final fires = simple % 3 == 0;
    final ifs = <Map<String, Object?>>[
      fires
          ? <String, Object?>{'fact': 'humidity', 'op': '>=', 'value': 0}
          : <String, Object?>{'fact': 'temperature', 'op': '>', 'value': 45},
      if (simple.isEven && fires)
        <String, Object?>{'fact': 'light', 'op': '>=', 'value': 500},
    ];
    jsonRules.add(
      _ruleJson(
        id: id,
        topic: 'pemantauan',
        ifs: ifs,
        fact: 'simple_$simple',
        cf: 0.7,
      ),
    );
    simple++;
  }

  return parseRules(jsonEncode(<String, Object?>{'rules': jsonRules}));
}

Map<String, Object?> _ruleJson({
  required String id,
  required String topic,
  required List<Map<String, Object?>> ifs,
  required String fact,
  required double cf,
}) {
  return <String, Object?>{
    'id': id,
    'topic': topic,
    'if': ifs,
    'then': <String, Object?>{'fact': fact, 'cf': cf},
    'explain': 'Aturan sintetis untuk benchmark $id.',
    'source': <String, Object?>{
      'type': 'synthetic',
      'ref': 'tool/benchmark_scale.dart',
    },
    'validated': false,
  };
}

// ---------------------------------------------------------------------------
// Laporan
// ---------------------------------------------------------------------------

class _SeriesRow {
  const _SeriesRow(this.n, this.statsMs, this.forecastMs, this.anomalyMs);

  final int n;
  final double statsMs;
  final double forecastMs;
  final double anomalyMs;
}

class _InferenceRow {
  const _InferenceRow({
    required this.ruleCount,
    required this.chainOk,
    required this.derivedFacts,
    required this.firedRules,
    required this.runMs,
  });

  final int ruleCount;
  final bool chainOk;
  final int derivedFacts;
  final int firedRules;
  final double runMs;
}

String _fmt(double ms) => ms.toStringAsFixed(3);

String _two(int v) => v.toString().padLeft(2, '0');

String _timestamp(DateTime t) =>
    '${t.year}-${_two(t.month)}-${_two(t.day)} '
    '${_two(t.hour)}:${_two(t.minute)}:${_two(t.second)}';

String buildMarkdown({
  required DateTime startedAt,
  required DateTime finishedAt,
  required List<_SeriesRow> seriesRows,
  required List<_InferenceRow> inferenceRows,
}) {
  final env = Platform.environment;
  final cpu = (env['PROCESSOR_IDENTIFIER'] ?? '').trim();
  final buffer = StringBuffer();

  buffer.writeln('# Hasil Uji Waktu — Statistik, ML Ringan, dan Mesin Pakar');
  buffer.writeln();
  buffer.writeln('Dokumen ini dibuat otomatis oleh '
      '`tool/benchmark_scale.dart`.');
  buffer.writeln();
  buffer.writeln('## Lingkungan');
  buffer.writeln();
  buffer.writeln('- Tanggal pengukuran: ${_timestamp(startedAt)} '
      '(waktu lokal), selesai ${_timestamp(finishedAt)}');
  buffer.writeln('- Durasi total skrip: '
      '${finishedAt.difference(startedAt).inMilliseconds} ms');
  buffer.writeln('- Sistem operasi: ${Platform.operatingSystem} '
      '(${Platform.operatingSystemVersion})');
  buffer.writeln('- Prosesor: ${cpu.isEmpty ? '[ISI] — nama CPU tidak '
      'tersedia lewat environment' : cpu}');
  buffer.writeln('- Prosesor logis: ${Platform.numberOfProcessors}');
  buffer.writeln('- Versi Dart: ${Platform.version}');
  buffer.writeln('- Mode eksekusi: `dart run` (JIT, bukan AOT)');
  buffer.writeln();
  buffer.writeln('## Metode');
  buffer.writeln();
  buffer.writeln('- Timer: `Stopwatch` Dart, satuan dilaporkan dalam '
      'milidetik (presisi mikrodetik).');
  buffer.writeln('- Setiap pengukuran: 1 percobaan pemanasan dibuang, '
      'lalu 5 pengulangan; angka yang dilaporkan adalah **median**.');
  buffer.writeln('- Deret sintetis dibangkitkan sekali per ukuran dan '
      'dipakai ulang, sehingga waktu pembuatan data tidak ikut dihitung.');
  buffer.writeln('- Aturan sintetis dibangun sebagai JSON oleh program lalu '
      'di-parse dengan `parseRules`, sehingga jalur pemuatan aturan sama '
      'dengan aturan asli. Waktu parse tidak ikut dihitung.');
  buffer.writeln('- Hanya fungsi `SeriesStats.of`, `evaluateForecast`, '
      '`detectAnomalies`, dan `InferenceEngine.run` yang diukur.');
  buffer.writeln();
  buffer.writeln('## (a) Deret sintetis');
  buffer.writeln();
  buffer.writeln('| Jumlah nilai | SeriesStats.of (ms) | evaluateForecast (ms) '
      '| detectAnomalies (ms) |');
  buffer.writeln('|---:|---:|---:|---:|');
  for (final row in seriesRows) {
    buffer.writeln('| ${row.n} | ${_fmt(row.statsMs)} | '
        '${_fmt(row.forecastMs)} | ${_fmt(row.anomalyMs)} |');
  }
  buffer.writeln();
  buffer.writeln('## (b) Mesin inferensi');
  buffer.writeln();
  buffer.writeln('Fakta sensor tetap: '
      '`${sensorFacts.entries.map((e) => '${e.key}=${e.value}').join(', ')}`. '
      'Sebagian aturan membentuk rantai turunan sepanjang $chainDepth langkah.');
  buffer.writeln();
  buffer.writeln('| Jumlah aturan | InferenceEngine.run (ms) | Fakta turunan '
      '| Aturan aktif | Rantai selesai |');
  buffer.writeln('|---:|---:|---:|---:|:---:|');
  for (final row in inferenceRows) {
    buffer.writeln('| ${row.ruleCount} | ${_fmt(row.runMs)} | '
        '${row.derivedFacts} | ${row.firedRules} | '
        '${row.chainOk ? 'ya' : 'tidak'} |');
  }
  buffer.writeln();
  buffer.writeln('## Catatan');
  buffer.writeln();
  buffer.writeln('- **Seluruh data di sini sintetis** (dibuat program), bukan '
      'data kebun sungguhan. Hasil ini hanya **uji metode dan skalabilitas**, '
      'bukan temuan agronomis.');
  buffer.writeln('- Angka waktu **bergantung pada komputer** yang dipakai '
      '(CPU, RAM, beban sistem, mode JIT). Jangan membandingkan angka antar '
      'mesin; bandingkan angka dari mesin yang sama.');
  buffer.writeln('- Mode JIT bisa lebih lambat pada putaran awal; karena itu '
      'pemanasan dibuang dan median 5 pengulangan dipakai.');
  buffer.writeln('- Pengukuran ukuran kecil (1.000–10.000 nilai) sangat bising '
      'karena JIT dan pengumpul sampah. Selisih di bawah ±1 ms tidak bisa '
      'ditafsirkan, sehingga baris kecil kadang tampak lebih lambat daripada '
      'baris besar. Pola yang bermakna adalah pertumbuhan pada ukuran besar.');
  buffer.writeln('- Ukuran deret 1.000.000 nilai butuh memori tambahan puluhan MB '
      'di dalam fungsi yang diukur, karena beberapa salinan daftar dibuat '
      '(data asli + bagian latih + bagian uji + daftar prediksi).');
  return buffer.toString();
}

/// Menulis hasil di samping skrip bila dijalankan dari folder smart_farming.
File resolveOutputFile() {
  final toolDir = File(
    '${Directory.current.path}${Platform.pathSeparator}tool'
    '${Platform.pathSeparator}benchmark_scale.dart',
  );
  if (toolDir.existsSync()) {
    return File(
      '${Directory.current.path}${Platform.pathSeparator}tool'
      '${Platform.pathSeparator}hasil_uji_waktu.md',
    );
  }
  return File('hasil_uji_waktu.md');
}
