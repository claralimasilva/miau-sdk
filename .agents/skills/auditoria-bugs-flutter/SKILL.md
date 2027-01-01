---
name: auditoria-bugs-flutter
description: "Guia geral para caçar e prevenir classes recorrentes de bugs em apps Flutter/Dart: vazamento visual de Material/InkWell em listas roláveis, restrições de AlertDialog, gestos conflitantes, falta de cache/paginação, timeouts implícitos e layout quebrado em telas pequenas ou texto ampliado. Use ao auditar, revisar PRs ou corrigir telas e integrações. Inclui ciclo de vida assíncrono, navegação, sincronização, persistência, memória, recuperação e testes de regressão. Cobre também HTTP, tarefas em segundo plano, CI/release, handoff entre apps, filtros, alarmes, notificações, acessibilidade e cache autorizado."
---

# Auditoria Geral de Bugs Flutter/Dart

Use este checklist sempre que revisar uma tela, diálogo, sheet ou camada de dados para encontrar bugs antes que cheguem ao usuário.

---

## 1. Vazamento visual ao rolar (`Material` / `InkWell` / `ListTile`)
- **Sintoma:** fundo de item selecionado (`selectedTileColor`, `tileColor`) ou efeito de toque (`InkWell`, `CheckboxListTile`, `RadioListTile`) aparece **por trás** de cabeçalhos, filtros ou imagens acima da lista ao rolar.
- **Causa:** widgets do Material pintam seu fundo/ink no `Material` ancestral mais próximo (ex.: o próprio `AlertDialog` ou `BottomSheet`), fora do recorte da `ListView`/`GridView`.
- **Como procurar no código:** buscar por `ListView.`, `GridView.`, `selectedTileColor`, `tileColor`, `CheckboxListTile`, `RadioListTile` dentro de `Expanded`, `SizedBox` ou abaixo de outros widgets em um `Column`.
- **Correção padrão:** isolar a área rolável com `Material` transparente e recorte rígido:
  ```dart
  Material(
    type: MaterialType.transparency,
    clipBehavior: Clip.hardEdge,
    child: Scrollbar(
      controller: scrollController,
      thumbVisibility: true,
      child: ListView.builder(
        controller: scrollController,
        ...
      ),
    ),
  )
  ```

## 2. `AlertDialog` e dimensões intrínsecas (`LayoutBuilder`)
- **Sintoma:** erro de layout em tempo de execução (`RenderBox was not laid out` / falha de dimensões intrínsecas) ou diálogo que não se adapta a telas estreitas.
- **Causa:** `AlertDialog` consulta dimensões intrínsecas do `content`, o que é incompatível com `LayoutBuilder`.
- **Como procurar no código:** buscar `LayoutBuilder` dentro de `showDialog` / `AlertDialog`.
- **Correção padrão:** decidir `Row` vs `Column` usando `MediaQuery.sizeOf(dialogContext).width` (e não `LayoutBuilder`).

## 3. Empilhamento excessivo e falta de pista de rolagem
- **Sintoma:** área principal (lista, grade, conteúdo) fica espremida; o usuário não percebe que há mais itens abaixo.
- **Como procurar no código:** diálogos/sheets com muitos blocos verticais fixos acima da lista, botões empilhados em várias linhas sem necessidade, ou `ListView`/`GridView` dentro de containers sem `Scrollbar`.
- **Correção padrão:**
  - Compactar ações secundárias em menu (`⋮`) ou bottom sheet; usar `visualDensity: VisualDensity.compact` e `Wrap` quando apropriado.
  - Adicionar `Scrollbar(controller: ..., thumbVisibility: true)` em listas/grades secundárias.
  - Remover textos redundantes ou repetitivos que consomem altura útil.

## 4. Conflito de gestos (toque, toque longo e seleção múltipla)
- **Sintoma:** gesto novo não dispara, dispara o gesto errado, ou perde o recurso já carregado na árvore (ex.: imagem decodificada); botão Voltar fecha a tela inteira em vez de sair do modo de seleção.
- **Como procurar no código:** dois `GestureDetector`/`InkWell` aninhados competindo pelo mesmo gesto (`onTap` / `onLongPress`), ou modo de seleção sem tratamento no botão Voltar.
- **Correção padrão:**
  - Quando um widget filho já detém o gesto e um recurso interno, manter um único responsável pelo gesto e usar um callback explícito para encaminhar a ação em vez de empilhar outro detector. Um `InheritedWidget` pode expor estado/callbacks, mas não intercepta gestos por si só.
  - Em leitores com zoom por pinça, arbitrar explicitamente a disputa entre o gesto e `PageView`/`ListView`: rastrear ponteiros ativos e cancelamentos e, quando apropriado, bloquear a rolagem de página enquanto houver dois ou mais dedos ou a imagem estiver ampliada. Restaurar a física original ao voltar à escala normal/terminar o gesto, sem prejudicar a navegação com um dedo. `Listener` com conjunto de IDs e `NeverScrollableScrollPhysics` é uma opção, não uma obrigação se o reconhecedor existente resolver a disputa.
  - Pinça/pan e redesenho não devem criar eventos de leitura, páginas vistas ou conclusão automática. Medir apenas o evento de progresso realmente definido pelo leitor, preservando marcações anteriores. Testar zoom, pan, reset, mudança de página/orientação e cancelamento.
  - Em modo de seleção múltipla: destacar item selecionado (borda + ícone + `Semantics(selected: true)`), manter barra de ações no topo e fazer o botão **Voltar** sair primeiro da seleção.

## 5. Paginação, limites ocultos e cache em consultas HTTP
- **Sintoma:** resultados somem silenciosamente após um limite baixo (ex.: `.take(N)`), ou reabrir o mesmo diálogo dispara chamadas repetidas e falha testes/offline.
- **Como procurar no código:** buscar `.take(` em serviços de busca, métodos novos de paginação sem consulta/gravação em cache, ou chamadas que seguem URLs arbitrárias (`next_page`) em vez de host fixo.
- **Correção padrão:**
  - Diferenciar busca rápida (limite curto) de listagem completa/paginada.
  - Todo endpoint novo deve reutilizar o mesmo cache com TTL e chave escopada (escopo + página + termo).
  - Não descartar o corpo estruturado de respostas não 2xx: interpretar códigos como 409, 422 e 429, limitar o tamanho do corpo, tratar conteúdo inválido e não expor segredos. Distinguir conflito, validação, rate limit e indisponibilidade.
  - Reutilizar o cliente HTTP do projeto, com limites explícitos de conexão, leitura e duração total quando suportados; não criar um cliente por tela ou requisição. Evitar dependência de consultas anônimas sujeitas a rate limit no caminho crítico se um manifesto oficial validado, cache adequado ou download direto resolver. Respeitar `Retry-After` quando aplicável, sem fazer fallback que contorne autenticação.
  - Validar parâmetros de página, tamanho máximo de resposta, host fixo e `Duration` explícita de timeout (nunca depender de variável implícita).

## 6. Quebra de análise estática e assinaturas de modelo
- **Sintoma:** erro de compilação/análise (`undefined_method`, `undefined_identifier`) ao usar métodos presumidos de modelos imutáveis (`copyWith`, etc.).
- **Como procurar no código:** sempre conferir a declaração real da classe de domínio antes de escrever mutações em lote ou helpers novos.
- **Correção padrão:** usar os métodos de mutação existentes do modelo (preservando validações e evitando persistência quando nada mudou).

## 7. Responsividade, acessibilidade e testes de UI
- **Sintoma:** overflow em celulares estreitos (`320 dp`), texto cortado em escala `2x`, foco/contraste ruim no tema claro ou escuro, ou testes quebrando por falta de `pump()`.
- **Como procurar no código:** `Row` sem `Expanded`/`Flexible` em textos longos, cores fixas sem `ColorScheme`, ausência de `Semantics` em controles customizados, e testes que digitam texto (`enterText`) sem `pump()` antes de checar botões condicionais.
- **Correção padrão:** testar/revisar considerando `320 dp`, `2x` de fonte, claro/escuro, paisagem e rolagem até o item (`Scrollable.ensureVisible` / `scrollUntilVisible`) antes de interagir.

### Ações acessíveis e consistentes
- Cards vazios com texto/ícone de ação devem ter callback funcional e destino verificável. Não repetir a mesma ação em avatar/ícone e botão adjacente; quando a imagem for acionável, garantir área de toque de 48 × 48 dp, semântica e tooltip/rótulo apropriado.
- Campos editáveis precisam parecer editáveis (contorno, fundo ou ícone de edição discreto), com semântica de ação, sem depender de texto explicativo permanente. Testar foco de teclado quando aplicável.
- Investigar textos minúsculos e baixa opacidade em eixos de gráfico/legendas/detalhes (por exemplo `fontSize: 9–11` ou `alpha: 0.4–0.6`). Preferir 12 dp ou mais para texto auxiliar e tokens do tema com contraste efetivamente medido, incluindo tema escuro e fonte ampliada. Um alpha fixo não garante contraste; não esconder informação essencial em texto ilegível.
- Ações destrutivas ficam em menu contextual quando adequado, com rótulo específico, cor de erro e confirmação proporcional ao risco. O botão de confirmação nomeia a ação (Excluir backup, Restaurar backup, Sair da conta), não simplesmente “Confirmar”.
### Casos responsivos frequentes
- Revisar `Row` com botões/chips/textos, `DropdownButtonFormField` (`isExpanded: true` quando apropriado) e rótulos longos em menus (conter texto sem comprimir área de toque).
- Dois campos em uma linha num diálogo devem aceitar `Column` quando a largura útil ou o texto ampliado não comportar ambos (testar 320 dp, escalas 1,4 e 2×). Usar as dimensões disponíveis e `TextScaler` do contexto; **não** colocar `LayoutBuilder` diretamente sob a medição intrínseca do `AlertDialog`, conforme seção 2. Restringir tamanho e permitir scroll quando necessário; não envolver listas lazy em scroll incompatível.
- Em `testWidgets`, não confiar que `pumpAndSettle` sozinho colocou o alvo na área visível: rolar até ele, confirmar hit-test/semantics, tocar e conferir o efeito real. Em animações/timers contínuos, usar pumps e tempos delimitados em vez de aguardar indefinidamente. Cobrir fonte 2× e tema claro/escuro com texto longo.
## 8. Corridas assíncronas e ciclo de vida (`Future`, `Stream`, `mounted`)
- **Sintoma:** uma busca anterior substitui resultados mais recentes, a tela atualiza depois de fechada, carregamento fica travado, ou dados de uma conta aparecem em outra após troca de sessão.
- **Como procurar no código:** operações com `await` seguidas de `setState`, `Navigator`, alterações de controller ou gravações; callbacks de timers e subscriptions; buscas disparadas por `onChanged`; inicialização repetida em `build`.
- **Correção padrão:**
  - Após cada espera relevante, conferir `mounted` antes de usar o estado/contexto do widget. Para a mesma tela ainda montada, validar também a identidade da consulta, da obra e da sessão; `mounted` sozinho não impede respostas antigas.
  - Respeitar `use_build_context_synchronously`: após `await`, usar guard direto `if (!mounted) return;` para o `context` do State ou `if (!context.mounted) return;` para o contexto capturado, antes de `ModalRoute.of(context)`, `Navigator.of(context)` e `ScaffoldMessenger.of(context)`. Helper/closure que retorna um booleano pode não ser reconhecido pela análise; não silenciar a regra ou confundir outro `mounted` com o contexto usado. Reavaliar após novos awaits.
  - Em listeners de controllers (transformação, rolagem, texto), alterações de flags lidas em `build` devem notificar o estado ou usar o mecanismo reativo já adotado; não mutar silenciosamente nem reconstruir a tela inteira a cada evento. Remover o listener e cancelar trabalho no descarte.
  - Usar debounce, cancelamento quando suportado e identificador de geração/requisição. Aplicar somente resultados da intenção ainda atual; desativar/reabilitar loading sem deixar uma requisição antiga limpar o estado de outra.
  - Cancelar subscriptions, timers e operações substituídas no ciclo de vida adequado; escopar cache e gravações por conta e entidade. Não servir dados privados de uma sessão encerrada.
  - Fluxos que consomem autorização de uso único (OAuth, confirmação de uma operação, pagamento quando existente) precisam de deduplicação e estado da operação fora do ciclo de vida de uma única tela. Recriar a Activity/Widget não pode consumir novamente o código ou repetir uma escrita; conferir sessão, identidade e resultado anterior, e liberar estado terminal com segurança. Não persistir códigos, tokens ou segredos em logs ou armazenamento sem proteção.
  - Representar a carga inicial separadamente de “lista vazia”. Garantir que as dependências lidas pelo loader estejam nas chaves/condições de recomposição. Conservar rascunho, seleção e progresso concluído ao rotacionar ou abrir permissões do sistema, sem reexecutar a operação.
- **Teste de regressão:** iniciar A, iniciar B, responder B antes de A; fechar a tela ou trocar de conta enquanto A está pendente. Nenhuma resposta obsoleta altera a UI ou os dados da sessão nova.

## 9. Navegação, deep links e sobreposições
- **Sintoma:** ao abrir uma obra por outro app, a ficha anterior ou o leitor continua por cima; popups/toasts ficam atrás de cards; Voltar sai da tela errada; o teclado esconde a ação principal.
- **Como procurar no código:** handlers de links iniciais e de links recebidos com app aberto, rotas em navegadores aninhados, `OverlayEntry`, `showDialog`, `showModalBottomSheet`, `PopScope`, `ScaffoldMessenger`, `viewInsets` e callbacks de navegação após `await`.
- **Correção padrão:**
  - Tratar cold start e warm start pelo mesmo roteamento, validando destino, escopo e sessão. Resolver concorrência entre links; a intenção vigente deve chegar à rota visível, sem abrir uma tela escondida atrás de modal ou leitor. Preservar alterações não salvas; confirmar antes de descartá-las.
  - Não dar `pop()` cego: um handoff fecha apenas uma rota de leitor registrada para a obra/conta anterior, quando a rota é a atual (`route.isCurrent`) e o destino vigente ainda é válido. Não fechar diálogos não relacionados ou rotas abertas depois. Se for necessário encerrar um leitor, aguardar `route.completed` e o flush confirmado da última posição/alteração antes de soltar o escopo da store.
  - Ao abrir uma Activity externa (ex.: compartilhar um convite), `onPause`/`onStop` são transições temporárias, não cancelamento da intenção. Bloquear o cofre e o conteúdo sensível quando exigido pelo app, mas preservar o estado mínimo protegido da oferta/convite autorizado até expiração, cancelamento explícito, desvinculação ou troca de conta. Não estender a validade nem reutilizar token consumido. Testar voltar do compartilhamento e parear antes/depois do vencimento.
  - O retorno do Future de `showDialog()` não garante que a animação de saída e a desmontagem de todos os filhos terminaram. Não descartar `TextEditingController` imediatamente após esse retorno se o diálogo ainda o utiliza; colocar o controller sob a propriedade de um `StatefulWidget` do próprio diálogo e liberar em seu `dispose` (ou aguardar o ciclo de vida real da rota). Testar fechar por botão/Voltar/toque fora, reabrir e focar campos.
  - Quando abrir lease/recurso antes de construir uma `MaterialPageRoute`, liberar em `finally` inclusive se o builder nunca executar. Revalidar a geração de handoff, a identidade da obra e a revisão do dono/conta antes e depois de cada espera relevante; não transferir ou gravar progresso em contexto obsoleto.
  - Exibir erros e confirmações sobre a superfície que os originou. Usar o contexto/navegador correto, fechar apenas o overlay correspondente e restaurar foco, seleção e posição quando voltar. Não empilhar telas duplicadas a cada toque.
  - Respeitar SafeArea, teclado, áreas de toque, navegação nativa e gesto de Voltar. O usuário deve conseguir cancelar um diálogo ou sair primeiro do modo de seleção.
  - Ao chamar navegador, intent, deep link, app externo ou processo, tratar retorno e exceção, incluindo destino indisponível. Diferenciar “abertura solicitada” de “operação concluída”; mostrar falha acionável e preservar o contexto em vez de desaparecer silenciosamente.
  - Ao voltar de outro app, painéis de vínculo, progresso e capítulos devem reconciliar o estado externo: observar transições `paused`/`hidden` para `resumed` ou receber gatilho equivalente, marcando atualização pendente e coalescendo se a consulta já estiver ocupada. Se o vínculo confirmado deixou de existir, limpar imediatamente somente as projeções dependentes em memória, sem apagar os registros/histórico do usuário. Quando a sincronização da Conta Miau foi adiada por uma ficha ou leitor aberto, reconciliar a pendência assim que a rota principal voltar a ser atual, antes de abrir a próxima obra recebida, sem polling contínuo.
  - Nas regressões de handoff, incluir rota registrada mas não construída, diálogo não relacionado, link duplicado ou mais recente, gravação final lenta/erro e troca de conta no meio do fluxo. Confirmar liberação dos recursos e destino visível.
- **Teste de regressão:** abrir A, entrar numa sobreposição ou leitor, receber link para B com app em primeiro e segundo plano; B fica visível e Voltar retorna ao contexto previsto. Testar teclado aberto, 320 dp, claro/escuro e cancelamento.

## 10. Sincronização, identidade e conflitos
- **Sintoma:** registros aparecem duplicados, leitura volta para um capítulo antigo, um item excluído reaparece, revincular falha, contadores divergem ou uma conta recebe registros de outra.
- **Como procurar no código:** filas, retries, operações de backup/restore, `upsert`, mesclagem de listas, identidade baseada só em título/posição, exclusão sem tombstone, ordenação por relógio local e estado de UI atualizado apenas após reinício.
- **Correção padrão:**
  - Identidade estável, escopo de conta/entidade/edição e operação idempotente. Preservar exclusões explícitas, histórico e progresso; ausência de campo não apaga dados. Se recriar/vincular após exclusão, distinguir a nova identidade para que eventos antigos não ressuscitem o vínculo.
  - Verificar namespace das chaves de deduplicação e ocorrências. Eventos de tipos diferentes (ex.: dose agendada e dose avulsa) não podem compartilhar a mesma identidade; preservar a distinção em migração, histórico, backup e sincronização. Não fundir eventos apenas por nome e data.
  - Usar revisões do servidor/CAS (compare-and-set) ou a regra de conflito definida no contrato real. Não sobrescrever silenciosamente uma alteração concorrente; preservar alterações independentes e apresentar conflitos reais quando necessário.
  - Fila durável com confirmação após gravação efetiva, retomada sem duplicar e limite de tentativas. Atualizar automaticamente a entidade afetada após confirmação, sem refazer toda a tela ou depender de recarregamento manual. Revogação e troca de conta interrompem envios do escopo anterior.
  - Verificar também a semântica de relatórios e recomendações: registros avulsos, pausas, cancelamentos e itens excluídos só entram em métricas cuja definição os inclui. Ex.: dose eventual pertence ao histórico, mas não deve alterar adesão/pontualidade de uma rotina agendada. Testar denominador, recortes temporais e regras de agregação; não inferir falta, atraso ou adesão de dados ausentes.
- **Teste de regressão:** dois clientes sintéticos alterando o mesmo registro e registros distintos, offline/reconexão, evento repetido/fora de ordem, exclusão/recriação/revínculo, troca de conta e divergência. Confirmar estados persistidos, contadores e UI, além do transporte.

## 11. Persistência e recuperação
- **Sintoma:** ajuste funciona até reiniciar, item aparece mas some após fechar, uma dose ou leitura é registrada parcialmente, migração perde campos, backup restaura estado incompleto ou dados antigos substituem os novos.
- **Como procurar no código:** gravações sem `await`, alterações em múltiplas chaves/tabelas sem transação ou mecanismo equivalente, inicialização com valores padrão que sobrescrevem dados existentes, migrações, codecs e operações concorrentes de salvar/restaurar.
- **Correção padrão:**
  - Em stores que alteram listas, estoque, saldo ou flags antes da escrita, exigir resultado de gravação confiável (inclusive retorno `false`, não só exceção) e preferir aplicar o estado em memória após o commit. Se houver atualização otimista, guardar snapshot/revisão e restaurar integralmente o estado anterior em falha, sem reverter uma alteração concorrente mais nova. Notificar a UI sobre rollback e não sinalizar sucesso parcial. Usar a autoridade transacional do armazenamento quando existir.
  - Separar dados duráveis de projeções/cache; confirmar sucesso só após o ponto de persistência previsto. Usar transações ou escrita atômica conforme o armazenamento. Se houver efeitos externos (alarme, notificação), torná-los recuperáveis e idempotentes sem prometer atomicidade de sistemas separados.
  - Versionar formatos/migrações, validar antes de substituir dados, preservar valores desconhecidos/legados quando o contrato exigir e manter recuperação segura. Nunca apagar armazenamento, alterar assinatura/identificador do app ou reinstalar como correção de rotina.
  - Preservar dados preenchidos em falhas e evitar gravações duplicadas ao tocar duas vezes; distinguir restauração, backup e sincronização. Não gravar secrets ou dados sensíveis em logs.
  - Não reutilizar IDs, chaves ou valores persistidos de enums antigos em novas funcionalidades; reservar os identificadores descontinuados, migrar explicitamente e tratar valores legados como neutros ou desconhecidos, sem alterar silenciosamente o significado dos dados.
  - Se `load()` falhar por dados ilegíveis ou incompletos, representar falha de carga explicitamente (ex.: `loadFailed`), impedir inicialização que sobrescreva com padrão vazio e bloquear escritas destrutivas até recuperação deliberada. Reiniciar não pode transformar falha de leitura em exclusão.
  - Distinguir arquivo ausente, chave invalidada, erro de integridade, acesso negado e conteúdo corrompido. Isolar o registro ilegível sem apagá-lo automaticamente; preservar o original protegido, oferecer recuperação ou reautenticação segura quando possível. Nunca contornar criptografia para recuperar acesso.
  - Definir o contrato de importações e lotes: quando a integridade exige atomicidade, rejeitar todo o lote sem gravar parcial. Quando itens independentes permitem recuperação parcial, isolar os inválidos, contabilizar e informar cada falha sem perder os válidos nem declarar sucesso integral.
- **Teste de regressão:** matar/reabrir o processo em pontos relevantes, simular falha entre gravações, atualizar a partir de fixture com dados antigos, restaurar, testar repetição de operação, integridade dos dados e retorno do fluxo real. Usar dados sintéticos, nunca limpar a instalação de uma pessoa para testar.

## 12. Memória, bateria e desempenho
- **Sintoma:** app fecha aleatoriamente, cresce o uso de RAM ao repetir a mesma tela, há travamentos ao rolar, imagens muito lentas, consumo alto de bateria ou requisições repetidas sem alteração.
- **Como procurar no código:** `AnimationController`, `TextEditingController`, `FocusNode`, `ScrollController`, `Timer.periodic`, subscriptions/listeners e `dispose`; decodificação de imagens grandes/arquivos inteiros, listas sem construção preguiçosa, chamadas HTTP dentro de `build`, buscas e animações fora do contexto de uso.
- **Correção padrão:**
  - Definir quem é dono de cada recurso e descartá-lo no momento correto, sem descartar objetos que pertencem a outro widget. Cancelar trabalho inútil ao sair; preservar somente atividades em segundo plano autorizadas e necessárias.
  - Usar dimensões de decodificação adequadas à exibição, cache com limite, listas lazy e leitura incremental de arquivos/imagens quando apropriado. Evitar manter várias cópias grandes em memória; não impor limite agregado arbitrário sem medir o cenário.
  - Em ZIP/CBZ ou anexos de imagem, validar cabeçalho, quantidade de entradas, dimensões e bytes por página antes da decodificação; controlar orçamento agregado de pixels/memória descomprimida conforme o dispositivo, com limites justificados pelo consumo real, não um teto arbitrário de tamanho do ZIP. Limpar apenas staging temporário próprio, não arquivos originais nem anexos válidos, antes de informar falta de espaço. Processar por páginas e proteger contra arquivos malformados e caminhos inseguros.
  - Deduplicar chamadas, reduzir rebuilds à parte afetada e medir antes de otimizar. Usar profiler/DevTools e cenários repetidos quando disponíveis; não atribuir fechamento a falta de RAM sem evidência nem matar processos do sistema indiscriminadamente.
  - Evitar I/O bloqueante, descompactação, cálculos e agregações pesadas na thread/isolate de UI. Usar APIs assíncronas para I/O e isolate/worker adequado para CPU intensiva, com cancelamento e limites; não mover trabalho trivial sem medir custo.
- **Teste de regressão:** repetir abertura/fechamento, scroll e troca de tema ou aba; medir frames, alocações, chamadas e memória com carga representativa. Testar arquivo grande e rede lenta; registrar dispositivo, cenário e limitações, sem inventar métricas.

## 13. Estados de falha e recuperação de UX
- **Sintoma:** spinner infinito, tela vazia indistinguível de erro, aviso de falha antes da busca terminar, botão sem resposta, formulário apagado após erro, retry gera duplicação ou erro de outro provedor oculta todos os resultados.
- **Como procurar no código:** `catch` vazio, fallback `[]` para qualquer exceção, loading sem finalização, permissões sem tratamento de recusa, retries automáticos sem limite, ações assíncronas habilitadas repetidamente e respostas parciais tratadas como sucesso completo.
- **Correção padrão:**
  - Diferenciar carregando, vazio real, offline/cache disponível, sucesso parcial, timeout, sem permissão, erro e cancelado. Manter dados úteis anteriores e indicar desatualização quando necessário; não transformar falha de rede em “não encontrado”.
  - Salvar/sincronizar/excluir exige proteção de reentrância na própria ação (por exemplo `_saving` ou conjunto de chaves ocupadas), inclusive teclado e callbacks nativos, e idempotência por intenção quando houver risco de reenvio. A identidade de uma tentativa nasce uma vez por intenção imutável, permanece no retry e muda apenas numa nova intenção; não usar a mesma chave para payloads diferentes.
  - Quando uma ação assíncrona está bloqueada, identificar a operação real em andamento (ex.: Sincronizando dados…) com feedback acessível. Se uma trava global/externa desabilitar o controle, explicar por que ele não pode ser usado e quando voltará, sem mostrar botões mortos.
  - Em listas longas, apresentar falha de refresh no topo e falha de paginação junto do rodapé/botão Carregar mais, mantendo a parte carregada quando ela continua autorizada. Evitar mensagem fora do campo de visão.
  - Manter modal e valores editados até confirmação de persistência; em falha, preservar todos os campos incluindo seleção e mostrar erro no próprio campo (`errorText` ou mensagem adjacente) quando for de entrada. Validar vazio, valores zero/negativos quando proibidos pelo domínio, decimais com vírgula/ponto conforme locale e datas aplicáveis; nunca depender só de aviso atrás do modal.
  - Botão/label de estado concluído (ex.: Tomado) não deve apagar histórico silenciosamente. Ação explícita de desfazer/editar/excluir, com confirmação proporcional quando afetar histórico, saldo, moedas ou estoque.
  - Mostrar mensagem perto da ação, com próximo passo possível. Oferecer tentativa novamente, cancelar ou continuar sem integração quando couber. Preservar campos, rolagem e escolhas; impedir envio duplicado e restaurar controles no término correto.
  - Timeout e retry com limites explícitos, respeitar cancelamento e idempotência; não repetir silenciosamente operações de escrita ambíguas. Não mostrar detalhes de exceção, tokens ou dados privados na UI comum.
  - Derivar ações disponíveis do mesmo estado real: não mostrar simultaneamente Entrar/Sair, habilitar ações que ainda não podem ser concluídas ou atribuir falha de rede à versão do app. Exigir confirmação proporcional para ações destrutivas e irreversíveis.
  - Verificar textos nos idiomas mantidos pelo projeto, nomes, pluralização, unidades, números, datas e versões consistentes entre telas; evitar strings técnicas ou órfãs que aparecem só em uma condição de falha.
  - Manter estabilidade visual durante carregamento e fim de cronômetros: preservar altura, espaçamento, foco e posição; placeholders estruturais leves (fora da árvore semântica quando apenas decorativos) podem substituir o conteúdo com indicador discreto. Ao chegar a zero, conservar a estrutura do cronômetro e rótulos com espaço reservado; usar números tabulares quando a fonte suportar. Não alterar direção de Flex ou inserir/remover componentes provocando salto de layout. A mensagem de conclusão continua acessível. Validar em tela estreita e texto ampliado, sem reservar espaço exagerado.
- **Teste de regressão:** sucesso, vazio, timeout, offline com/sem cache, permissão negada, erro parcial, cancelamento e retry. Conferir recuperação da UI e ausência de duplicação ou perda de dados.

---

## 14. Tarefas em segundo plano, continuidade e retries
- **Sintoma:** uma sincronização grande termina parcialmente sem avisar, a fila usa backoff mesmo quando há progresso, um erro transitório adia trabalho por dias, ou um job antigo continua após logout/cancelamento.
- **Como procurar no código:** agendadores nativos, Workers/WorkManager, timers, filas, paginação, retornos `success`/`retry`/`failure`, backoff, limites de execução e concorrência com ações da UI.
- **Correção padrão:**
  - Persistir cursor/checkpoint da operação. Encadear explicitamente trabalho restante quando houve progresso real, respeitando limites da plataforma; reservar retry com backoff, faixa aleatória quando cabível e limite para falhas transitórias recuperáveis. Nunca mascarar falha como sucesso só porque foi capturada.
  - Em jobs bidirecionais (`JobService`, WorkManager), não colocar `send()` e `receive()` no mesmo bloco em que falha transitória de envio impeça receber. Isolar os erros de cada direção, manter orçamento de tempo/cancelamento e permitir recebimento independente quando a sessão e a autorização seguem válidas. Se o protocolo exige causalidade/handshake, respeitar essa dependência; não receber após revogação nem reconhecer como enviado o que não foi confirmado. Registrar resultado parcial e manter o retry correspondente.
  - Não confundir trabalho periódico com push. WorkManager periódico e JobScheduler têm intervalo mínimo de 15 minutos e execução pode atrasar por Doze, bateria e restrições (ver [documentação Android sobre trabalho periódico](https://developer.android.com/develop/background-work/background-tasks/persistent/getting-started/define-work)). Sem push ou mecanismo autorizado equivalente, não prometer notificação imediata com app fechado. Testar app em segundo plano/fechado, tela bloqueada, espera inferior e superior ao intervalo, economia de bateria e reconexão; não tentar contornar as proteções do Android.
  - Classificar falhas permanentes (autorização revogada, dados inválidos), transitórias (rede/indisponibilidade) e cancelamento; atualizar estado e reagendar somente dentro do contrato autorizado. Não repetir operação irreversível sem idempotência.
  - Cancelar jobs incompatíveis e invalidar a geração de sessão ao sair, trocar conta ou cancelar. Impedir duplo clique e verificar escopo antes de efeitos e confirmação. Não confiar exclusivamente no cancelamento para bloquear uma resposta que já estava em trânsito.
- **Teste de regressão:** lote maior que uma janela de execução, progresso entre páginas, rede cai e volta, processo reinicia, logout durante execução e toque repetido. Verificar checkpoint, término, consumo limitado e ausência de gravações duplicadas/obsoletas.

## 15. Pipelines de CI e release
- **Sintoma:** CI verde sem artefato distribuível, release falha em verificação redundante após assinatura, manifesto aponta para APK inexistente ou se publica uma revisão diferente daquela testada.
- **Como procurar no código:** workflows de preparo, build, assinatura, publicação e mirror; condições `if`, dependências entre jobs, tags, changelog, metadados de versão, validação de APK/manifesto, serviços externos e caminhos de recuperação.
- **Correção padrão:**
  - Conferir pré-requisitos e artefatos esperados antes de abrir PR de release ou iniciar a publicação. Fixar o HEAD/revisão e validar compatibilidade, identidade do pacote, assinatura, versionCode, hash e origem. Publicar o artefato primeiro; só então anunciar versão/atualizador.
  - Identificar checks secundários instáveis e evitar depender de API anônima/rate limit quando há prova equivalente verificável no artefato/manifesto oficial. Usar fallback autorizado com a mesma garantia; nunca enfraquecer gates de segurança, assinatura, integridade, permissões ou publicação para “ficar verde”.
  - Distinguir skip intencional, falha, sucesso e publicação real. Examinar logs/artefatos da revisão certa. Não refazer builds só por falha de upload, quando o artefato original pode ser validado e recuperado; tornar a publicação idempotente.
  - Ao realinhar PRs paralelos com `main`, verificar se o sintoma já foi corrigido. Preservar o conjunto completo de invariantes (flush, release de lease, proteção da rota e sessão), evitar implementações duplicadas do mesmo fluxo e testar conflitos sobre a integração real. Revisar changelog para não duplicar entradas e conferir `git status` após `flutter pub get`: não commitar alterações incidentais de configuração, lockfile ou arquivos gerados fora da política do repositório.
  - Escolher a estratégia de merge de acordo com o contrato real do workflow: usar merge commit quando o pipeline precisa da ancestralidade ou do SHA aprovado no PR, e preservar a prova exigida. Não impor merge/squash/rebase globalmente nem assumir que o CI do PR comprova um HEAD diferente; revalidar alterações de conteúdo.
- **Teste de regressão:** fixture de pré-requisito faltante, rate limit temporário, hash/assinatura incorretos, artefato ausente, release parcial e reexecução da publicação. Nunca anunciar atualização sem confirmar o destino público ou canal autorizado. Consultar também o [kit de CI e release](../../../docs/ci-release-kit.md).

---
## 16. Filtros, seções derivadas e identidade de catálogo
- **Sintoma:** um item fica escondido em uma aba mas aparece fixado na mesma tela, o contador não corresponde ao conteúdo, filtros diferentes mostram a mesma obra em estados incompatíveis, ou ocultar temporariamente apaga preferências e anexos.
- **Como procurar no código:** `LibraryIndex`, listas/grades derivadas, seções fixadas, agrupamentos por tipo/status, badges e filtros calculados em caminhos separados; migração/normalização de IDs alternativos e legados.
- **Correção padrão:**
  - Definir o predicado de elegibilidade por tela/aba e aplicá-lo a todas as seções que a compõem, incluindo fixados, agrupamentos e contadores que representam aquela mesma seleção. Respeitar semânticas distintas quando o contador realmente representa um total mais amplo, deixando isso claro. Exemplo: quadrinhos Quero ler só na Lista, não no Início, mesmo que fixados.
  - Ocultar não é desfixar ou apagar uma preferência. Preservar identidade canônica, anexos, ordem, estado e histórico ao reconhecer formatos alternativos/legados de catálogo. Não criar nova obra nem fundir homônimos automaticamente para resolver incompatibilidade de formato.
- **Teste de regressão:** item presente em lista, fixado e agrupamento, mudança de status e filtro, reabertura/troca de aba e normalização de identidade legada. Verificar ausência/presença e contagens conforme cada tela, sem alteração indevida dos dados salvos.

---
## 17. Alarmes, notificações, ocorrências e fuso horário
- **Sintoma:** notificação exibe dados da ocorrência errada, adiar/dispensar marca dose como tomada, dose registrada cedo dispara alarme novamente, ação de notificação altera outro registro, ou o histórico aparece na data errada perto da meia-noite.
- **Como procurar no código:** IDs de agendamento/ocorrências e payloads de intents/notificações, snooze/dispensar/registrar, planejador que recalcula alarmes, timezone e conversões `DateTime`/`TZDateTime`, filtros por data e resolução de ações em app fechado.
- **Correção padrão:**
  - Em Android 8+ criar os canais necessários na inicialização ou fluxo de permissões, antes do primeiro evento, com IDs estáveis. Assim aparecem nos Ajustes e podem ser consultados; distinguir canal ainda ausente, canal desabilitado e permissão negada, sem recriar IDs para contornar a escolha do usuário.
  - Definir a visibilidade da tela bloqueada conforme privacidade e escolha da pessoa. `VISIBILITY_SECRET` oculta a notificação na tela bloqueada segura; quando a pessoa deseja receber aviso genérico, sem conteúdo sensível, avaliar `VISIBILITY_PRIVATE` com versão pública redigida e título genérico. Nunca mostrar nome, conteúdo íntimo, respostas, dose ou informação privada no bloqueio sem autorização; respeitar ajustes do canal/aparelho. Ver [documentação Android de notificações](https://developer.android.com/develop/ui/compose/notifications/create-notification). Testar canal registrado antes do primeiro aviso, bloqueio e desbloqueio, permissionamento e visibilidade real, sem inferir comportamento por mock.
  - Antes de exibir ou executar ação específica, validar identidade da ocorrência e vínculo ao registro, conta e agenda vigentes. Para ocorrência indisponível, mostrar estado neutro/acionável; jamais inventar dose ou horário. Adiar/dispensar e registrar conclusão são ações distintas. Se o sistema não pôde confirmar uma gravação, manter recuperação compatível com o estado real, sem afirmar conclusão.
  - Depois de registrar antecipadamente uma ocorrência válida, cancelar ou suprimir o alarme principal e os follow-ups **daquela identidade**, inclusive se o agendador recalcular; não desativar a rotina inteira ou a ocorrência do dia seguinte. Tratar cancelamento/alteração da agenda e reabertura com confirmação idempotente, respeitando autorização nativa.
  - Definir o que representa instante e o que representa dia civil/horário planejado; guardar a zona e os identificadores necessários para calcular o horário e exibir a data correta conforme o contrato do app. Considerar mudança de fuso, virada do dia, horário de verão onde existir, atraso e agendamento antecipado. Não alterar retrospectivamente o histórico só porque a zona mudou.
- **Teste de regressão:** ocorrência sintética com nome/dose fictícios, registro antecipado, adiamento/dispensa, toque na notificação com app frio e quente, cancelamento, mudança de horário e próxima ocorrência. Testar horário imediatamente antes/depois de 00:00, mudança de fuso e reconstrução do agendamento; confirmar que o histórico registra somente a ação explícita, sem recomendação médica ou geração de eventos fictícios em produção.

---
## 18. Autorização, cache privado e mudanças de escopo
- **Sintoma:** refresh apaga conteúdo permitido por falha transitória; dados de outro usuário ou grupo continuam visíveis após revogação; troca rápida de conta dispara uma rajada de requisições, ou a troca de filtro mantém dados do período anterior com rótulo novo.
- **Como procurar no código:** `statusCode == 401`/`403`, códigos de erro estruturados de endpoints `list`, `view`, feed, ranking e detail; caches de sessão/entidade/consulta, listeners de revisão de conta, geração e flags de autorização; loaders de período/aba.
- **Correção padrão:**
  - Usar um contrato consistente de códigos estruturados entre endpoints do mesmo domínio. Distinguir falha transitória, autorização efetivamente revogada, token expirado recuperável e sessão inválida. Em 401, usar fluxo de renovação previsto e bounded; se a sessão não for válida/recuperável, encerrar a sessão e invalidar os caches do escopo. Em 403 de perda/negação de acesso, invalidar imediatamente a projeção e impedir que dados antigos apareçam; nunca manter conteúdo privado sem autorização válida. Não transformar 403 genérico em permissão concedida nem usar cache para contornar o servidor.
  - Em falha transitória, preservar dados anteriores somente se ainda pertencerem à mesma sessão/conta, entidade e consulta verificadamente autorizadas. Mostrar aviso discreto e Tentar novamente. Ao sair, trocar conta ou confirmar revogação, interromper consultas do escopo antigo, limpar projeções privadas e invalidar cache; preservar histórico do armazenamento conforme contrato e consentimento, sem apagar dados locais legítimos para corrigir UI.
  - Listeners de revisão de sessão invalidam primeiro a exibição; disparar refetch por um fluxo deduplicado/coalescido de sessão estável. Não fazer chamadas em cada oscilação do listener. Rejeitar respostas antigas pela revisão/geração antes de servir ou gravar.
  - Ao mudar período, filtro ou entidade, mostrar loading/placeholder ou cache comprovadamente correspondente ao novo escopo. Nunca exibir os dados anteriores sob o rótulo novo; se forem oferecidos como referência temporária, devem ter identificação explícita e autorização válida.
- **Teste de regressão:** carregar dados em sessão A, simular refresh offline e 5xx, renovar token, negar acesso com 403 e trocar para sessão B durante request atrasado. Verificar se conteúdo permitido permanece só na falha transitória, se revogação oculta imediatamente os dados e se várias oscilações não causam refetch duplicado. Repetir a mudança rápida de período/aba respondendo fora de ordem e validar o rótulo, o conteúdo e a semântica.

---
## Regra de QA: evidência antes e depois

1. Identificar a condição real que produz o bug, a tela/fluxo e o comportamento esperado. Reproduzir no código anterior quando possível.
2. Criar um teste de regressão que falhe **pela causa correta** no código anterior e passe após a correção; usar mocks/dados sintéticos determinísticos. Não afrouxar assertions nem alterar a expectativa só para deixar o CI verde.
3. Verificar o fluxo afetado e as regressões adjacentes, incluindo tela estreita 320 dp, fonte 2×, temas claro/escuro, teclado, scroll e ciclo de vida quando aplicáveis. Cobrir as duas plataformas quando o app compartilha código Android/Web.
4. Registrar commit de referência, testes realmente rodados, resultado e o que falta validar no aparelho. Se não for possível reproduzir ou automatizar, documentar o bloqueio, a hipótese e um roteiro físico verificável; não apresentar análise estática ou CI verde como prova de teste físico.
   - Testar o app real, não uma árvore com `MediaQuery` externo que o `MaterialApp` substitui. Configurar tamanho e densidade do test view, escala de fonte e brilho pelo dispatcher/view suportados pela versão Flutter usada (ex.: `textScaleFactorTestValue`, `platformBrightnessTestValue` quando disponíveis); restaurar todos os overrides no teardown. Confirmar a escala e tema efetivamente vistos pela tela antes do teste.
   - Não usar `pumpAndSettle()` esperando animação indeterminada ou timer contínuo finalizar; avançar frames/durações específicas e conferir o efeito. Preferir seletores estáveis (`ValueKey`, rótulo semântico da ação), não ícones decorativos ou texto genérico. Reproduzir a interação real e o caso negativo.
   - Quando o CI exige fixtures isoladas e flags `--dart-define`, executar a mesma configuração compatível no preflight autorizado (por exemplo fixture de importação), sem usar conta/dados de produção ou alterar flags para mascarar falhas.
   - Para testes de widgets que chamam `MethodChannel` (alarm manager, timezone, widgets nativos), injetar interface/callback de teste ou registrar mock do canal pelo `TestDefaultBinaryMessengerBinding`, desmontando mocks no fim. Não deixar chamadas de plataforma reais travarem `FakeAsync`; exercitar a resposta de sucesso/erro e os efeitos esperados. Testes nativos/dispositivo continuam necessários para validar a integração real.
   - Rodar os comandos de formatação, análise e testes **definidos pelo repo**, por exemplo `dart format --output=none --set-exit-if-changed lib test`, `flutter analyze --no-pub` e `flutter test --no-pub` após o preflight. Usar flags como `--no-fatal-infos` apenas se o contrato do repositório já as adota; não alterar regras de análise para esconder regressões.
5. Reusar evidência do mesmo conteúdo; executar uma rodada de validação proporcional ao risco, conforme o preflight e o kit de CI do SDK, sem repetir builds ou gerar APK por mudança apenas documental.

### Formato do relatório de auditoria

Priorize problemas comprováveis, não uma lista de suspeitas como se fossem bugs confirmados. Para cada achado, informe:

- **Severidade:** Alta, Média ou Baixa, conforme o impacto real (por exemplo, perda de dados, segurança, bloqueio de fluxo ou acabamento).
- **Local:** caminho do arquivo, função e linha/revisão conferida.
- **Evidência:** reprodução, teste que falha, trecho curto de código ou log sanitizado.
- **Impacto:** quem é afetado, em qual condição e o que acontece.
- **Correção:** solução concreta, teste de regressão e resultado; indicar quando falta QA físico.

Se ainda não houver prova, registre como hipótese a confirmar, separada dos bugs reproduzidos. Se nada relevante for encontrado, diga o que foi efetivamente auditado e os limites da validação.
