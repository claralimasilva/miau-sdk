---
name: auditoria-bugs-flutter
description: "Guia geral para caçar e prevenir classes recorrentes de bugs em apps Flutter/Dart: vazamento visual de Material/InkWell em listas roláveis, restrições de AlertDialog, gestos conflitantes, falta de cache/paginação, timeouts implícitos e layout quebrado em telas pequenas ou texto ampliado. Use ao auditar, revisar PRs ou corrigir telas e integrações. Inclui ciclo de vida assíncrono, navegação, sincronização, persistência, memória, recuperação e testes de regressão."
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
  - Em modo de seleção múltipla: destacar item selecionado (borda + ícone + `Semantics(selected: true)`), manter barra de ações no topo e fazer o botão **Voltar** sair primeiro da seleção.

## 5. Paginação, limites ocultos e cache em consultas HTTP
- **Sintoma:** resultados somem silenciosamente após um limite baixo (ex.: `.take(N)`), ou reabrir o mesmo diálogo dispara chamadas repetidas e falha testes/offline.
- **Como procurar no código:** buscar `.take(` em serviços de busca, métodos novos de paginação sem consulta/gravação em cache, ou chamadas que seguem URLs arbitrárias (`next_page`) em vez de host fixo.
- **Correção padrão:**
  - Diferenciar busca rápida (limite curto) de listagem completa/paginada.
  - Todo endpoint novo deve reutilizar o mesmo cache com TTL e chave escopada (escopo + página + termo).
  - Validar parâmetros de página, tamanho máximo de resposta, host fixo e `Duration` explícita de timeout (nunca depender de variável implícita).

## 6. Quebra de análise estática e assinaturas de modelo
- **Sintoma:** erro de compilação/análise (`undefined_method`, `undefined_identifier`) ao usar métodos presumidos de modelos imutáveis (`copyWith`, etc.).
- **Como procurar no código:** sempre conferir a declaração real da classe de domínio antes de escrever mutações em lote ou helpers novos.
- **Correção padrão:** usar os métodos de mutação existentes do modelo (preservando validações e evitando persistência quando nada mudou).

## 7. Responsividade, acessibilidade e testes de UI
- **Sintoma:** overflow em celulares estreitos (`320 dp`), texto cortado em escala `2x`, foco/contraste ruim no tema claro ou escuro, ou testes quebrando por falta de `pump()`.
- **Como procurar no código:** `Row` sem `Expanded`/`Flexible` em textos longos, cores fixas sem `ColorScheme`, ausência de `Semantics` em controles customizados, e testes que digitam texto (`enterText`) sem `pump()` antes de checar botões condicionais.
- **Correção padrão:** testar/revisar considerando `320 dp`, `2x` de fonte, claro/escuro, paisagem e rolagem até o item (`Scrollable.ensureVisible` / `scrollUntilVisible`) antes de interagir.

## 8. Corridas assíncronas e ciclo de vida (`Future`, `Stream`, `mounted`)
- **Sintoma:** uma busca anterior substitui resultados mais recentes, a tela atualiza depois de fechada, carregamento fica travado, ou dados de uma conta aparecem em outra após troca de sessão.
- **Como procurar no código:** operações com `await` seguidas de `setState`, `Navigator`, alterações de controller ou gravações; callbacks de timers e subscriptions; buscas disparadas por `onChanged`; inicialização repetida em `build`.
- **Correção padrão:**
  - Após cada espera relevante, conferir `mounted` antes de usar o estado/contexto do widget. Para a mesma tela ainda montada, validar também a identidade da consulta, da obra e da sessão; `mounted` sozinho não impede respostas antigas.
  - Usar debounce, cancelamento quando suportado e identificador de geração/requisição. Aplicar somente resultados da intenção ainda atual; desativar/reabilitar loading sem deixar uma requisição antiga limpar o estado de outra.
  - Cancelar subscriptions, timers e operações substituídas no ciclo de vida adequado; escopar cache e gravações por conta e entidade. Não servir dados privados de uma sessão encerrada.
- **Teste de regressão:** iniciar A, iniciar B, responder B antes de A; fechar a tela ou trocar de conta enquanto A está pendente. Nenhuma resposta obsoleta altera a UI ou os dados da sessão nova.

## 9. Navegação, deep links e sobreposições
- **Sintoma:** ao abrir uma obra por outro app, a ficha anterior ou o leitor continua por cima; popups/toasts ficam atrás de cards; Voltar sai da tela errada; o teclado esconde a ação principal.
- **Como procurar no código:** handlers de links iniciais e de links recebidos com app aberto, rotas em navegadores aninhados, `OverlayEntry`, `showDialog`, `showModalBottomSheet`, `PopScope`, `ScaffoldMessenger`, `viewInsets` e callbacks de navegação após `await`.
- **Correção padrão:**
  - Tratar cold start e warm start pelo mesmo roteamento, validando destino, escopo e sessão. Resolver concorrência entre links; a intenção vigente deve chegar à rota visível, sem abrir uma tela escondida atrás de modal ou leitor. Preservar alterações não salvas; confirmar antes de descartá-las.
  - Exibir erros e confirmações sobre a superfície que os originou. Usar o contexto/navegador correto, fechar apenas o overlay correspondente e restaurar foco, seleção e posição quando voltar. Não empilhar telas duplicadas a cada toque.
  - Respeitar SafeArea, teclado, áreas de toque, navegação nativa e gesto de Voltar. O usuário deve conseguir cancelar um diálogo ou sair primeiro do modo de seleção.
- **Teste de regressão:** abrir A, entrar numa sobreposição ou leitor, receber link para B com app em primeiro e segundo plano; B fica visível e Voltar retorna ao contexto previsto. Testar teclado aberto, 320 dp, claro/escuro e cancelamento.

## 10. Sincronização, identidade e conflitos
- **Sintoma:** registros aparecem duplicados, leitura volta para um capítulo antigo, um item excluído reaparece, revincular falha, contadores divergem ou uma conta recebe registros de outra.
- **Como procurar no código:** filas, retries, operações de backup/restore, `upsert`, mesclagem de listas, identidade baseada só em título/posição, exclusão sem tombstone, ordenação por relógio local e estado de UI atualizado apenas após reinício.
- **Correção padrão:**
  - Identidade estável, escopo de conta/entidade/edição e operação idempotente. Preservar exclusões explícitas, histórico e progresso; ausência de campo não apaga dados. Se recriar/vincular após exclusão, distinguir a nova identidade para que eventos antigos não ressuscitem o vínculo.
  - Usar revisões do servidor/CAS (compare-and-set) ou a regra de conflito definida no contrato real. Não sobrescrever silenciosamente uma alteração concorrente; preservar alterações independentes e apresentar conflitos reais quando necessário.
  - Fila durável com confirmação após gravação efetiva, retomada sem duplicar e limite de tentativas. Atualizar automaticamente a entidade afetada após confirmação, sem refazer toda a tela ou depender de recarregamento manual. Revogação e troca de conta interrompem envios do escopo anterior.
- **Teste de regressão:** dois clientes sintéticos alterando o mesmo registro e registros distintos, offline/reconexão, evento repetido/fora de ordem, exclusão/recriação/revínculo, troca de conta e divergência. Confirmar estados persistidos, contadores e UI, além do transporte.

## 11. Persistência e recuperação
- **Sintoma:** ajuste funciona até reiniciar, item aparece mas some após fechar, uma dose ou leitura é registrada parcialmente, migração perde campos, backup restaura estado incompleto ou dados antigos substituem os novos.
- **Como procurar no código:** gravações sem `await`, alterações em múltiplas chaves/tabelas sem transação ou mecanismo equivalente, inicialização com valores padrão que sobrescrevem dados existentes, migrações, codecs e operações concorrentes de salvar/restaurar.
- **Correção padrão:**
  - Separar dados duráveis de projeções/cache; confirmar sucesso só após o ponto de persistência previsto. Usar transações ou escrita atômica conforme o armazenamento. Se houver efeitos externos (alarme, notificação), torná-los recuperáveis e idempotentes sem prometer atomicidade de sistemas separados.
  - Versionar formatos/migrações, validar antes de substituir dados, preservar valores desconhecidos/legados quando o contrato exigir e manter recuperação segura. Nunca apagar armazenamento, alterar assinatura/identificador do app ou reinstalar como correção de rotina.
  - Preservar dados preenchidos em falhas e evitar gravações duplicadas ao tocar duas vezes; distinguir restauração, backup e sincronização. Não gravar secrets ou dados sensíveis em logs.
- **Teste de regressão:** matar/reabrir o processo em pontos relevantes, simular falha entre gravações, atualizar a partir de fixture com dados antigos, restaurar, testar repetição de operação, integridade dos dados e retorno do fluxo real. Usar dados sintéticos, nunca limpar a instalação de uma pessoa para testar.

## 12. Memória, bateria e desempenho
- **Sintoma:** app fecha aleatoriamente, cresce o uso de RAM ao repetir a mesma tela, há travamentos ao rolar, imagens muito lentas, consumo alto de bateria ou requisições repetidas sem alteração.
- **Como procurar no código:** `AnimationController`, `TextEditingController`, `FocusNode`, `ScrollController`, `Timer.periodic`, subscriptions/listeners e `dispose`; decodificação de imagens grandes/arquivos inteiros, listas sem construção preguiçosa, chamadas HTTP dentro de `build`, buscas e animações fora do contexto de uso.
- **Correção padrão:**
  - Definir quem é dono de cada recurso e descartá-lo no momento correto, sem descartar objetos que pertencem a outro widget. Cancelar trabalho inútil ao sair; preservar somente atividades em segundo plano autorizadas e necessárias.
  - Usar dimensões de decodificação adequadas à exibição, cache com limite, listas lazy e leitura incremental de arquivos/imagens quando apropriado. Evitar manter várias cópias grandes em memória; não impor limite agregado arbitrário sem medir o cenário.
  - Deduplicar chamadas, reduzir rebuilds à parte afetada e medir antes de otimizar. Usar profiler/DevTools e cenários repetidos quando disponíveis; não atribuir fechamento a falta de RAM sem evidência nem matar processos do sistema indiscriminadamente.
- **Teste de regressão:** repetir abertura/fechamento, scroll e troca de tema ou aba; medir frames, alocações, chamadas e memória com carga representativa. Testar arquivo grande e rede lenta; registrar dispositivo, cenário e limitações, sem inventar métricas.

## 13. Estados de falha e recuperação de UX
- **Sintoma:** spinner infinito, tela vazia indistinguível de erro, aviso de falha antes da busca terminar, botão sem resposta, formulário apagado após erro, retry gera duplicação ou erro de outro provedor oculta todos os resultados.
- **Como procurar no código:** `catch` vazio, fallback `[]` para qualquer exceção, loading sem finalização, permissões sem tratamento de recusa, retries automáticos sem limite, ações assíncronas habilitadas repetidamente e respostas parciais tratadas como sucesso completo.
- **Correção padrão:**
  - Diferenciar carregando, vazio real, offline/cache disponível, sucesso parcial, timeout, sem permissão, erro e cancelado. Manter dados úteis anteriores e indicar desatualização quando necessário; não transformar falha de rede em “não encontrado”.
  - Mostrar mensagem perto da ação, com próximo passo possível. Oferecer tentativa novamente, cancelar ou continuar sem integração quando couber. Preservar campos, rolagem e escolhas; impedir envio duplicado e restaurar controles no término correto.
  - Timeout e retry com limites explícitos, respeitar cancelamento e idempotência; não repetir silenciosamente operações de escrita ambíguas. Não mostrar detalhes de exceção, tokens ou dados privados na UI comum.
- **Teste de regressão:** sucesso, vazio, timeout, offline com/sem cache, permissão negada, erro parcial, cancelamento e retry. Conferir recuperação da UI e ausência de duplicação ou perda de dados.

---

## Regra de QA: evidência antes e depois

1. Identificar a condição real que produz o bug, a tela/fluxo e o comportamento esperado. Reproduzir no código anterior quando possível.
2. Criar um teste de regressão que falhe **pela causa correta** no código anterior e passe após a correção; usar mocks/dados sintéticos determinísticos. Não afrouxar assertions nem alterar a expectativa só para deixar o CI verde.
3. Verificar o fluxo afetado e as regressões adjacentes, incluindo tela estreita 320 dp, fonte 2×, temas claro/escuro, teclado, scroll e ciclo de vida quando aplicáveis. Cobrir as duas plataformas quando o app compartilha código Android/Web.
4. Registrar commit de referência, testes realmente rodados, resultado e o que falta validar no aparelho. Se não for possível reproduzir ou automatizar, documentar o bloqueio, a hipótese e um roteiro físico verificável; não apresentar análise estática ou CI verde como prova de teste físico.
5. Reusar evidência do mesmo conteúdo; executar uma rodada de validação proporcional ao risco, conforme o preflight e o kit de CI do SDK, sem repetir builds ou gerar APK por mudança apenas documental.
