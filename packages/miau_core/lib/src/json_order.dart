import 'dart:convert';

/// Compara dois valores JSON. Segue o contrato de [Comparator].
typedef JsonCompare = int Function(Object? a, Object? b);

/// Ordem total para valores JSON: null, booleanos, números, textos e o resto.
///
/// Textos são comparados por unidade UTF-16, como `String.compareTo` em Dart
/// e em Kotlin.
int compareNatural(Object? a, Object? b) {
  final rank = _rank(a).compareTo(_rank(b));
  if (rank != 0) return rank;
  if (a is num && b is num) return a.compareTo(b);
  if (a is String && b is String) return a.compareTo(b);
  return canonicalJson(a).compareTo(canonicalJson(b));
}

/// Compara datas ISO 8601 pelo instante, não pelo texto.
///
/// Grave as datas com `Z` ou fuso: sem isso, o fuso do aparelho é usado.
/// O que não for data fica depois de todas as datas.
int compareInstants(Object? a, Object? b) {
  final x = a is String ? DateTime.tryParse(a) : null;
  final y = b is String ? DateTime.tryParse(b) : null;
  if (x != null && y != null) return x.compareTo(y);
  if (x != null) return -1;
  if (y != null) return 1;
  return compareNatural(a, b);
}

int _rank(Object? value) => switch (value) {
  null => 0,
  bool() => 1,
  num() => 2,
  String() => 3,
  _ => 4,
};

/// JSON com chaves ordenadas e sem diferença entre `3` e `3.0`.
String canonicalJson(Object? value) => jsonEncode(_canonical(value));

Object? _canonical(Object? value) {
  if (value is Map) {
    final keys = value.keys.cast<String>().toList()..sort();
    return {for (final key in keys) key: _canonical(value[key])};
  }
  if (value is List) return value.map(_canonical).toList();
  if (value is double &&
      value.abs() < 9007199254740992 &&
      value == value.truncateToDouble()) {
    return value.toInt();
  }
  return value;
}

/// Igualdade profunda. A ordem das chaves não importa; a das listas importa.
bool jsonEquals(Object? a, Object? b) {
  if (identical(a, b)) return true;
  if (a is Map && b is Map) {
    if (a.length != b.length) return false;
    for (final key in a.keys) {
      if (!b.containsKey(key) || !jsonEquals(a[key], b[key])) return false;
    }
    return true;
  }
  if (a is List && b is List) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (!jsonEquals(a[i], b[i])) return false;
    }
    return true;
  }
  return a == b;
}

/// Cópia profunda, para o resultado nunca compartilhar partes com a entrada.
Object? jsonCopy(Object? value) {
  if (value is Map) {
    return <String, Object?>{
      for (final entry in value.entries)
        entry.key as String: jsonCopy(entry.value),
    };
  }
  if (value is List) return <Object?>[for (final item in value) jsonCopy(item)];
  return value;
}
