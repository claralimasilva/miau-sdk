# Batch 0 · Reuso sem regressão

A extração é opt-in: nenhum app aponta para o SDK neste PR. Um app pode integrar um componente por vez, pinado em revisão, e voltar para a implementação anterior sem mexer no armazenamento.

## O que já existe

| App | Base inspecionada | Preservar localmente |
| --- | --- | --- |
| [Miau Treino](https://github.com/claralimasilva/miau-treino/tree/5aa132ae59eee77f38ee3c048ed50726e1074d65) | `training_theme.dart`: seis paletas, Nunito e Quicksand. `training_welcome.dart`: sessão, nome, linguagem e opção de alertas. | Perfil, sessão, telas de treino, regras do Gymiau e permissões. |
| [Miau Crochê](https://github.com/claralimasilva/miau-croche/tree/29cf5b7e737e104fc33df4617e7a4e9443165a13) | `lib/core/theme/app_theme.dart`: rosa próprio, cartões e tema escuro. Conta Miau no próprio app; layout adaptativo no web. | Paleta específica, navegação, contadores, anexos, instalação e backups. |
| [Miau Remédios](https://github.com/claralimasilva/miau-remedios/tree/428b35df8fe56157685d879f7ba4b755f1965d69) | `lib/main.dart`: paleta e tipografia. `welcome_page.dart`, `health_consent.dart`: entrada e consentimento específico de saúde. | Alarmes, estoque, histórico, cofre, consentimento e tratamento dos dados de saúde. |
| [Miauboxd](https://github.com/claralimasilva/Miauboxd/tree/9e9dec969327301240eef983c3953f3597ed2055) | `lib/main.dart`: tema; `miau_auth_dialog.dart`: entrada. `welcome_follow_suggestions.dart`: sugestões específicas. | Perfis, catálogo, social, integração de APIs e sugestões. |
| Miaugic | Protótipo consultado de preços ilustrativos, decks e contador de vida; sem repositório identificado. | Regras de jogo e preços em adaptadores próprios; candidato a começar com SDK, em vez de migrar. |

Nunito e Quicksand já coexistem nos quatro apps. Arquivos de Treino, Crochê e Remédios são idênticos byte por byte; Quicksand também é idêntica no Miauboxd, mas Nunito e a respectiva licença têm arquivos diferentes lá. Este SDK traz as cópias licenciadas do Treino. Em app existente, não substituir a fonte local do Miauboxd sem validar a aparência.

## Contratos

- Visual: tema, fontes, componentes sem dependência de projeto.
- Welcome: o SDK apresenta e aciona botões; o app decide nome, sessão, permissões, rotas, visita sem conta e telas adicionais.
- Termos e privacidade: links e textos vêm do app. O componente não presume consentimento ou aceite. Antes de compartilhar um fluxo de aceite, separar termos, avisos de privacidade e consentimentos específicos; revisar versões, registro, revogação e finalidades com cuidado. Não migrar consentimento de saúde por uma regra genérica.
- Conta Miau: preservar projeto Supabase, OAuth, URLs de callback, sessão, recuperação e backups. Inventariar diferenças e testes com contas de teste antes de mover autenticação.
- Arte e som: marcas, animações e ícones continuam com seus apps; avaliar em separado o que realmente é idêntico, suas licenças e a apresentação na tela de bloqueio.
- Material: o Flutter 3.50 marcou o import antigo como obsoleto. O pacote novo usa `material_ui` sem desativar o aviso do analisador. Ao migrar um app existente, validar a [migração oficial](https://docs.flutter.dev/release/breaking-changes/material-ui-and-cupertino-ui), incluindo localização, antes de usar a API de tema ou welcome. Não misturar os dois tipos de tema.
- CI: Flutter 3.50.3 já aparece nos principais fluxos dos quatro apps. Preservar os requisitos atuais de cada pubspec até validação; fixar ferramenta em CI, resolver dependências e rodar análise antes dos testes. Não misturar esta checagem com publicação de APK, deploy ou escrita na branch.

## Ordem após esta fundação

1. Testar um consumidor novo em modo local, sem depender de login, com telas clara e escura.
2. Adotar tipografia e welcome antes de mexer em autenticação nos apps existentes. Comparar prints e verificar Google, e-mail e convidado sem trocar credenciais.
3. Extrair utilitários de Conta Miau, mídia e atualização um por vez, sem tocar em bases de produção. Fazer rollback por pin do pacote se houver regressão.
