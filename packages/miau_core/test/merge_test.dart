import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:miau_core/miau_core.dart';
import 'package:test/test.dart';

typedef Json = Map<String, Object?>;

JsonCompare _byField(String field) =>
    (a, b) => compareNatural((a as Json)[field], (b as Json)[field]);

MergeRule _rule(Object? source) {
  if (source == null) return const ValueRule();
  final json = source as Json;
  Absence absence(Object? name, Absence fallback) =>
      name == null ? fallback : Absence.values.byName(name as String);
  return switch (json['type']) {
    'value' => const ValueRule(),
    'min' => MinRule(
      compare: switch (json['compare'] ?? 'natural') {
        'natural' => compareNatural,
        'instant' => compareInstants,
        final other => throw FormatException('compare: $other'),
      },
    ),
    'set' => SetRule(sort: json['sorted'] == true ? compareNatural : null),
    'list' => ListRule(
      keyOf: fieldsKey((json['key'] as List).cast<String>()),
      item: _rule(json['item']),
      sort: json['sortBy'] == null ? null : _byField(json['sortBy'] as String),
      absence: absence(json['absence'], Absence.delete),
    ),
    'map' => MapRule(
      value: _rule(json['value']),
      absence: absence(json['absence'], Absence.delete),
    ),
    'record' => RecordRule(
      fields: {
        for (final field in (json['fields'] as Json? ?? {}).entries)
          field.key: _rule(field.value),
      },
      groups: [
        for (final group in json['groups'] as List? ?? [])
          (group as List).cast<String>().toSet(),
      ],
      absence: absence(json['absence'], Absence.keep),
      absenceFor: {
        for (final field in (json['absenceFor'] as Json? ?? {}).entries)
          field.key: absence(field.value, Absence.keep),
      },
    ),
    final other => throw FormatException('type: $other'),
  };
}

Map<String, Json>? _records(Object? value) => (value as Json?)?.cast();

MergeResult<Object?> _run(Json test, RecordRule rule) {
  final choice = test['choose'] == null
      ? null
      : MergeSide.values.byName(test['choose'] as String);
  if (test['operation'] == 'record') {
    return mergeRecord(
      base: test['base'] as Json?,
      local: test['local'] as Json?,
      remote: test['remote'] as Json?,
      lastSent: test['lastSent'] as Json?,
      rule: rule,
      onConflict: (_) => choice,
    );
  }
  return mergeRecords(
    base: _records(test['base']),
    local: _records(test['local'])!,
    remote: _records(test['remote'])!,
    lastSent: _records(test['lastSent']),
    absence: Absence.values.byName(test['absence'] as String? ?? 'delete'),
    rule: rule,
    onConflict: (_) => choice,
  );
}

List<Object?> _conflicts(MergeResult<Object?> result) => [
  for (final conflict in result.conflicts)
    {
      'path': conflict.path,
      'fields': conflict.fields,
      'kind': conflict.kind.name,
    },
];

/// Mesmo conteúdo com as chaves dos mapas na ordem inversa.
Object? _reversedKeys(Object? value) => switch (value) {
  Map() => <String, Object?>{
    for (final key in value.keys.toList().reversed)
      key as String: _reversedKeys(value[key]),
  },
  List() => value.map(_reversedKeys).toList(),
  _ => value,
};

void main() {
  final file =
      jsonDecode(File('test_vectors/merge.json').readAsStringSync()) as Json;
  final rules = {
    for (final rule in (file['rules'] as Json).entries)
      rule.key: _rule(rule.value) as RecordRule,
  };
  final cases = (file['cases'] as List).cast<Json>();

  test('esquema conhecido', () => expect(file['schema'], 1));

  group('casos compartilhados:', () {
    for (final source in cases) {
      test(source['name'], () {
        final before = jsonEncode(source);
        final rule = rules[source['rule']]!;
        final expected = source['expect'] as Json;
        final result = _run(source, rule);
        expect(result.value, expected['value']);
        expect(_conflicts(result), expected['conflicts']);
        expect(jsonEncode(source), before, reason: 'entrada alterada');

        final other = _run(_reversedKeys(source) as Json, rule);
        expect(other.value, result.value, reason: 'depende da ordem do mapa');
        expect(_conflicts(other), _conflicts(result));
      });
    }
  });

  test('o resultado e os conflitos não compartilham partes com a entrada', () {
    final local = <String, Object?>{
      'same': <String, Object?>{'n': 1},
      'note': <String, Object?>{'n': 2},
    };
    final result = mergeRecord(
      base: null,
      local: local,
      remote: {
        'note': <String, Object?>{'n': 3},
      },
      rule: const RecordRule(),
    );
    (result.value!['same'] as Json)['n'] = 9;
    (result.conflicts.single.local as Json)['n'] = 9;
    expect(local, {
      'same': {'n': 1},
      'note': {'n': 2},
    });
  });

  test('o app decide cada conflito com os valores dos dois lados', () {
    final result = mergeRecord(
      base: {'a': 1, 'b': 1, 'c': 1},
      local: {'a': 2, 'b': 5, 'c': 2},
      remote: {'a': 3, 'b': 4, 'c': 3},
      rule: const RecordRule(),
      onConflict: (conflict) => conflict.fields.single == 'c'
          ? null
          : (conflict.local as int) > (conflict.remote as int)
          ? MergeSide.local
          : MergeSide.remote,
    );
    expect(result.value, {'a': 3, 'b': 5, 'c': 2});
    expect(result.conflicts.single.fields, ['c']);
    expect(result.conflicts.single.base, 1);
  });

  test('tipo inesperado vira comparação do valor inteiro', () {
    final result = mergeRecord(
      base: {
        'tags': ['a'],
      },
      local: {
        'tags': ['a', 'b'],
      },
      remote: {'tags': 'a'},
      rule: const RecordRule(fields: {'tags': SetRule()}),
    );
    expect(result.conflicts.single.fields, ['tags']);
  });

  test('recusa campo em dois grupos ou com regra e grupo', () {
    for (final rule in const [
      RecordRule(
        groups: [
          {'a', 'b'},
          {'b', 'c'},
        ],
      ),
      RecordRule(
        fields: {'a': SetRule()},
        groups: [
          {'a', 'b'},
        ],
      ),
    ]) {
      expect(
        () => mergeRecord(base: null, local: {}, remote: {}, rule: rule),
        throwsArgumentError,
      );
    }
  });

  test('propriedades com registros gerados', () {
    final random = Random(7);
    final rule = rules['work']!;
    List<int> numbers() => [
      for (var n = 1; n <= 3; n++)
        if (random.nextBool()) n,
    ];
    Json record() {
      final watched = numbers();
      return {
        'rating': random.nextInt(3),
        'watched': watched,
        'progress': watched.length,
        'favoriteEpisodes': numbers(),
        if (random.nextBool()) 'reminder': random.nextInt(2),
        'episodeRatings': {for (final n in numbers()) '$n': random.nextInt(2)},
        'history': [
          for (final n in numbers()) {'at': '$n', 'label': 'x'},
        ],
      };
    }

    Map<String, Json> library() => {
      for (final id in ['a', 'b', 'c'])
        if (random.nextInt(4) > 0) id: record(),
    };

    for (var i = 0; i < 3000; i++) {
      final base = library(), local = library(), remote = library();
      MergeResult<Map<String, Json>> merge(
        Map<String, Json> l,
        Map<String, Json> r, {
        Map<String, Json>? sent,
        MergeSide? choice,
      }) => mergeRecords(
        base: base,
        local: l,
        remote: r,
        lastSent: sent,
        rule: rule,
        onConflict: (_) => choice,
      );

      expect(merge(local, base).value, local);
      expect(merge(base, remote).value, remote);
      expect(merge(local, local).value, local);
      expect(merge(local, remote, sent: remote).value, local);
      expect(merge(local, remote, sent: remote).hasConflicts, isFalse);

      final ours = merge(local, remote), theirs = merge(remote, local);
      expect(
        [for (final c in ours.conflicts) '${c.path}${c.fields}'],
        [for (final c in theirs.conflicts) '${c.path}${c.fields}'],
      );
      // Decididos os conflitos, os dois aparelhos chegam ao mesmo resultado.
      final resolved = merge(local, remote, choice: MergeSide.local);
      expect(resolved.hasConflicts, isFalse);
      expect(
        merge(remote, local, choice: MergeSide.remote).value,
        resolved.value,
      );
      for (final row in resolved.value.values) {
        expect((row['watched'] as List).length, row['progress']);
      }
    }
  });
}
