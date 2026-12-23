# Casos de teste compartilhados

Os testes Dart executam estes arquivos. Um app Kotlin pode copiá-los, no mesmo
commit do pacote, para `src/test/resources` e executá-los com JUnit. `schema`
muda quando o formato deixa de ser compatível: falhe se não for `1`.

## `merge.json`

`rules` dá nome às regras; cada item de `cases` tem:

| Campo | Significado |
| --- | --- |
| `name` | Nome do teste. |
| `operation` | `record` (um registro) ou `records` (mapa de id para registro). |
| `rule` | Nome em `rules`. Em `records`, vale para cada registro. |
| `absence` | Só em `records`: `keep` ou `delete` (padrão) para registro ausente. |
| `base`, `local`, `remote` | Entradas. `null` significa que não existe. |
| `lastSent` | O que o aparelho tinha no último envio não confirmado. Se a chave faltar, é desconhecido. |
| `choose` | `local` ou `remote`: responde assim a todo conflito. Se faltar, ficam em aberto. |
| `expect.value` | Resultado; em conflito aberto, contém o valor local. |
| `expect.conflicts` | Lista ordenada de `{path, fields, kind}`. |

`kind` é `bothChanged`, `deletedLocally` ou `deletedRemotely`.

Regras, pelo campo `type`:

| `type` | Outros campos |
| --- | --- |
| `value` | Nenhum. Padrão onde não há regra. |
| `min` | `compare`: `natural` (padrão) ou `instant` (datas ISO 8601). |
| `set` | `sorted`: ordena o resultado combinado por valor. |
| `list` | `key`: campos da identidade; `item`: regra; `sortBy`: campo de ordenação; `absence` (padrão `delete`). |
| `map` | `value`: regra; `absence` (padrão `delete`). |
| `record` | `fields`; `groups`; `absence` (padrão `keep`); `absenceFor`. |

Ao comparar com o resultado esperado:

- a ordem das chaves de um objeto não importa; a dos itens de uma lista importa;
- `3` e `3.0` são iguais; `null` e chave ausente são diferentes;
- textos são ordenados por unidade UTF-16 (`String.compareTo`);
- a identidade com um campo de texto é o próprio texto; nos outros casos é o
  JSON compacto do valor ou da lista de valores, como `["1","a"]`.

## `cache.json`

- `evictions`: `items`, `maxBytes`, `targetBytes` e `protect` opcionais; `expect`
  são as chaves na ordem de descarte.
- `responses`: `status` (`null` é sem resposta) e os avisos opcionais
  `quotaInBody`, `notFoundInBody` e `invalidBody`; `expect` é a classificação.
- `outcomes`: propriedades de cada classificação. `ttlMs` usa validade de 7 dias
  para sucesso e o padrão de 6 horas para não encontrado; `null` é não guardar.
- `freshness`: `storedAt` e `now` em milissegundos; `expect` diz se ainda vale.

A união de chamadas em andamento depende do modelo assíncrono e não tem JSON.
Os comportamentos a reproduzir estão em `test/in_flight_test.dart`.
