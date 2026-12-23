# Padrão para novos Miau Apps

Este é o checklist de arquitetura, UX e validação para novos apps e grandes
refatorações. Leia antes de criar a primeira tela ou configurar a distribuição.
Atualizado em 22/12/2026 a partir dos aprendizados do ecossistema.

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
