import 'dart:async';

/// Une chamadas iguais que ainda estão em andamento.
///
/// Quem pede a mesma chave recebe o mesmo resultado ou o mesmo erro. Ao
/// terminar, com sucesso ou falha, a chave é liberada: isto não é um cache.
/// Use uma instância por cliente, para que fechar um não cancele o outro.
final class InFlight<T> {
  final _pending = <String, Future<T>>{};

  int get length => _pending.length;

  Future<T> run(String key, Future<T> Function() action) {
    final current = _pending[key];
    if (current != null) return current;
    final completer = Completer<T>();
    _pending[key] = completer.future;
    Future<T>.sync(action).then(
      (value) {
        _pending.remove(key);
        completer.complete(value);
      },
      onError: (Object error, StackTrace stack) {
        _pending.remove(key);
        completer.completeError(error, stack);
      },
    );
    return completer.future;
  }
}
