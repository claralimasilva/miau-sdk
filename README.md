# Miau SDK

Base Flutter reutilizável para os apps Miau. O primeiro pacote traz os temas do Miau Treino, Nunito e Quicksand com suas licenças, uma tela inicial configurável e CI sem publicação.

## Usar em um app novo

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

`MiauPalette.neutral` oferece a paleta neutra. `useBundledFonts: false` mantém fontes locais declaradas pelo app. A tela aceita ações secundárias e links de termos/privacidade, sem fazer login nem guardar dados. Chamadas Google, Conta Miau e aceite específico são responsabilidades do app.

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
