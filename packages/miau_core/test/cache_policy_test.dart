import 'dart:convert';
import 'dart:io';

import 'package:miau_core/miau_core.dart';
import 'package:test/test.dart';

typedef Json = Map<String, Object?>;

void main() {
  final file =
      jsonDecode(File('test_vectors/cache.json').readAsStringSync()) as Json;
  List<Json> cases(String name) => (file[name] as List).cast<Json>();

  test('esquema conhecido', () => expect(file['schema'], 1));

  group('descarte:', () {
    for (final source in cases('evictions')) {
      test(source['name'], () {
        final items = [
          for (final item in (source['items'] as List).cast<Json>())
            CacheItem(
              key: item['key'] as String,
              bytes: item['bytes'] as int,
              lastUsed: item['lastUsed'] as int,
            ),
        ];
        for (final order in [items, items.reversed]) {
          expect(
            selectEvictions(
              order,
              maxBytes: source['maxBytes'] as int,
              targetBytes: source['targetBytes'] as int?,
              protect: (source['protect'] as List? ?? [])
                  .cast<String>()
                  .toSet(),
            ),
            source['expect'],
          );
        }
      });
    }

    test('recusa limites inválidos', () {
      expect(() => selectEvictions([], maxBytes: -1), throwsRangeError);
      expect(
        () => selectEvictions([], maxBytes: 1, targetBytes: 2),
        throwsRangeError,
      );
    });
  });

  group('resposta:', () {
    for (final source in cases('responses')) {
      test(source['name'], () {
        expect(
          classifyResponse(
            source['status'] as int?,
            quotaInBody: source['quotaInBody'] == true,
            notFoundInBody: source['notFoundInBody'] == true,
            invalidBody: source['invalidBody'] == true,
          ).name,
          source['expect'],
        );
      });
    }

    test('todas as classificações têm caso', () {
      expect(
        cases('outcomes').map((row) => row['outcome']),
        ResponseOutcome.values.map((outcome) => outcome.name),
      );
    });

    for (final source in cases('outcomes')) {
      test('propriedades de ${source['outcome']}', () {
        final outcome = ResponseOutcome.values.byName(
          source['outcome'] as String,
        );
        expect(outcome.countsAsFailure, source['countsAsFailure']);
        expect(outcome.resetsFailures, source['resetsFailures']);
        expect(outcome.canUseStale, source['canUseStale']);
        expect(
          cacheTtl(outcome, success: const Duration(days: 7))?.inMilliseconds,
          source['ttlMs'],
        );
      });
    }
  });

  group('validade:', () {
    for (final source in cases('freshness')) {
      test(source['name'], () {
        expect(
          isFresh(
            storedAt: source['storedAt'] as int,
            now: source['now'] as int,
            ttl: Duration(milliseconds: source['ttlMs'] as int),
          ),
          source['expect'],
        );
      });
    }
  });
}
