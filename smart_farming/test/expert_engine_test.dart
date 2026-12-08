import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:smart_farming/expert/inference_engine.dart';
import 'package:smart_farming/expert/rule.dart';

const _mini = '''
{
  "rules": [
    {"id": "A", "topic": "t",
     "if": [{"fact": "x", "op": "<", "value": 10}],
     "then": {"fact": "rendah", "cf": 0.8},
     "explain": "x kecil", "source": {"type": "uji", "ref": "uji"}, "validated": false},
    {"id": "B", "topic": "t",
     "if": [{"fact": "y", "op": "<", "value": 5}],
     "then": {"fact": "rendah", "cf": 0.5},
     "explain": "y kecil", "source": {"type": "uji", "ref": "uji"}, "validated": false},
    {"id": "C", "topic": "t",
     "if": [{"fact": "rendah", "op": "==", "value": true},
            {"fact": "z", "op": ">=", "value": {"fact": "batas"}}],
     "then": {"fact": "aksi", "cf": 0.9, "message": "lakukan aksi"},
     "explain": "rantai", "source": {"type": "uji", "ref": "uji"}, "validated": false}
  ]
}
''';

void main() {
  final engine = InferenceEngine(parseRules(_mini));

  test('aturan aktif bila kondisi terpenuhi', () {
    final r = engine.run({'x': 3});
    expect(r.cfOf('rendah'), closeTo(0.8, 1e-9));
    expect(r.fired.length, equals(1));
    expect(r.fired.first.rule.id, equals('A'));
  });

  test('aturan tidak aktif bila kondisi tidak terpenuhi', () {
    final r = engine.run({'x': 30});
    expect(r.conclusions.isEmpty, isTrue);
  });

  test('fakta yang tidak ada dianggap tidak diketahui', () {
    final r = engine.run({});
    expect(r.conclusions.isEmpty, isTrue);
  });

  test('CF dua aturan digabung: 0.8 + 0.5 x (1 - 0.8) = 0.9', () {
    final r = engine.run({'x': 3, 'y': 1});
    expect(r.cfOf('rendah'), closeTo(0.9, 1e-9));
    expect(r.whyFact('rendah').length, equals(2));
  });

  test('forward chaining berantai dan membawa CF', () {
    final r = engine.run({'x': 3, 'z': 7, 'batas': 5});
    // rendah = 0.8, aksi = 0.9 x min(0.8, 1.0) = 0.72
    expect(r.cfOf('aksi'), closeTo(0.72, 1e-9));
    expect(r.holds('aksi'), isTrue);
    expect(r.whyFact('aksi').first.usedFacts['z'], equals(7));
  });

  test('rantai tidak aktif bila syarat lanjutan gagal', () {
    final r = engine.run({'x': 3, 'z': 1, 'batas': 5});
    expect(r.cfOf('aksi'), equals(0.0));
  });

  test('CF di luar (0, 1] ditolak', () {
    const bad = '''
    {"rules": [{"id": "X", "topic": "t",
      "if": [{"fact": "x", "op": "<", "value": 1}],
      "then": {"fact": "k", "cf": 1.5},
      "explain": "e", "source": {"type": "uji", "ref": "uji"}, "validated": false}]}
    ''';
    expect(() => parseRules(bad), throwsFormatException);
  });

  group('basis pengetahuan rules.json', () {
    final rules = parseRules(
      File('assets/knowledge/rules.json').readAsStringSync(),
    );

    test('semua aturan terbaca dan ID unik', () {
      expect(rules.isNotEmpty, isTrue);
      final ids = rules.map((r) => r.id).toSet();
      expect(ids.length, equals(rules.length));
    });

    test('tiap aturan punya sumber dan penjelasan', () {
      for (final r in rules) {
        expect(r.sourceRef.isNotEmpty, isTrue);
        expect(r.explain.isNotEmpty, isTrue);
      }
    });

    final real = InferenceEngine(rules);

    test('tanah kering tanpa hujan -> siram sekarang', () {
      final r = real.run({
        'soil_moisture': 30.0,
        'moisture_threshold': 40.0,
        'rain': 0.0,
      });
      expect(r.holds('butuh_irigasi'), isTrue);
      expect(r.holds('siram_sekarang'), isTrue);
      expect(r.holds('tunda_irigasi'), isFalse);
    });

    test('tanah kering saat hujan -> tunda irigasi', () {
      final r = real.run({
        'soil_moisture': 30.0,
        'moisture_threshold': 40.0,
        'rain': 5.0,
      });
      expect(r.holds('tunda_irigasi'), isTrue);
      expect(r.holds('siram_sekarang'), isFalse);
    });

    test('tanpa data sensor tanah tidak ada rekomendasi irigasi', () {
      final r = real.run({'moisture_threshold': 40.0, 'rain': 0.0});
      expect(r.holds('butuh_irigasi'), isFalse);
    });

    test('suhu tinggi -> saran naungan', () {
      final r = real.run({'temperature': 36.0});
      expect(r.holds('saran_naungan'), isTrue);
    });
  });
}
