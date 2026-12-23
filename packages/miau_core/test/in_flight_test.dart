import 'dart:async';

import 'package:miau_core/miau_core.dart';
import 'package:test/test.dart';

void main() {
  test('chamadas iguais em andamento executam uma vez', () async {
    final calls = InFlight<int>();
    final gate = Completer<int>();
    var runs = 0;
    Future<int> action() {
      runs++;
      return gate.future;
    }

    final results = [calls.run('a', action), calls.run('a', action)];
    expect(calls.length, 1);
    gate.complete(1);
    expect(await Future.wait(results), [1, 1]);
    expect(runs, 1);
    expect(calls.length, 0);
  });

  test('chaves diferentes não esperam uma pela outra', () async {
    final calls = InFlight<int>();
    final gate = Completer<int>();
    final slow = calls.run('a', () => gate.future);
    expect(await calls.run('b', () async => 2), 2);
    gate.complete(1);
    expect(await slow, 1);
  });

  test('todos recebem o erro e a próxima chamada tenta de novo', () async {
    final calls = InFlight<int>();
    final gate = Completer<int>();
    final first = calls.run('a', () => gate.future);
    final second = calls.run('a', () => gate.future);
    final failures = Future.wait([
      expectLater(first, throwsStateError),
      expectLater(second, throwsStateError),
    ]);
    gate.completeError(StateError('falhou'));
    await failures;
    expect(await calls.run('a', () async => 2), 2);
  });

  test('erro síncrono também não fica preso', () async {
    final calls = InFlight<int>();
    await expectLater(
      calls.run('a', () => throw StateError('falhou')),
      throwsStateError,
    );
    expect(calls.length, 0);
    expect(await calls.run('a', () async => 2), 2);
  });

  test('a chave já está livre quando quem chamou recebe a resposta', () async {
    final calls = InFlight<int>();
    final again = calls
        .run('a', () async => 1)
        .then((_) => calls.run('a', () async => 2));
    expect(await again, 2);
  });
}
