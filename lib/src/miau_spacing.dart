import 'package:material_ui/material_ui.dart';

/// Distâncias mínimas para ações do ecossistema Miau (dp ou CSS px lógico).
abstract final class MiauSpacing {
  /// Espaço entre controles adjacentes, em ambas as direções.
  static const double buttonGap = 8;

  /// Espaço entre grupos de ações independentes.
  static const double actionGroupGap = 12;

  /// Área de toque recomendada, sem reduzir o espaçamento externo.
  static const double minTouchTarget = 48;
}

/// Grupo responsivo que mantém a mesma distância horizontal e vertical.
///
/// Os botões mantêm seu próprio estilo, callbacks e áreas de toque.
/// Quando os rótulos não cabem lado a lado, o Wrap cria uma nova linha.
class MiauActionGroup extends StatelessWidget {
  const MiauActionGroup({
    super.key,
    required this.children,
    this.alignment = WrapAlignment.start,
  });

  final List<Widget> children;
  final WrapAlignment alignment;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: MiauSpacing.buttonGap,
    runSpacing: MiauSpacing.buttonGap,
    alignment: alignment,
    children: children,
  );
}
