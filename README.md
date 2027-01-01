# Miau SDK

Fundação Flutter para criar e manter os apps Miau. Use só as peças de que cada app precisa: tema, abertura, Conta Miau, documentos e atualizações. O SDK não substitui as telas, as regras nem os dados de cada app.

## O que fica em cada camada

| No SDK | No app consumidor |
| --- | --- |
| Paletas, tipografia Nunito e Quicksand, welcome configurável | Identidade visual, telas e navegação |
| Fluxo de Conta Miau pelos adaptadores do app | Supabase já configurado, redirects, sessão, backups e dados locais |
| Registro por versão dos termos e da ciência do aviso de privacidade | Textos e links, armazenamento, bases legais e consentimentos específicos |
| Checagem de atualização, com regras de versão e destino | Canal de distribuição, endpoint, APK assinado e interface de confirmação |

Importar o SDK não inicia login, abre links, faz chamadas de rede ou altera arquivos. Ative os módulos explicitamente.

## Usar em um app novo

**Antes de começar:** leia o [checklist de padrões para novos Miau Apps](docs/padrao-novos-apps.md), a [skill de planejamento e entrega](.agents/skills/planejamento-entrega-miau/SKILL.md) e as [instruções para agentes](AGENTS.md). Inclua a referência no `AGENTS.md` do novo repositório. O checklist também distingue os módulos já disponíveis dos contratos que ainda precisam de implementação no consumidor.

O SDK usa o [Material separado do Flutter 3.50](https://docs.flutter.dev/release/breaking-changes/material-ui-and-cupertino-ui). O app consumidor deve declarar `material_ui` para os próprios imports; apps legados não devem misturar os dois tipos de tema.

Depois da revisão, adicione o pacote apontando para um commit ou tag que você tenha testado. Não dependa de `main` para builds de produção.

```yaml
dependencies:
  material_ui: 1.0.0
  miau_sdk:
    git:
      url: https://github.com/claralimasilva/miau-sdk.git
      ref: <commit-ou-tag-validado>
```

```dart
import 'package:material_ui/material_ui.dart';
import 'package:miau_sdk/miau_sdk.dart';

MaterialApp(
  theme: miauTheme(Brightness.light),
  darkTheme: miauTheme(Brightness.dark),
  home: MiauWelcome(
    title: 'Bem-vinda ao seu espaço Miau',
    description: 'Você pode começar sem conta.',
    primaryAction: MiauWelcomeAction(
      label: 'Começar',
      onPressed: abrirPaginaInicial,
    ),
  ),
);
```

`MiauPalette.neutral` oferece a paleta neutra. `useBundledFonts: false` mantém fontes locais declaradas pelo app. A tela aceita ações secundárias e links de termos/privacidade, sem fazer login nem guardar dados. Conecte autenticação e aceite pelos módulos opt-in, sem trocar a sessão nem o armazenamento existentes.

## Guias dos módulos

- [Planejamento e entrega dos Miau Apps](.agents/skills/planejamento-entrega-miau/SKILL.md): checklist obrigatório antes do Batch 1 e da auditoria final, com requisitos de base (visual, temas, conta, backup, release) e automações específicas do domínio. Não é módulo de runtime.

- [UX de uso real](.agents/skills/ux-uso-real/SKILL.md): referência comum obrigatória para criar, alterar ou auditar interfaces dos Miau Apps (Flutter, Kotlin, Web, extensões e outras plataformas). É uma skill reutilizável por agentes; não é um módulo de runtime. Ao trabalhar em outro repositório, leia o arquivo do SDK antes de mudar a interface.

- [Auditoria de bugs Flutter/Dart](.agents/skills/auditoria-bugs-flutter/SKILL.md): checklist obrigatório nas revisões de PRs, telas, diálogos, sheets e integrações Flutter/Dart, em conjunto com a UX de uso real e os padrões técnicos. Use os itens aplicáveis e registre testes de regressão e limitações.

- [Referências de ícones Miau](docs/icones-miau.md): sete launchers oficiais para orientar novas identidades, sem copiar os ícones existentes.

- [Conta Miau](docs/conta-miau.md): ligar o SDK ao cliente de sessão que o app já usa.
- [Termos de Uso e Aviso de Privacidade](docs/miau-privacy.md): registrar versões, separar ciência de privacidade de consentimentos opcionais e preservar o modo visitante.
- [Atualizações Android](docs/miau-update.md): escolher um canal, validar as versões e oferecer um download explícito.
- [Padrões técnicos](docs/padroes-tecnicos.md): sincronização, cache, PWA, imagens, bateria, CI e layout, com o equivalente em Kotlin.
- [miau_core](packages/miau_core/README.md): pacote separado, em Dart puro, com regras de mesclagem e de cache.
- [Teste de integração](test/sdk_consumer_test.dart): os módulos funcionando juntos com serviços simulados, sem rede ou conta real.

## Adotar em apps existentes

Comece pelo visual ou pela tela de abertura. Habilite um módulo por vez, mantenha as chaves de armazenamento e callbacks existentes e valide entrar por Google e e-mail, continuar sem conta, recuperação e restauração de backup. Para reverter, volte ao commit pinado anterior sem apagar os dados. Nenhum aplicativo consumidor é migrado ao adotar este PR do SDK.

A checagem de atualização é separada do build e da publicação. Gere o manifesto de versão e hospede os APKs no canal correspondente e mantenha estáveis o identificador Android e a assinatura. Um repositório privado precisa de acesso autorizado; não embuta credenciais no app nem habilite instalação silenciosa.

## Validar

Flutter **3.50.3** e Dart **3.14.3**:

```sh
flutter pub get
dart format --output=none --set-exit-if-changed lib test
flutter analyze --no-pub
flutter test --no-pub
```

[Auditoria e plano de migração](docs/batch-0-auditoria.md)

Desenvolvido por: Clara Cavalcante

Uma atualização do SDK não chega sozinha aos usuários: atualize o pin de cada app e publique uma versão nova desse app depois de testar.

### Ambientes dos workers

Antes de implementar ou testar, confira o [preflight de ambiente](docs/worker-environment.md): versões por repositório, ferramentas instaladas, emulador e navegador somente quando necessários. O preflight é leitura apenas e não instala componentes.

### Kit de CI e release

Veja [o piloto de qualidade Flutter e a lista de verificações de release](docs/ci-release-kit.md).
O workflow comum não publica APK nem substitui as verificações próprias dos apps.
