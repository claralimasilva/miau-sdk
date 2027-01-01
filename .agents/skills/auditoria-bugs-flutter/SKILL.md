---
name: auditoria-bugs-flutter
description: Guia geral para caçar e prevenir classes recorrentes de bugs em apps Flutter/Dart: vazamento visual de Material/InkWell em listas roláveis, restrições de AlertDialog, gestos conflitantes, falta de cache/paginação, timeouts implícitos e layout quebrado em telas pequenas ou texto ampliado. Use ao auditar, revisar PRs ou corrigir telas e integrações.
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
      child: ListView.builder(...),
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
  - Quando um widget filho já detém o gesto e um recurso interno, usar um `InheritedWidget` interceptor ou callback explícito em vez de empilhar outro detector.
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
