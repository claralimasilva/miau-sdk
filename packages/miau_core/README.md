# miau_core

Regras comuns dos apps Miau em Dart puro: sem Flutter, sem dependências e sem
I/O. O app lê e grava os dados, informa a hora e define as regras de cada campo.

## Usar

Fixe um commit revisado; não use `main`.

```yaml
dependencies:
  miau_core:
    git:
      url: https://github.com/claralimasilva/miau-sdk.git
      path: packages/miau_core
      ref: <sha-completo-revisado>
```

Requer Dart 3.14. Não exige o pacote `miau_sdk`.

## Mesclar registros

```dart
import 'package:miau_core/miau_core.dart';

final workRule = RecordRule(
  fields: {
    'history': ListRule(keyOf: fieldsKey(['at', 'label'])),
    'episodeRatings': const MapRule(),
    'favoriteEpisodes': const SetRule(sort: compareNatural),
  },
  groups: const [{'watched', 'progress', 'total', 'status'}],
  absenceFor: const {'reminder': Absence.delete},
);

final result = mergeRecords(
  base: confirmed,      // última versão confirmada; null se não houver
  local: current,
  remote: downloaded,
  lastSent: heldWhenSending, // o que havia aqui no envio sem confirmação, ou null
  rule: workRule,
);
if (result.hasConflicts) {
  // Mostre result.conflicts. Ainda não grave nem envie result.value.
} else {
  // Grave e envie result.value.
}
```

`mergeRecord` faz o mesmo com um registro só, como as preferências. Para aplicar
a escolha da pessoa, chame de novo com `onConflict`, devolvendo
`MergeSide.local`, `MergeSide.remote` ou `null` (continua em aberto).

| Regra | Quando os dois lados mudaram |
| --- | --- |
| `ValueRule` (padrão) | Valores diferentes são conflito. |
| `MinRule` | Fica o menor. Para datas, use `compare: compareInstants`. |
| `SetRule` | Cada elemento entra ou sai sozinho; nunca conflita. |
| `ListRule` | Soma os itens novos e respeita remoções, pela identidade de `keyOf`. |
| `MapRule` | Decide cada chave separadamente. |
| `RecordRule` | Decide cada campo; os de um mesmo grupo vêm todos de um lado. |

### Cuidados

- **Ausência.** Em `RecordRule`, um campo ausente mantém o valor da base
  (`Absence.keep`). Declare em `absenceFor` os campos que o app omite para dizer
  "vazio", ou a remoção deles será desfeita. Em listas, mapas e `mergeRecords`,
  item ausente é item removido, salvo `absence: Absence.keep`.
- **Leia o JSON recebido antes de convertê-lo em objetos.** Se o modelo preencher
  um campo ausente com o valor padrão, a ausência vira uma exclusão explícita.
- **Mescle também quando só o remoto mudou.** Substituir o local direto pelo
  remoto apaga o que um cliente antigo não enviou.
- **`lastSent` é a cópia completa do que este aparelho tinha ao enviar**, não o
  resultado mesclado que foi enviado. O resultado inclui mudanças de outros
  aparelhos que talvez não tenham chegado a ser gravadas aqui; usá-lo faria a
  falta delas parecer exclusão. Grave antes de enviar e descarte quando a base
  for confirmada. Guarde junto o hash do que foi enviado: se o remoto for igual
  a ele, o envio chegou e só a resposta se perdeu.
- Excluir um registro de um lado e editar do outro é sempre conflito, com
  `fields` vazio.
- A ordem de uma lista não gera conflito. `sort` só atua quando os dois lados
  foram combinados.

## Regras de cache

```dart
final outcome = classifyResponse(
  response?.statusCode, // null: sem resposta ou tempo esgotado
  notFoundInBody: bodySaysNotFound,
);
if (outcome.countsAsFailure) recordFailure(provider);
if (outcome.resetsFailures) clearFailures(provider);
final ttl = cacheTtl(outcome, success: const Duration(days: 7));
if (ttl != null) await save(key, response, outcome); // null: não guardar

// Na leitura, com a classificação guardada:
final maxAge = cacheTtl(row.outcome, success: const Duration(days: 7))!;
final fresh = isFresh(storedAt: row.time, now: nowMs, ttl: maxAge);

final remove = selectEvictions(
  rows.map((r) => CacheItem(key: r.key, bytes: r.bytes, lastUsed: r.lastUsed)),
  maxBytes: 20 * 1024 * 1024,
  targetBytes: 18 * 1024 * 1024,
);

final calls = InFlight<Response>();
final shared = await calls.run(key, () => fetch(uri));
```

"Não encontrado" não conta como falha e, por padrão, vale por 6 horas. Guarde a
classificação junto da resposta para saber qual validade usar na leitura.

## Apps Kotlin

Os casos em [`test_vectors`](test_vectors/README.md) descrevem o comportamento
esperado e podem ser lidos por testes JUnit.

## Validar

```sh
dart pub get
dart format --output=none --set-exit-if-changed .
dart analyze
dart test
```
