# Instruções para agentes que trabalham no ecossistema Miau

Antes de implementar um app Miau novo ou integrar o SDK, leia
[README.md](README.md), [Padrão para novos Miau Apps](docs/padrao-novos-apps.md)
e os guias dos módulos que serão usados.

| Vou mexer em | Leia |
| --- | --- |
| Sincronização, cache, PWA, imagens, bateria, CI ou layout | [Padrões técnicos](docs/padroes-tecnicos.md), só a seção do assunto |
| Mesclagem e cache prontos em Dart, ou casos de teste para Kotlin | [miau_core](packages/miau_core/README.md) |
| Login, termos ou atualização do APK | [Conta](docs/conta-miau.md), [privacidade](docs/miau-privacy.md), [atualização](docs/miau-update.md) |
| Workflow, assinatura ou release | [Kit de CI e release](docs/ci-release-kit.md) |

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
