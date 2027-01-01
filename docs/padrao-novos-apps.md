# Padrão para novos Miau Apps

Este é o checklist de arquitetura, UX e validação para novos apps e grandes
refatorações. Leia antes de criar a primeira tela ou configurar a distribuição.
Atualizado em 01/01/2027 a partir dos aprendizados do ecossistema.

Antes de definir os batches, aplique também a [skill Planejamento e entrega dos Miau Apps](../.agents/skills/planejamento-entrega-miau/SKILL.md): ela traz a matriz de aplicabilidade, critérios de aceite e requisitos complementares aprendidos no Miau Carro. Retome a mesma matriz antes da versão oficial.

**Não confunda padrão desejado com módulo pronto.** O SDK Flutter já oferece
tema, welcome, Conta Miau por adaptadores, registro de termos/privacidade,
cliente/UI de atualização e kit de CI. O pacote [`miau_core`](../packages/miau_core/README.md)
oferece as regras de mesclagem e de cache, sem I/O. As integrações específicas do dispositivo,
servidor, sincronização, push e ciclo de vida ainda precisam ser implementadas
e testadas no consumidor quando aplicáveis. Apps Kotlin, Java/WebView e outros
stacks seguem o mesmo contrato comportamental, sem importar Flutter.

## Antes de começar

- [ ] Ler [README](../README.md), este guia e o [kit de CI](ci-release-kit.md).
  Antes de implementar cada parte, ler a seção dela em
  [Padrões técnicos](padroes-tecnicos.md), com os erros já cometidos.
  Fixar um commit/tag revisado do SDK, compatível com as versões Flutter/Dart
  do app. Não copiar o código de outro app com seus identificadores, tokens
  ou configurações particulares; reutilizar módulos/adaptadores.
- [ ] Definir as plataformas reais (Android, Web/PWA, outras), o modo offline,
  identidade do pacote, fonte oficial da versão e integrações de fato necessárias.
  Não criar infraestrutura ou permissões que o produto não usa.
- [ ] Os apps com versão Android e Web devem publicar ambos a partir da mesma
  revisão de código quando houver alteração funcional compartilhada.
- [ ] Aplicar identidade visual Miau e crédito “Desenvolvido por: Clara Cavalcante”.
  Consulte a [galeria de referências](icones-miau.md): preserve a identidade
  própria de cada app, confira silhueta, máscaras e espaço livre.

## 1. Notificações

- [ ] Para apps com notificações, explicar o benefício no welcome ou na primeira
  ação relevante e pedir a autorização nativa. Se recusada, o app continua
  funcional; disponibilizar um caminho simples nos Ajustes, sem repetir
  incessantemente o diálogo.
- [ ] Categorias de notificações aplicáveis vêm habilitadas por padrão para
  novos usuários, após a permissão do sistema. Respeitar escolhas explícitas
  de usuários existentes e configurações do Android/iOS/navegador.
- [ ] Push social/convites/avisos relevantes deve funcionar com o app fechado
  quando instalado, autenticado e autorizado. Registrar/remover o token no
  ciclo correto da sessão; deduplicar e respeitar privacidade. Token trocado
  pelo sistema: [registrar em segundo plano](padroes-tecnicos.md#5-bateria-e-push).
- [ ] Tocar abre a tela correspondente, inclusive com o app frio, em outra
  aba ou retomado. Não gerar notificação redundante de treino/descanso quando
  a própria tela já está em primeiro plano. Avisos persistentes ficam na
  gaveta quando necessários, sem pop-up intrusivo.
- [ ] Testar permissão concedida/negada, categorias, primeiro plano,
  segundo plano, app fechado, expiração de token e destino ao tocar.
  PWA/iOS exigem validar suporte e instalação do site quando necessário;
  não prometer push para dispositivo não registrado. Não chamar teste
  simulado de teste físico.

- [ ] Na central de avisos, use uma mesma coluna de largura reservada para
  ícone/avatar, o mesmo recuo para título, descrição e data; ações não
  deslocam o começo do texto. Use a aparência comum para todos os tipos.
  Avisos agrupados não ficam presos acima dos mais recentes.
- [ ] Quando houver notificações lidas/não lidas, aplique a mesma cor de
  destaque apenas às não lidas. Abrir a gaveta não marca todas como lidas;
  abrir o aviso marca aquele evento/revisão. Conserve a leitura ao atualizar
  ou reordenar; um novo evento não herda indevidamente a marca de leitura.
  Se houver ordenação por data, indicador e rótulo devem mostrar a direção.
  Dispensar um aviso não apaga sua obra, tarefa ou histórico; resultados
  continuam acessíveis. Badge de contagem corresponde aos não lidos reais.

## 2. Conta Miau e dados

- [ ] Usar [Conta Miau](conta-miau.md) quando houver conta. Login Google e e-mail
  acessíveis no welcome e nos Ajustes, com visitante quando o produto permitir.
  Não confundir e-mail com identidade verificada; tratar retorno de OAuth,
  PKCE, recuperação de sessão e troca de conta.
- [ ] Aplicar [termos e privacidade](miau-privacy.md), sem confundir ciência
  do aviso com consentimentos opcionais. Minimizar dados; servidor valida
  identidade, acesso e isolamento de cada usuário.
- [ ] Sincronizar alterações automaticamente por registro/operação, com fila
  offline, deduplicação, revisão/versão de servidor e retomada ao voltar a ter
  internet. Não enviar/restaurar snapshot inteiro manualmente como único
  mecanismo de sincronização. Mesclar alterações independentes e não
  sobrescrever silenciosamente conflitos reais do mesmo registro.
  Campo ausente não é exclusão. Regras em [Sincronização](padroes-tecnicos.md#1-sincronização).
- [ ] Backup e restauração são recursos separados, não a sincronização.
  Se houver backup automático, definir intervalo, retenção, integridade e
  exclusão apropriados; não acumular arquivos indefinidamente. Separar
  metadados de grandes arquivos; armazenamento privado, URLs temporárias
  e escopo por usuário quando necessário.
- [ ] Validar dois clientes, alteração em ambos os sentidos, modo offline,
  retorno de rede, logout/troca de conta, conflito verdadeiro e restauração.
  Usar dados sintéticos e ambientes autorizados.

- [ ] Em catálogos e importações, separe identidade da obra de edição,
  plataforma ou fonte. Use identificadores oficiais e relações verificadas;
  título normalizado, autor e ano são evidência complementar, sem fundir
  homônimos, traduções, volumes, remakes ou DLC de forma automática.
  Ofereça revisão ao usuário só nos casos ambíguos, não duplique progresso,
  histórico, horas ou arquivos. Preserve escolhas anteriores; uma fonte
  indisponível não deve impedir acesso aos dados locais.

## 3. Atualização e publicação

- [ ] Usar [Atualização Android](miau-update.md). Ao abrir/retomar, consultar
  versão sem travar a tela, com cache, aviso discreto e changelog específico
  da versão; disponibilizar verificação manual nos Ajustes.
- [ ] Baixar APK dentro do app, mostrar progresso e abrir a confirmação
  nativa de instalação. Validar origem, pacote, versionCode, hash e
  certificado; não embutir chave ou token. Não instalar silenciosamente.
  Se a fonte for privada, usar canal de distribuição oficial autorizado
  (espelho público apenas dos APKs assinados, se escolhido pela dona).
- [ ] Publicação automatizada após revisão/mescla: tag estável, APK, checksum,
  release e só depois manifesto de versão. Versão instalada nunca deve
  apontar a um APK ainda não publicado. Changelog em português, útil e
  específico, sem herdar texto de upstream alheio.
- [ ] Em falha transitória, consultar/validar novamente com espera limitada.
  Recuperar o mesmo artefato assinado, comparar bytes/hash, não reconstruir
  ou publicar beta/debug como oficial. A etapa de publicação deve ser
  idempotente. Não alterar identidade do pacote, chave de assinatura,
  visibilidade de repositório ou billing para resolver falha.
- [ ] Reusar [kit de CI e release](ci-release-kit.md), reduzir reexecuções
  desnecessárias e conservar gates reais. Mudanças só de docs/CI não
  justificam novo APK. Validar URL final, tag, APK, feed público e versão Web
  quando existir; distinguir PR aprovado, mesclado e publicado.

## 4. Tela, energia e gestos

- [ ] Manter tela ligada só quando a função precisa (treino em andamento,
  contador, leitura, partida, conforme o caso), liberar ao pausar, mudar
  de tela ou ir para segundo plano. Não manter o aparelho acordado à toa.
- [ ] Em jogos/leitores que exigem gesto na borda, avaliar exclusão nativa
  temporária e modo imersivo, respeitando a navegação do Android.
  Ativar apenas na interação relevante, restaurar nos menus/pausa/saída
  e preservar saída acessível. Não bloquear globalmente gestos do sistema.
- [ ] Separar cronômetros da renderização: guardar horário de início/fim,
  preservar estado na navegação e recalcular ao voltar; não depender de
  ticks em segundo plano. Não reiniciar descanso só por navegar entre
  exercícios, por exemplo.
- [ ] Preferir cache com validade, deduplicar chamadas simultâneas e limitar
  lotes, retries e paginação. Não recarregar telas inteiras ao trocar abas;
  invalidar apenas dados alterados ([regras de cache](padroes-tecnicos.md#2-cache-de-catálogo)). Tarefas de atualização de clima e dados
  visuais rodam apenas em primeiro plano quando aplicável (clima: primeira
  consulta e no máximo uma vez por hora; sem consultas com app fechado).
  Trabalhos essenciais autorizados, como push ou backup programado,
  usam os mecanismos específicos e restrições de cada plataforma.
- [ ] Solicitar localização somente quando necessária, oferecer alternativa
  manual e não mostrar no card compartilhável sem escolha da pessoa.
  Não pedir permissões técnicas sem necessidade.
- [ ] Testar retorno de segundo plano, rotação, frequência de atualização,
  perda de foco e adaptação da UI. Medir consumo/chamadas quando relevante.

## 5. Interface e experiência

- [ ] Antes de criar, alterar ou auditar qualquer tela ou fluxo de interface, ler a [skill UX de uso real](../.agents/skills/ux-uso-real/SKILL.md) e aplicar o checklist de verificação ao fluxo real. Vale para todos os Miau Apps e plataformas, mesmo quando não importam o SDK Flutter. Não confundir guideline com componente implementado nem declarar teste físico sem evidência.

- [ ] Em apps Flutter/Dart, consultar a [skill Auditoria de bugs Flutter](../.agents/skills/auditoria-bugs-flutter/SKILL.md) ao auditar, revisar PRs ou corrigir telas e integrações. Verificar as classes de bugs aplicáveis e testar a regressão sem assumir que a presença de um padrão no código prova um defeito.

- [ ] Reusar paletas, Nunito/Quicksand, modo claro/escuro, welcome do SDK e os ícones
  oficiais específicos de cada app. Ícone de notificação Android monocromático quando
  necessário; barra de status com contraste. Não deixar marca do upstream.
- [ ] Tela limpa, elementos do mesmo tamanho quando forem equivalentes,
  ações secundárias em menus com rótulos claros, detalhes sob demanda,
  popups com altura/largura limitada e rolagem interna. Responsividade
  real para celular e desktop quando oferecidos.
- [ ] Botões e ações equivalentes nunca ficam colados: use o token `MiauSpacing.buttonGap` (8 dp) entre controles adjacentes e entre linhas; se a largura não comportar os rótulos, quebre em outra linha com o mesmo espaçamento (`MiauActionGroup`/`Wrap`). Separe grupos de ações por pelo menos 12 dp, preserve áreas de toque de 48 dp e não comprima os textos. Validar com fontes ampliadas, 320 dp, orientação e desktop.
- [ ] Automatizar o que não exige decisão; mensagens técnicas e avisos
  redundantes ficam fora da interface comum. Mostrar erro útil somente
  quando precisa de ação, com próxima etapa compreensível. Preservar
  controles de privacidade, permissões, confirmação de ações relevantes
  e opções de recuperação. Desfazer/confirmar quando o erro é fácil de
  cometer e difícil de reverter.
- [ ] Testar acessibilidade, tema claro/escuro, layouts estreitos e largos,
  scroll, estado vazio, loading, erro e navegação real. Imagens no
  [tamanho de uso](padroes-tecnicos.md#4-imagens). Usar captura ou
  interação de interface quando disponível; não inventar validação visual.

## 6. Acabamento e interação (contratos reutilizáveis)

- [ ] **Visual:** fundo sólido na paleta, sem degradê decorativo; tema claro/
  escuro segue a preferência do sistema por padrão e mantém contraste
  na barra de status e nos controles. Cards exportáveis podem herdar a
  paleta escolhida; não precisam ser idênticos à tela. Em desktop,
  aproveite a largura com colunas e alturas independentes sem vazios
  artificiais; em celular, reflow sem transbordar. Preserve layouts
  específicos por plataforma quando forem mais úteis.
- [ ] **Botões:** ações da mesma categoria têm tamanho, alinhamento,
  espaçamento e hierarquia equivalentes. Ícones de ação seguem o estilo
  do SDK; use rótulos/tooltip quando o sentido não for óbvio. O X do cabeçalho
  fecha sem alteração; ignorar, excluir e desfazer são ações separadas,
  rotuladas e confirmadas quando houver risco de perda. Não deixe texto
  ou outras ações colados ao botão principal.
- [ ] **Leitura e edição:** campo já preenchido é exibido como texto por
  padrão, não abre teclado até a pessoa tocar no lápis. Não repita
  informações em diferentes blocos; agrupe metadados em Mais detalhes.
  Ação primária visível, ações secundárias em menu de três pontos com
  ícone e nome; texto longo em popup com limites e scroll interno.
  Fechar/salvar retorna ao contexto anterior, sem recriar a tela.
- [ ] **Animação de gaveta:** títulos e cabeçalhos ficam estáveis;
  conteúdo expande/recolhe de verdade no layout, com movimento suave
  em ambas as direções. Não apenas aparece/desaparece ou desliza inteiro.
  Fechar por X, voltar, Escape ou selecionar item deve preservar transição
  quando aplicável; respeite redução de movimento, foco e toque.
- [ ] **Filtros:** combinar dimensões (status, tags, projeto/categoria,
  complexidade, pesquisa) sem resetar outra escolha involuntariamente.
  Contagens se recalculam no cliente a cada mudança; cada alternativa
  considera as outras dimensões e a pesquisa, sem restringir pela sua
  própria seleção. Mostre zero quando não houver resultado. Tags de
  status reutilizam exatamente a paleta dos badges; links/PRs e filtros
  sem estado ficam neutros. Conserve filtros e posição ao atualizar.
  Concluídos em gaveta separada quando útil; esconder grupo totalmente
  concluído da visão ativa sem perder histórico nem impedir sua consulta.
- [ ] **Atualizações de dados:** botão de recarregar e gesto de puxar
  quando apropriado; indicador de carregamento discreto e acessível.
  Use revisão/cursor para evitar refetch/re-render desnecessários.
  Atualize só conteúdo alterado, sem recriar gaveta, modal, scroll ou
  foco. Não pisque, não recarregue página inteira nem dispare trabalho
  de IA a cada atualização de dados. Confirmação de atualização some
  automaticamente; botão permanece. Erro acionável pode persistir.
- [ ] **Estados visuais:** hover (apenas mouse) usa contorno/realce
  distinto da cor reservada a não lidos, selecionados ou estados.
  Toque e teclado têm feedback próprio, foco visível e área adequada.
  Tooltip com texto centralizado, paleta Miau, formato de balão,
  posicionamento perto da ação, hover/foco no desktop e toque no celular.
  Links identificáveis, contraste e ação explícita no toque; não
  depender exclusivamente de cor.
- [ ] **Sobreposições:** avisos, popups, tooltips de erro e confirmação
  aparecem acima do conteúdo que os originou, nunca atrás de modal,
  sheet ou card. Popups com altura limitada e conteúdo scrollável;
  evitar duplicar avisos técnicos e notificações nativas desnecessárias
  quando a pessoa já está no contexto.
- [ ] **Mídia e busca:** miniaturas proporcionais, nítidas no tamanho de
  exibição e ampliáveis; manter scroll estável durante carregamento.
  Onde a função permite imagem personalizada, oferecer galeria, colar
  da área de transferência e arrastar no desktop, com preview e
  formatos validados; preservar dados até confirmação. Busca por título
  deve tolerar acentos, pontuação, títulos alternativos/sufixos de série
  e idioma, sem apagar parênteses que integram o título. Exibir fonte,
  autor, ano e edição quando disponíveis, sem inventar metadados.
- [ ] **Progresso e histórico:** operações demoradas têm progresso
  agregado, retomada e feedback discreto, sem repetir chamadas ou avisos.
  Histórico representa dados reais do evento e preserva os valores
  daquela sessão; alterações futuras não sobrescrevem registros passados.
  Ofereça desfazer, editar retroativamente ou confirmação quando a
  mudança de estado puder acontecer por toque acidental.
- [ ] **Validação:** cada interação acima precisa de testes direcionados
  e, quando cabível, conferência real em PC e celular, tema claro/escuro,
  fonte ampliada, scroll, foco e acessibilidade. Agrupe feedbacks
  relacionados em um PR e documente aprendizados úteis no SDK sem
  replicar peculiaridades ou dados privados de um app.

## Ordem para evoluir o SDK

1. Atualizador, contrato de distribuição e recuperação de releases estáveis:
   consolidar os adaptadores Android e as verificações comuns, sem migrar
   pendências silenciosamente nos consumidores.
2. Notificações: contratos de permissão, categorias, roteamento, registro e
   comportamento foreground/background.
3. Conta Miau: regras de mesclagem já no `miau_core`; faltam o contrato de
   sincronização incremental, a fila e o backup
   separado, preservando identidade e dados por app.
4. Ciclo de vida, gestos, tela ligada, cronômetros e economia de rede/bateria.
5. Componentes de interface responsivos, confirmação/desfazer e acabamento.

A implementação destes módulos é um trabalho separado. Ao criar um novo app,
marque cada item como implementado, não aplicável (com razão) ou pendente;
não declare que importar o SDK garante o checklist inteiro.
