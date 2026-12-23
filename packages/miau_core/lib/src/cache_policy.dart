/// Um item guardado, como o app o mede.
final class CacheItem {
  const CacheItem({
    required this.key,
    required this.bytes,
    required this.lastUsed,
  });
  final String key;
  final int bytes;

  /// Milissegundos desde 1970, atualizado também na leitura.
  final int lastUsed;
}

/// Chaves a descartar para o total caber em [maxBytes], na ordem de descarte.
///
/// Nada sai enquanto o total couber. Depois disso, saem primeiro os itens
/// maiores que [maxBytes] sozinhos e, em seguida, os usados há mais tempo, até
/// o total chegar a [targetBytes] (padrão: [maxBytes]). Um alvo menor evita
/// descartar a cada gravação. As chaves em [protect] nunca saem, mas contam.
List<String> selectEvictions(
  Iterable<CacheItem> items, {
  required int maxBytes,
  int? targetBytes,
  Set<String> protect = const {},
}) {
  final target = targetBytes ?? maxBytes;
  RangeError.checkNotNegative(maxBytes, 'maxBytes');
  RangeError.checkValueInInterval(target, 0, maxBytes, 'targetBytes');
  var total = 0;
  final candidates = <CacheItem>[];
  for (final item in items) {
    RangeError.checkNotNegative(item.bytes, 'bytes');
    total += item.bytes;
    if (!protect.contains(item.key)) candidates.add(item);
  }
  if (total <= maxBytes) return [];
  int oversized(CacheItem item) => item.bytes > maxBytes ? 0 : 1;
  candidates.sort((a, b) {
    var order = oversized(a).compareTo(oversized(b));
    if (order == 0) order = a.lastUsed.compareTo(b.lastUsed);
    return order != 0 ? order : a.key.compareTo(b.key);
  });
  final evicted = <String>[];
  for (final item in candidates) {
    if (total <= target) break;
    total -= item.bytes;
    evicted.add(item.key);
  }
  return evicted;
}

enum ResponseOutcome {
  success,

  /// O provedor respondeu que o item não existe. É uma resposta válida.
  notFound,

  /// Cota ou limite de frequência. Espere; não é defeito do provedor.
  rateLimited,

  /// Erro do servidor, sem resposta, tempo esgotado ou corpo inválido.
  providerFailure,

  /// Pedido recusado (ex.: chave inválida). Repetir não resolve.
  rejected;

  /// Conta para pausar o provedor.
  bool get countsAsFailure => this == providerFailure;

  /// Prova que o provedor está no ar e zera a contagem de falhas.
  bool get resetsFailures => this == success || this == notFound;

  /// Vale mostrar uma cópia vencida, se houver.
  bool get canUseStale => this == rateLimited || this == providerFailure;
}

/// Classifica uma resposta. [status] nulo significa que ela não chegou (rede ou
/// tempo esgotado); não chame para consultas canceladas pelo próprio app.
///
/// Alguns provedores informam o erro no corpo com status 200. O app lê o corpo
/// e avisa por [quotaInBody], [notFoundInBody] e [invalidBody], nessa ordem de
/// prioridade; os dois primeiros valem para qualquer status.
ResponseOutcome classifyResponse(
  int? status, {
  bool quotaInBody = false,
  bool notFoundInBody = false,
  bool invalidBody = false,
}) {
  if (quotaInBody || status == 429) return ResponseOutcome.rateLimited;
  if (notFoundInBody || status == 404 || status == 410) {
    return ResponseOutcome.notFound;
  }
  if (status == null || status == 408 || status >= 500) {
    return ResponseOutcome.providerFailure;
  }
  if (status < 200 || status >= 300) return ResponseOutcome.rejected;
  return invalidBody
      ? ResponseOutcome.providerFailure
      : ResponseOutcome.success;
}

/// Por quanto tempo guardar a resposta; `null` significa não guardar.
Duration? cacheTtl(
  ResponseOutcome outcome, {
  required Duration success,
  Duration notFound = const Duration(hours: 6),
}) => switch (outcome) {
  ResponseOutcome.success => success,
  ResponseOutcome.notFound => notFound,
  _ => null,
};

/// Se algo guardado em [storedAt] ainda vale em [now], ambos em milissegundos.
/// Uma data no futuro (relógio do aparelho atrasado) não vale.
bool isFresh({
  required int storedAt,
  required int now,
  required Duration ttl,
}) => now >= storedAt && now - storedAt < ttl.inMilliseconds;
