import 'dart:convert';

/// Operator perbandingan yang didukung pada kondisi aturan.
enum Op { lt, lte, gt, gte, eq, neq }

Op _parseOp(String symbol) {
  switch (symbol) {
    case '<':
      return Op.lt;
    case '<=':
      return Op.lte;
    case '>':
      return Op.gt;
    case '>=':
      return Op.gte;
    case '==':
      return Op.eq;
    case '!=':
      return Op.neq;
  }
  throw FormatException('Operator tidak dikenal: $symbol');
}

/// Satu kondisi: `fact <op> value`. Nilai pembanding bisa literal atau
/// fakta lain (mis. soil_moisture < moisture_threshold).
class Condition {
  const Condition({
    required this.fact,
    required this.op,
    required this.value,
    this.valueIsFact = false,
  });

  final String fact;
  final Op op;

  /// Literal (num/bool/String), atau nama fakta jika [valueIsFact] true.
  final Object value;
  final bool valueIsFact;

  factory Condition.fromJson(Map<String, dynamic> json) {
    final raw = json['value'];
    final fact = json['fact'] as String;
    final op = _parseOp(json['op'] as String);
    if (raw is Map) {
      return Condition(
        fact: fact,
        op: op,
        value: raw['fact'] as String,
        valueIsFact: true,
      );
    }
    if (raw == null) {
      throw FormatException('Kondisi pada fakta "$fact" tidak punya value');
    }
    return Condition(fact: fact, op: op, value: raw);
  }
}

/// Satu aturan IF-THEN dengan certainty factor, penjelasan, dan sumber.
class Rule {
  const Rule({
    required this.id,
    required this.topic,
    required this.conditions,
    required this.conclusionFact,
    required this.cf,
    required this.explain,
    required this.sourceType,
    required this.sourceRef,
    required this.validated,
    this.message,
  });

  final String id;
  final String topic;
  final List<Condition> conditions;
  final String conclusionFact;

  /// Certainty factor aturan, 0 < cf <= 1.
  final double cf;
  final String? message;
  final String explain;
  final String sourceType;
  final String sourceRef;

  /// Sudah divalidasi pakar atau belum.
  final bool validated;

  factory Rule.fromJson(Map<String, dynamic> json) {
    final then = json['then'] as Map<String, dynamic>;
    final source = json['source'] as Map<String, dynamic>;
    final cf = (then['cf'] as num).toDouble();
    if (cf <= 0 || cf > 1) {
      throw FormatException('CF aturan ${json['id']} harus di (0, 1], dapat $cf');
    }
    final ifs = json['if'] as List<dynamic>;
    if (ifs.isEmpty) {
      throw FormatException('Aturan ${json['id']} tidak punya kondisi');
    }
    return Rule(
      id: json['id'] as String,
      topic: json['topic'] as String,
      conditions: ifs
          .map((e) => Condition.fromJson(e as Map<String, dynamic>))
          .toList(growable: false),
      conclusionFact: then['fact'] as String,
      cf: cf,
      message: then['message'] as String?,
      explain: json['explain'] as String,
      sourceType: source['type'] as String,
      sourceRef: source['ref'] as String,
      validated: json['validated'] as bool,
    );
  }
}

/// Mem-parse isi rules.json menjadi daftar aturan.
List<Rule> parseRules(String jsonString) {
  final decoded = jsonDecode(jsonString) as Map<String, dynamic>;
  final list = decoded['rules'] as List<dynamic>;
  return list
      .map((e) => Rule.fromJson(e as Map<String, dynamic>))
      .toList(growable: false);
}
