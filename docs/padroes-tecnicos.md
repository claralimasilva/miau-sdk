# Padrões técnicos: regra, motivo e referência

Regras tiradas de erros reais do Miauboxd. Cada seção diz quando usar, o que
fazer, o que deu errado antes, onde está o código e como fazer em Kotlin.
O [checklist](padrao-novos-apps.md) diz o que conferir; aqui está o como.

| Vou mexer em | Seção |
| --- | --- |
| Conta Miau, backup, dois aparelhos | [1. Sincronização](#1-sincronização) |
| Consultas a catálogos e APIs | [2. Cache de catálogo](#2-cache-de-catálogo) |
| Versão Web instalável | [3. PWA](#3-pwa) |
| Ícones, capas e ilustrações | [4. Imagens](#4-imagens) |
| Segundo plano e notificações | [5. Bateria e push](#5-bateria-e-push) |
| Workflows e publicação | [6. CI e publicação](#6-ci-e-publicação) |
| Botões e telas estreitas | [7. Layout](#7-layout) |

Os caminhos em "Referência" são do repositório
[Miauboxd](https://github.com/claralimasilva/Miauboxd). Copie a regra, não o
código com os nomes de campos dele. O equivalente em Kotlin é orientação: ainda
não há app Kotlin do ecossistema validado com ele.

## 1. Sincronização

**Quando:** a mesma conta grava em mais de um aparelho ou versão do app.

| Regra | Erro real que ela evita |
| --- | --- |
| Campo ausente não é exclusão: mantenha o valor local. Só um vazio explícito (`[]`, `''`) apaga. Compare o JSON recebido **antes** de convertê-lo em objetos. | Um APK antigo não conhecia os favoritos e gravou o backup sem eles. O app novo entendeu como exclusão e apagou os do aparelho. |
| Mescle campo a campo contra a última cópia confirmada (a base), **também quando só o remoto mudou**. | Nota em um aparelho e favorito no outro viravam conflito da obra inteira. |
| Campos que dependem um do outro vêm todos do mesmo lado. | Regra preventiva: progresso de um lado com episódios vistos do outro é recusado pelo validador do backup. |
| Listas em que cada aparelho acrescenta itens são somadas por identidade. Datas de "primeira vez" ficam com a mais antiga. | A mesma conquista às 10:00 e às 10:03 virava conflito. |
| `lastSent` guarda o que o aparelho **tinha** ao enviar, não o resultado mesclado, e fica gravado antes do envio. Guarde ao lado o hash do que foi enviado e descarte os dois ao confirmar. | Sem ele, perder só a resposta fazia o app conflitar com o próprio envio. Guardar o resultado mesclado também erra: ele tem mudanças de outro aparelho que ainda não chegaram aqui, e a falta delas pareceria exclusão. |
| Se a única diferença é o que um app antigo descartou, **não envie**. Isso segue junto na próxima mudança real. | Sem isso, o app novo e o antigo reenviam o backup um por cima do outro, sem fim. |
| Base e `lastSent` ficam em banco próprio, separados da biblioteca e do cache. Ao migrar, grave, releia, compare e só então apague a cópia antiga. | A base ficava nas preferências, carregada inteira na memória a cada abertura. |
| Privacidade na dúvida continua privada: um texto só fica público se aquele mesmo texto já era público em um dos lados. | Regra preventiva: combinar o texto privado de um lado com a marca "pública" do outro publicaria o que a pessoa escondeu. |
| Valide o resultado como qualquer backup. Se for inválido, não grave: peça uma decisão. | Dois lados válidos podem formar um registro inválido. |

Envie sempre com a revisão esperada do servidor, para nunca sobrescrever uma
versão mais nova. Se o app omite um campo para dizer "vazio", declare-o em
`absenceFor` e informe no envio quais campos opcionais esta versão conhece.

**Referência:** regras genéricas em
[`packages/miau_core`](../packages/miau_core/README.md). No Miauboxd:
`lib/cloud_merge.dart` (regras por campo, privacidade e laço),
`lib/cloud_sync_store.dart` (banco próprio) e
`sendCloudBackup`/`migrateCloudBase` em `lib/cloud_backup.dart`. Testado com
servidor simulado; a validação em aparelhos reais ainda está pendente.

**Kotlin:**
- Porte as regras e valide com os casos JSON de
  [`test_vectors`](../packages/miau_core/test_vectors/README.md) em JUnit.
- Com kotlinx.serialization, leia primeiro como `JsonObject`: `"campo" in json`
  separa ausente de `null`. Um valor padrão na `data class` esconde a ausência.
- `encodeDefaults` é `false` por padrão e **omite** campos iguais ao padrão; use
  `true` no que é sincronizado. `ignoreUnknownKeys` descarta campos de versões
  mais novas: preserve o objeto original e regrave-os.
- Base e `lastSent` em um segundo `RoomDatabase`, com `@Transaction`. O Android
  lê cerca de 2 MB por linha: divida cópias grandes em partes.
- Envio com `enqueueUniqueWork` do WorkManager e `NetworkType.CONNECTED`.

## 2. Cache de catálogo

**Quando:** o app consulta dados públicos com cota ou que se repetem.

| Regra | Erro real que ela evita |
| --- | --- |
| Limite por tamanho total e descarte pelo último uso, não por quantidade. | Com teto de 120 fichas, percorrer 200 duas vezes fazia 400 chamadas. |
| "Não encontrado" não é falha: guarde por 6 h, não pause o provedor e não apague a última ficha válida. Só aceite um 404 com corpo do próprio catálogo. | Três obras inexistentes seguidas pausavam o provedor para todas as buscas. |
| Pedidos iguais ao mesmo tempo viram uma chamada. Fechar uma tela não cancela a consulta da outra. | Cada tela repetia a chamada. |
| O tempo limite conta só a rede. A espera na fila fica fora dele. | Regra preventiva: com o limite em volta da fila, uma busca falha sem ter chegado à rede. |
| Dado descartável em banco separado do dado da pessoa. Se o cache falhar, siga sem ele. | Regra preventiva: limpar ou recriar o cache não pode tocar na biblioteca. |
| Nunca guarde aqui resposta com conta, cookie ou autorização. | Regra preventiva de privacidade. |

O Miauboxd usa 12 MB, descarta até 90% do teto para não apagar a cada gravação
e registra o uso no máximo uma vez por hora. Meça antes de copiar os números.

**Referência:** `classifyResponse`, `cacheTtl`, `selectEvictions` e `InFlight` em
[`miau_core`](../packages/miau_core/README.md#regras-de-cache);
`lib/api_cache.dart`, `lib/cache_rules.dart` e `lib/cache_store.dart`.

**Kotlin:**
- `Cache(diretório, maxSize)` do OkHttp já limita por tamanho e descarta o menos
  usado, mas obedece aos cabeçalhos do servidor. Para as 6 h do "não
  encontrado", use uma tabela Room de cache, em banco próprio.
- União de chamadas: mapa de `Deferred` protegido por `Mutex`, em um escopo do
  repositório com `SupervisorJob`, não no escopo da tela.
- Se houver fila própria, coloque `withTimeout` só em volta da chamada de rede.

## 3. PWA

**Quando:** a versão Web pode ser instalada ou funciona offline.

| Regra | Erro real que ela evita |
| --- | --- |
| O manifesto do build lista o SHA-256 de cada arquivo. Baixe só o que mudou e confira o hash do conteúdo. | Toda atualização baixava o app inteiro, cerca de 34 MB. |
| Guarde só o motor gráfico que o navegador usa. Símbolos ficam fora. | Motores nunca usados entravam no download. |
| Se um arquivo falhar, a instalação nova é descartada e a atual continua inteira. | Regra preventiva: versão pela metade não abre offline. |
| Atualize só quando a pessoa tocar em "Atualizar agora", e recarregue só aquela aba. | Antes era preciso fechar todas as abas. Recarregar sozinho perderia o que está sendo editado. |
| Abas antigas continuam lendo os arquivos da versão delas até recarregar. | Regra preventiva: misturar arquivos de duas versões quebra a aba aberta. |
| Sirva service worker, manifesto e `index.html` com `Cache-Control: no-cache`. Nunca guarde URL de retorno de login nem resposta autenticada. | Regra preventiva: um worker antigo em cache prende a pessoa na versão velha. |

Na publicação que introduz isso, quem já usa o app ainda vê o aviso antigo: a
página aberta é a anterior.

**Referência:** `web/miau-sw.js`, `web/miau-push.js`,
`scripts/prepare-pwa-cache.py`, `vercel.json` e `test/pwa_update_test.js`.

**Kotlin:** não se aplica ao app nativo; a atualização é a do
[guia Android](miau-update.md). Se houver site junto, valem as mesmas regras.

## 4. Imagens

**Quando:** adicionar arte ao app ou mostrar imagem da rede.

- **Regra:** o arquivo tem o tamanho em que é usado, na maior densidade e na
  exportação de cards. Limite também a decodificação. O original em alta fica
  fora do pacote do app. Confira a nitidez em 1x e 3x antes de trocar.
- **Erro real:** cada estrela era decodificada em tamanho original e ocupava
  cerca de 6 MiB de memória; com o limite, 0,06 MiB (calculado). A pasta de
  imagens caiu de 15,65 para 6,43 MB.
- **Cuidado:** o que entra em card exportado precisa de um limite fixo. Um
  limite calculado pela tela deixaria o card borrado.
- **Referência:** `cacheWidth` em `lib/rating_stars.dart`,
  `ResizeImage.resizeIfNeeded` em `lib/catalog_screen.dart` e
  `test/image_assets_test.dart`, que impede arte grande de voltar.
- **Kotlin:** o `AsyncImage` do Coil já decodifica no tamanho do componente; não
  use `Size.ORIGINAL`. O `painterResource` abre o bitmap inteiro: forneça o
  recurso por densidade ou carregue-o pelo Coil. Fora deles, `inSampleSize`.

## 5. Bateria e push

**Quando:** algo roda ao abrir, em intervalos ou com o app fechado.

- Recalcule resumos e widgets só depois de uma gravação ou de mudar uma
  preferência que os afete. Não recalcule por tempo, por aba ou ao voltar ao app.
- Quando o sistema trocar o token de push, registre o novo em segundo plano, sem
  esperar a pessoa abrir o app, e **somente** com conta conectada e push ativado.
- Sem conta ou com push desligado: nenhuma chamada. Ao sair da conta, cancele a
  tarefa pendente e remova o registro do aparelho.
- **Não renove a sessão em segundo plano** quando o refresh token for de uso
  único: se o processo morrer no meio ou o app renovar ao mesmo tempo, a pessoa
  perde o login. Use só o acesso ainda válido e deixe o resto para a próxima
  abertura. Isso cobre parte dos casos; cobrir todos exige uma credencial
  própria do aparelho no servidor.
- Para saber se algo mudou, compare o estado atual com o anterior em vez de
  depender de cada tela avisar. Na dúvida, recalcule.
- **Evita:** gasto sem mudança nenhuma nos dados, e avisos que param de chegar
  até a próxima abertura porque o servidor ficou com o token antigo. Com 1.000
  obras, a verificação sem mudança caiu de 173 ms para 4,4 ms em computador.
- **Referência:** `lib/cloud_digest_cache.dart` e, no Android,
  `android-res/kotlin/SocialPushTokenJob.kt` e `PushTokenPolicy.kt`. O registro
  em segundo plano ainda não foi validado em aparelho real.
- **Kotlin:** observe o Room com `Flow` e `distinctUntilChanged()`. Em
  `onNewToken`, verifique conta e preferência e use `enqueueUniqueWork` com
  `NetworkType.CONNECTED` e recuo exponencial; não faça a rede dentro do
  serviço. O Miauboxd usa `JobScheduler`, para não acrescentar dependência.

## 6. CI e publicação

**Quando:** mexer em workflows ou mesclar na branch que publica.

| Regra | Erro real que ela evita |
| --- | --- |
| Formate antes do commit, com hook opcional que não bloqueia. | O CI corrigia o formato, criava outro commit e a execução antiga aparecia como falha. |
| Só pule testes com prova de que o **mesmo conteúdo** passou: árvore Git mais dependências resolvidas, workflow e job esperados. Na dúvida, rode tudo. | Os mesmos testes rodavam na PR e de novo na publicação. |
| Use merge commit quando houver essa prova. | Squash e rebase tiram o commit validado do histórico, e tudo roda outra vez. |
| Nunca pule compilação assinada, certificado ou conferência do APK. | Regra preventiva: teste aprovado não prova o arquivo publicado. |

**Merges seguidos:** a fila do GitHub guarda uma execução em andamento e uma em
espera. No Miauboxd, vários merges em sequência publicam o primeiro e o último;
os do meio aparecem como cancelados. O último contém todos, então não reexecute
os cancelados.

**Referência:** `.githooks/pre-commit`, `scripts/ci_decisions.py`,
`.github/workflows/release.yml` e `docs/ci.md`. Para os demais apps, veja o
[kit de CI e release](ci-release-kit.md).

**Kotlin:** ktlint ou Spotless no hook. O hash precisa incluir
`gradle/libs.versions.toml` e os lockfiles do Gradle; cache de build do Gradle
não é prova de teste.

## 7. Layout

**Quando:** dois ou mais botões ou ações aparecem juntos.

- **Regra:** 8 dp entre botões, na horizontal e entre linhas; 12 dp entre grupos;
  alvo de toque de 48 dp. Se não couber, quebre a linha: não encolha o texto.
- **Erro real:** oito grupos tinham menos de 8 dp entre os botões, e o seletor de ordenação da
  busca estourava em 320 dp com texto ampliado.
- **Teste:** 320 dp com texto em 2x e uma largura de desktop.
- **Referência:** `MiauSpacing` e `MiauActionGroup` em
  [`lib/src/miau_spacing.dart`](../lib/src/miau_spacing.dart);
  `test/button_spacing_test.dart` no Miauboxd.
- **Kotlin:** `FlowRow` com `Arrangement.spacedBy(8.dp)` nos dois eixos e
  `Modifier.minimumInteractiveComponentSize()`. Em XML, `minHeight` e `minWidth`
  de `48dp`.
