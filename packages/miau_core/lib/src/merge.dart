import 'json_order.dart';
import 'merge_rules.dart';

enum MergeSide { local, remote }

enum ConflictKind {
  /// Os dois lados mudaram, de formas diferentes.
  bothChanged,

  /// Apagado neste aparelho e alterado no outro lado.
  deletedLocally,

  /// Alterado neste aparelho e apagado no outro lado.
  deletedRemotely,
}

/// Uma decisão que as regras não podem tomar sozinhas.
final class MergeConflict {
  const MergeConflict._(
    this.path,
    this.fields,
    this.kind,
    this.base,
    this.local,
    this.remote,
  );

  /// Caminho até o registro ou mapa. Vazio na raiz de [mergeRecord]; em
  /// [mergeRecords], começa pelo id.
  final List<String> path;

  /// Campos em conflito: um, ou todos os de um grupo em ordem alfabética.
  /// Vazio quando o conflito é o registro inteiro (exclusão e edição).
  final List<String> fields;
  final ConflictKind kind;

  /// Valores de cada lado, em cópia; `null` se ausente. Em um grupo, são mapas
  /// com os campos dele.
  final Object? base, local, remote;

  @override
  String toString() =>
      'MergeConflict(${[...path, fields.join('+')].join('/')}, ${kind.name})';
}

final class MergeResult<T> {
  const MergeResult._(this.value, this.conflicts);

  /// Resultado independente das entradas. Onde há conflito, traz o valor local
  /// apenas como rascunho: não grave nem envie enquanto [hasConflicts].
  final T value;

  /// Conflitos sem decisão, ordenados por caminho e campos.
  final List<MergeConflict> conflicts;
  bool get hasConflicts => conflicts.isNotEmpty;
}

/// Decide um conflito, ou devolve `null` para deixá-lo em aberto.
typedef ConflictResolver = MergeSide? Function(MergeConflict conflict);

/// Mescla um registro. `null` significa que ele não existe naquele lado.
///
/// Sem [base], o que existe só de um lado é mantido e o que difere é conflito.
///
/// [lastSent] é o registro completo que este aparelho tinha ao fazer o último
/// envio sem confirmação, e não o resultado mesclado que foi enviado. O que o
/// remoto tem igual a ele é tratado como envio nosso, e o valor local atual
/// vence. Descarte-o ao confirmar uma base.
MergeResult<Map<String, Object?>?> mergeRecord({
  required Map<String, Object?>? base,
  required Map<String, Object?>? local,
  required Map<String, Object?>? remote,
  required RecordRule rule,
  Map<String, Object?>? lastSent,
  ConflictResolver? onConflict,
}) {
  final (value, conflicts) = _merge(
    rule,
    base ?? _absent,
    local ?? _absent,
    remote ?? _absent,
    lastSent ?? _unknown,
    onConflict,
  );
  return MergeResult._(value as Map<String, Object?>?, conflicts);
}

/// Mescla uma coleção de registros por id, com as regras de [mergeRecord].
///
/// [absence] diz o que significa um registro da base não estar em um lado.
/// [lastSent] precisa ser a coleção completa que havia aqui no último envio.
MergeResult<Map<String, Map<String, Object?>>> mergeRecords({
  required Map<String, Map<String, Object?>>? base,
  required Map<String, Map<String, Object?>> local,
  required Map<String, Map<String, Object?>> remote,
  required RecordRule rule,
  Absence absence = Absence.delete,
  Map<String, Map<String, Object?>>? lastSent,
  ConflictResolver? onConflict,
}) {
  final (value, conflicts) = _merge(
    MapRule(value: rule, absence: absence),
    base ?? _absent,
    local,
    remote,
    lastSent ?? _unknown,
    onConflict,
  );
  return MergeResult._({
    for (final entry in (value as Map<String, Object?>).entries)
      entry.key: entry.value as Map<String, Object?>,
  }, conflicts);
}

enum _Marker { absent, unknown }

const _absent = _Marker.absent;

/// Último envio desconhecido: nunca é igual a valor algum.
const _unknown = _Marker.unknown;

(Object?, List<MergeConflict>) _merge(
  MergeRule rule,
  Object base,
  Object local,
  Object remote,
  Object lastSent,
  ConflictResolver? onConflict,
) {
  _validate(rule);
  final merger = _Merger(onConflict);
  final value = merger.node(
    rule,
    base,
    _fill(rule, local, base),
    _fill(rule, remote, base),
    _fill(rule, lastSent, base),
    const [],
  );
  merger.conflicts.sort(_compareConflicts);
  return (_export(value), List.unmodifiable(merger.conflicts));
}

Object? _export(Object? value) => value == _absent ? null : jsonCopy(value);

int _compareConflicts(MergeConflict a, MergeConflict b) {
  final path = _compareTexts(a.path, b.path);
  return path != 0 ? path : _compareTexts(a.fields, b.fields);
}

int _compareTexts(List<String> a, List<String> b) {
  for (var i = 0; i < a.length && i < b.length; i++) {
    final order = a[i].compareTo(b[i]);
    if (order != 0) return order;
  }
  return a.length.compareTo(b.length);
}

void _validate(MergeRule rule) {
  switch (rule) {
    case RecordRule():
      final seen = <String>{};
      for (final field in rule.groups.expand((group) => group)) {
        if (!seen.add(field) || rule.fields.containsKey(field)) {
          throw ArgumentError.value(
            field,
            'groups',
            'O campo já está em outro grupo ou tem regra própria',
          );
        }
      }
      rule.fields.values.forEach(_validate);
    case ListRule():
      _validate(rule.item);
    case MapRule():
      _validate(rule.value);
    case ValueRule() || MinRule() || SetRule():
  }
}

/// Completa [side] com o que a base tem e a ausência não apaga. Depois disso,
/// ausência sempre significa remoção.
Object? _fill(MergeRule rule, Object? side, Object? base) {
  if (jsonEquals(side, base)) return side;
  switch (rule) {
    case RecordRule() when side is Map && base is Map:
      return _fillMap(
        side,
        base,
        (key) => rule.fields[key] ?? const ValueRule(),
        (key) => rule.absenceFor[key] ?? rule.absence,
      );
    case MapRule() when side is Map && base is Map:
      return _fillMap(side, base, (_) => rule.value, (_) => rule.absence);
    case ListRule() when side is List && base is List:
      final items = _index(side, rule.keyOf);
      final old = _index(base, rule.keyOf);
      return [
        for (final MapEntry(:key, :value) in items.entries)
          old.containsKey(key) ? _fill(rule.item, value, old[key]) : value,
        if (rule.absence == Absence.keep)
          for (final MapEntry(:key, :value) in old.entries)
            if (!items.containsKey(key)) value,
      ];
    default:
      return side;
  }
}

Map<Object?, Object?> _fillMap(
  Map<Object?, Object?> side,
  Map<Object?, Object?> base,
  MergeRule Function(Object? key) ruleOf,
  Absence Function(Object? key) absenceOf,
) => {
  for (final MapEntry(:key, :value) in side.entries)
    key: base.containsKey(key) ? _fill(ruleOf(key), value, base[key]) : value,
  for (final MapEntry(:key, :value) in base.entries)
    if (!side.containsKey(key) && absenceOf(key) == Absence.keep) key: value,
};

/// A enésima ocorrência de uma chave é um item próprio, para nada se perder.
typedef _ItemKey = (String key, int occurrence);

Map<_ItemKey, Object?> _index(
  List<Object?> items,
  String Function(Object? item) keyOf, {
  bool unique = false,
}) {
  final counts = <String, int>{};
  final result = <_ItemKey, Object?>{};
  for (final item in items) {
    final key = keyOf(item);
    final occurrence = counts.update(key, (n) => n + 1, ifAbsent: () => 0);
    if (unique && occurrence > 0) continue;
    result[(key, occurrence)] = item;
  }
  return result;
}

class _Merger {
  _Merger(this.onConflict);
  final ConflictResolver? onConflict;
  final conflicts = <MergeConflict>[];

  Object? node(
    MergeRule rule,
    Object? base,
    Object? local,
    Object? remote,
    Object? sent,
    List<String> path,
  ) {
    if (jsonEquals(local, remote)) return local;
    switch (rule) {
      case MinRule():
        return _min(rule, base, local, remote, sent);
      case RecordRule() when local is Map && remote is Map:
        return _record(rule, base, local, remote, sent, path);
      case MapRule() when _isMap(local) && _isMap(remote):
        return _map(rule, base, local, remote, sent, path);
      case SetRule() when _isList(local) && _isList(remote):
        return _list(
          (items) => _index(items, canonicalJson, unique: true),
          const ValueRule(),
          rule.sort,
          base,
          local,
          remote,
          sent,
          path,
        );
      case ListRule() when _isList(local) && _isList(remote):
        return _list(
          (items) => _index(items, rule.keyOf),
          rule.item,
          rule.sort,
          base,
          local,
          remote,
          sent,
          path,
        );
      default:
    }
    final side = _unchangedSide(base, local, remote, sent);
    if (side != null) return side == MergeSide.local ? local : remote;
    return rule is RecordRule || path.isEmpty
        ? _conflict(path, const [], base, local, remote)
        : _conflict(
            path.sublist(0, path.length - 1),
            [path.last],
            base,
            local,
            remote,
          );
  }

  /// Lado que vence quando só um deles mudou; `null` se os dois mudaram.
  /// O último envio vem antes da base: quem desfez uma edição já enviada tem
  /// o valor local igual ao da base, e mesmo assim ele é o mais novo.
  MergeSide? _unchangedSide(
    Object? base,
    Object? local,
    Object? remote,
    Object? sent,
  ) {
    if (jsonEquals(remote, sent)) return MergeSide.local;
    if (jsonEquals(local, base)) return MergeSide.remote;
    if (jsonEquals(remote, base)) return MergeSide.local;
    return null;
  }

  Object? _min(
    MinRule rule,
    Object? base,
    Object? local,
    Object? remote,
    Object? sent,
  ) {
    bool missing(Object? value) => value == null || value == _absent;
    if (!missing(local) && !missing(remote)) {
      final order = rule.compare(local, remote);
      if (order != 0) return order < 0 ? local : remote;
      return compareNatural(local, remote) <= 0 ? local : remote;
    }
    final side = _unchangedSide(base, local, remote, sent);
    if (side != null) return side == MergeSide.local ? local : remote;
    return missing(local) ? remote : local;
  }

  Object? _record(
    RecordRule rule,
    Object? base,
    Map<Object?, Object?> local,
    Map<Object?, Object?> remote,
    Object? sent,
    List<String> path,
  ) {
    final old = base is Map ? base : const <Object?, Object?>{};
    final result = <Object?, Object?>{};
    final grouped = <String>{};
    for (final group in rule.groups) {
      grouped.addAll(group);
      final fields = group.toList()..sort();
      Map<String, Object?> pick(Map<Object?, Object?> from) => {
        for (final field in fields)
          if (from.containsKey(field)) field: from[field],
      };
      final b = pick(old), l = pick(local), r = pick(remote);
      final s = _sentMap(sent);
      var chosen = l;
      if (!jsonEquals(l, r)) {
        final side = _unchangedSide(b, l, r, s == null ? _unknown : pick(s));
        chosen = side == null
            ? _conflict(path, fields, b, l, r) as Map<String, Object?>
            : side == MergeSide.local
            ? l
            : r;
      }
      result.addAll(chosen);
    }
    for (final key in {...local.keys, ...remote.keys}) {
      if (grouped.contains(key)) continue;
      final value = _child(
        rule.fields[key] ?? const ValueRule(),
        key,
        old,
        local,
        remote,
        _sentMap(sent),
        [...path, key as String],
      );
      if (value != _absent) result[key] = value;
    }
    return result;
  }

  Object? _map(
    MapRule rule,
    Object? base,
    Object? local,
    Object? remote,
    Object? sent,
    List<String> path,
  ) {
    final l = _mapOf(local), r = _mapOf(remote);
    final result = <Object?, Object?>{};
    for (final key in {...l.keys, ...r.keys}) {
      final value = _child(
        rule.value,
        key,
        _mapOf(base),
        l,
        r,
        _sentMap(sent),
        [...path, key as String],
      );
      if (value != _absent) result[key] = value;
    }
    return _emptyAs(result, result.isEmpty, l.isEmpty, local, remote);
  }

  Object? _list(
    Map<_ItemKey, Object?> Function(List<Object?> items) index,
    MergeRule itemRule,
    JsonCompare? sort,
    Object? base,
    Object? local,
    Object? remote,
    Object? sent,
    List<String> path,
  ) {
    Map<_ItemKey, Object?> read(Object? value) =>
        index(value is List ? value : const []);
    final b = read(base), l = read(local), r = read(remote);
    final s = sent is List || sent == _absent ? read(sent) : null;
    final localFirst = _keepsLocalOrder(b, l, r, s);
    final merged = <_ItemKey, Object?>{};
    for (final key in {
      ...(localFirst ? l : r).keys,
      ...(localFirst ? r : l).keys,
    }) {
      final (name, occurrence) = key;
      final value = _child(itemRule, key, b, l, r, s, [
        ...path,
        occurrence == 0 ? name : '$name#$occurrence',
      ]);
      if (value != _absent) merged[key] = value;
    }
    final items = merged.values.toList();
    if (sort != null &&
        !_sameOrder(merged.keys, l.keys) &&
        !_sameOrder(merged.keys, r.keys)) {
      final positions = List.generate(items.length, (i) => i)
        ..sort((x, y) {
          final order = sort(items[x], items[y]);
          return order != 0 ? order : x.compareTo(y);
        });
      return [for (final i in positions) items[i]];
    }
    return _emptyAs(items, items.isEmpty, l.isEmpty, local, remote);
  }

  /// A ordem vem do lado que mexeu nela. Se os dois mexeram, fica a local:
  /// ordem diferente não é conflito.
  bool _keepsLocalOrder(
    Map<_ItemKey, Object?> base,
    Map<_ItemKey, Object?> local,
    Map<_ItemKey, Object?> remote,
    Map<_ItemKey, Object?>? sent,
  ) {
    if (sent != null && _sameOrder(remote.keys, sent.keys)) return true;
    if (_sameOrder(remote.keys, base.keys)) return true;
    if (_sameOrder(local.keys, base.keys)) return false;
    return !_sameOrder(
      local.keys.where(base.containsKey),
      base.keys.where(local.containsKey),
    );
  }

  Object? _child<K>(
    MergeRule rule,
    K key,
    Map<K, Object?> base,
    Map<K, Object?> local,
    Map<K, Object?> remote,
    Map<K, Object?>? sent,
    List<String> path,
  ) {
    Object? at(Map<K, Object?> map) =>
        map.containsKey(key) ? map[key] : _absent;
    return node(
      rule,
      at(base),
      at(local),
      at(remote),
      sent == null ? _unknown : at(sent),
      path,
    );
  }

  Object? _conflict(
    List<String> path,
    List<String> fields,
    Object? base,
    Object? local,
    Object? remote,
  ) {
    final conflict = MergeConflict._(
      List.unmodifiable(path),
      List.unmodifiable(fields),
      local == _absent
          ? ConflictKind.deletedLocally
          : remote == _absent
          ? ConflictKind.deletedRemotely
          : ConflictKind.bothChanged,
      _export(base),
      _export(local),
      _export(remote),
    );
    final side = onConflict?.call(conflict);
    if (side == null) conflicts.add(conflict);
    return side == MergeSide.remote ? remote : local;
  }
}

bool _isMap(Object? value) => value is Map || value == _absent;
bool _isList(Object? value) => value is List || value == _absent;
Map<Object?, Object?> _mapOf(Object? value) => value is Map ? value : const {};
Map<Object?, Object?>? _sentMap(Object? sent) =>
    sent is Map || sent == _absent ? _mapOf(sent) : null;

/// Uma coleção ausente é mesclada como vazia. Se o resultado também ficou
/// vazio, devolve a forma que já estava em uso (ausente ou vazia).
Object? _emptyAs(
  Object result,
  bool empty,
  bool localEmpty,
  Object? local,
  Object? remote,
) {
  if (!empty || (local != _absent && remote != _absent)) return result;
  return localEmpty ? local : remote;
}

bool _sameOrder(Iterable<_ItemKey> a, Iterable<_ItemKey> b) {
  final x = a.iterator, y = b.iterator;
  while (x.moveNext()) {
    if (!y.moveNext() || x.current != y.current) return false;
  }
  return !y.moveNext();
}
