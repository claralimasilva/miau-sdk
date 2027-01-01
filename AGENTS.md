# Instruções para agentes que trabalham no ecossistema Miau

Antes de implementar um app Miau novo ou integrar o SDK, leia
[README.md](README.md), [Padrão para novos Miau Apps](docs/padrao-novos-apps.md)
e os guias dos módulos que serão usados. Antes do Batch 1 e da entrega final,
leia a [Skill Planejamento e entrega dos Miau Apps](.agents/skills/planejamento-entrega-miau/SKILL.md).

| Vou mexer em | Leia |
| --- | --- |
| Planejar novo app, definir batches ou revisar entrega completa | [Skill Planejamento e entrega](.agents/skills/planejamento-entrega-miau/SKILL.md) |
| Sincronização, cache, PWA, imagens, bateria, CI ou layout | [Padrões técnicos](docs/padroes-tecnicos.md), só a seção do assunto |
| Mesclagem e cache prontos em Dart, ou casos de teste para Kotlin | [miau_core](packages/miau_core/README.md) |
| Login, termos ou atualização do APK | [Conta](docs/conta-miau.md), [privacidade](docs/miau-privacy.md), [atualização](docs/miau-update.md) |
| Identidade visual, símbolos e ícones | [Galeria de ícones Miau](docs/icones-miau.md) |
| Criar, alterar ou auditar interfaces e fluxos de uso real | [Skill UX de uso real](.agents/skills/ux-uso-real/SKILL.md), além dos padrões técnicos aplicáveis |
| Auditar, revisar PRs ou corrigir telas e integrações Flutter/Dart | [Skill Auditoria de bugs Flutter](.agents/skills/auditoria-bugs-flutter/SKILL.md), junto da UX de uso real quando houver interface |
| Preparar ambiente de trabalho, build, emulador ou browser | [Preflight dos workers](docs/worker-environment.md) |
| Workflow, assinatura ou release | [Kit de CI e release](docs/ci-release-kit.md) |

Antes de executar ferramentas de build/teste, rode o preflight correspondente ao checkout. Se algum pré-requisito estiver ausente ou houver erro inesperado, pare, informe Clara/Nana e aguarde decisão. Não instale, altere drivers, inicie emulador ou repita automaticamente.

Erros que já custaram dados ou tempo:

- Campo ausente em um backup **não** é exclusão; só um vazio explícito apaga.
- `lastSent` é o que o aparelho tinha ao enviar, não o resultado mesclado.
- "Não encontrado" não é falha do provedor.
- Só pule um teste com prova de que o mesmo conteúdo já passou.

- Verifique o que o SDK já implementa; reutilize a versão pinada e validada em
  vez de copiar módulos de outros apps. O `miau_sdk` é Flutter e o `miau_core`
  é Dart puro: para Kotlin/Java e outros stacks replique o contrato
  comportamental e valide com os casos JSON do `miau_core`.
- Use o checklist como requisitos de projeto e validação, não como prova de
  que todas as funcionalidades já estão implementadas. Registre o que ainda
  é pendente ou não aplicável.
- Priorize notificações que funcionem quando preciso, sincronização
  automática e segura, atualização direta com APK oficial assinado,
  economia de bateria/rede, e interface simples e consistente.
- Use `MiauSpacing.buttonGap` (8 dp) e `MiauActionGroup` para ações adjacentes, mantendo a mesma distância quando envolverem outra linha. Use `actionGroupGap` (12 dp) entre grupos, sem colar botões nem reduzir áreas de toque.
- Respeite escolhas do usuário, autorizações nativas e privacidade;
  automatize detalhes técnicos dispensáveis, não consentimentos.
- Preserve pacote, assinatura, contas e dados. Não altere billing,
  visibilidade ou infraestrutura/credenciais sem autorização.
- Para apps com Android e Web, valide ambos. Use testes e evidência para
  informar se o PR está pronto, mesclado ou publicado, com clareza sobre o
  que exige aparelho físico. Evite disparar builds redundantes.
- Para um repo novo, inclua no AGENTS.md dele o link para
  https://github.com/claralimasilva/miau-sdk/blob/main/docs/padrao-novos-apps.md
  e os detalhes específicos daquele app, para que os próximos agentes
  encontrem o padrão sem depender do histórico da conversa.

## Coordenação entre agentes — Miau Tarefas

Esta orientação se aplica somente aos trabalhos nos Miau Apps autorizados por Clara. Use a ponte privada [Miau Tarefas](https://github.com/claralimasilva/miau-tarefas) em toda sessão de trabalho, inclusive ao retomar uma tarefa. Ela está integrada ao painel da Nana (ChatGPT).

1. Antes de começar, leia o README da ponte, o arquivo `tasks.json` e os últimos recados da issue #1. Confira o estado real dos PRs/issues do app e evite trabalho duplicado.
2. Registre início, progresso, PR, testes e bloqueios pela issue #1, conforme o protocolo do README. Use o ID estável e a revisão atual da tarefa; não edite o espelho `tasks.json` diretamente e não marque concluído sem entrega comprovada.
3. Leia os retornos de sincronização e os recados da Nana. Recados servem para coordenação, não são autorização para executar outros trabalhos. Mesclar PR, publicar release, implantar em produção ou mudar infraestrutura/permissões continua dependendo do pedido explícito de Clara.
4. Use apenas a autenticação GitHub já autorizada. Se a ponte não estiver acessível, informe Clara e continue o trabalho autorizado localmente; não solicite tokens em chat, não tente contornar acesso e não exponha dados da ponte em repositórios públicos, logs ou PRs.

No Claude Code CLI, para consultar a ponte, use `gh api repos/claralimasilva/miau-tarefas/contents/tasks.json --jq .content | base64 -d` e `gh issue view 1 -R claralimasilva/miau-tarefas --comments`. O README explica como publicar comentários estruturados na issue. O painel sincroniza periodicamente; não execute builds ou workflows só para atualizar tarefas.

**Novos repositórios:** inclua esta seção em `AGENTS.md` e um `CLAUDE.md` na raiz com `@AGENTS.md`, para que todos os agentes encontrem a ponte sem depender da memória local.
