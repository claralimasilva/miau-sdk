import 'json_order.dart';

/// O que significa uma chave não estar presente em um dos lados.
enum Absence {
  /// O outro cliente não conhece a chave: vale o que estava na base.
  /// Para apagar é preciso mandar um vazio explícito (`[]`, `''`, `null`).
  keep,

  /// A chave foi removida.
  delete,
}

/// Como mesclar um valor. O app monta as regras; o pacote não conhece campos.
sealed class MergeRule {
  const MergeRule();
}

/// O valor inteiro é uma unidade. É a regra de todo campo sem regra própria.
final class ValueRule extends MergeRule {
  const ValueRule();
}

/// Fica o menor valor, sem conflito. Ex.: a data mais antiga de uma conquista.
///
/// Se só um lado tem valor, a remoção vale quando o outro lado não mudou.
final class MinRule extends MergeRule {
  const MinRule({this.compare = compareNatural});
  final JsonCompare compare;
}

/// Lista sem repetição em que cada elemento entra ou sai por conta própria.
/// Nunca gera conflito.
final class SetRule extends MergeRule {
  const SetRule({this.sort});

  /// Ordem aplicada só quando os dois lados foram combinados.
  final JsonCompare? sort;
}

/// Lista de itens com identidade: históricos ou listas de registros.
///
/// Itens novos dos dois lados são somados e remoções em relação à base valem.
/// Dois itens iguais na mesma lista são mantidos como duas ocorrências.
final class ListRule extends MergeRule {
  const ListRule({
    required this.keyOf,
    this.item = const ValueRule(),
    this.sort,
    this.absence = Absence.delete,
  });

  /// Identidade do item. Veja [fieldsKey].
  final String Function(Object? item) keyOf;

  /// Regra para o mesmo item alterado nos dois lados.
  final MergeRule item;

  /// Ordem aplicada só quando os dois lados foram combinados. Sem ela, os
  /// itens novos do outro lado entram no fim.
  final JsonCompare? sort;

  /// O que significa um item da base não aparecer em um lado.
  final Absence absence;
}

/// Mapa em que cada chave é decidida separadamente. Ex.: nota por episódio.
final class MapRule extends MergeRule {
  const MapRule({
    this.value = const ValueRule(),
    this.absence = Absence.delete,
  });
  final MergeRule value;
  final Absence absence;
}

/// Registro com campos nomeados, mesclado campo a campo.
///
/// Apagar o registro de um lado e editar do outro é conflito.
final class RecordRule extends MergeRule {
  const RecordRule({
    this.fields = const {},
    this.groups = const [],
    this.absence = Absence.keep,
    this.absenceFor = const {},
  });

  /// Regra de cada campo. Os demais usam [ValueRule].
  final Map<String, MergeRule> fields;

  /// Campos que só fazem sentido juntos: todos vêm do mesmo lado.
  /// Um campo não pode estar em dois grupos nem ter regra em [fields].
  final List<Set<String>> groups;

  /// Significado de um campo ausente, salvo exceções em [absenceFor].
  final Absence absence;
  final Map<String, Absence> absenceFor;
}

/// Identidade formada por campos do item, para [ListRule.keyOf].
///
/// Com um campo de texto, a chave é o próprio texto. Nos outros casos, é o
/// JSON do valor ou da lista de valores.
String Function(Object? item) fieldsKey(List<String> fields) => (item) {
  if (item is! Map) return canonicalJson(item);
  if (fields.length == 1) {
    final value = item[fields.single];
    return value is String ? value : canonicalJson(value);
  }
  return canonicalJson([for (final field in fields) item[field]]);
};
