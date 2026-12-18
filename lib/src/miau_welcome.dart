import 'package:material_ui/material_ui.dart';

/// A welcome-screen action supplied by the host app.
class MiauWelcomeAction {
  const MiauWelcomeAction({
    required this.label,
    required this.onPressed,
    this.icon,
  });

  final String label;
  final VoidCallback onPressed;
  final Widget? icon;
}

/// An opt-in welcome layout. The app owns authentication, consent, and data.
class MiauWelcome extends StatelessWidget {
  const MiauWelcome({
    super.key,
    required this.title,
    required this.description,
    required this.primaryAction,
    this.brand,
    this.secondaryActions = const [],
    this.legalActions = const [],
    this.busy = false,
  });

  final String title;
  final String description;
  final MiauWelcomeAction primaryAction;
  final Widget? brand;
  final List<MiauWelcomeAction> secondaryActions;

  /// Links supplied by the app. A tap here does not record consent.
  final List<MiauWelcomeAction> legalActions;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (brand != null) ...[
                    Center(child: brand),
                    const SizedBox(height: 16),
                  ],
                  Semantics(
                    header: true,
                    child: Text(
                      title,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.headlineSmall,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    description,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 24),
                  if (busy) ...[
                    const LinearProgressIndicator(semanticsLabel: 'Aguarde'),
                    const SizedBox(height: 12),
                  ],
                  FilledButton.icon(
                    onPressed: busy ? null : primaryAction.onPressed,
                    icon: primaryAction.icon,
                    label: Text(
                      primaryAction.label,
                      textAlign: TextAlign.center,
                    ),
                  ),
                  for (final action in secondaryActions) ...[
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: busy ? null : action.onPressed,
                      icon: action.icon,
                      label: Text(action.label, textAlign: TextAlign.center),
                    ),
                  ],
                  if (legalActions.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Wrap(
                      alignment: WrapAlignment.center,
                      children: [
                        for (final action in legalActions)
                          TextButton(
                            onPressed: action.onPressed,
                            child: Text(action.label),
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
