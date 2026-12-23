/// Regras comuns dos apps Miau: mesclagem de registros e política de cache.
///
/// Dart puro. Nada aqui lê disco, rede, relógio ou preferências.
library;

export 'src/cache_policy.dart';
export 'src/in_flight.dart';
export 'src/json_order.dart' show JsonCompare, compareInstants, compareNatural;
export 'src/merge.dart';
export 'src/merge_rules.dart';
