import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:miau_sdk/miau_sdk.dart';

void main() {
  test('Treino palette values are preserved in light and dark mode', () {
    final light = miauTheme(Brightness.light);
    final dark = miauTheme(Brightness.dark);
    expect(light.scaffoldBackgroundColor, const Color(0xFFFFF3F7));
    expect(dark.scaffoldBackgroundColor, const Color(0xFF191419));
    expect(dark.cardTheme.color, const Color(0xFF302630));
    expect(light.primaryColor, const Color(0xFFC0447B));
    expect(
      miauTheme(
        Brightness.light,
        palette: MiauPalette.neutral,
      ).scaffoldBackgroundColor,
      const Color(0xFFF3F6F5),
    );
  });

  test(
    'bundled fonts use package paths, with local fallback for migration',
    () {
      final bundled = miauTheme(Brightness.light).textTheme;
      expect(bundled.bodyMedium?.fontFamily, 'packages/miau_sdk/Nunito');
      expect(bundled.headlineSmall?.fontFamily, 'packages/miau_sdk/Quicksand');
      final local = miauTheme(
        Brightness.light,
        useBundledFonts: false,
      ).textTheme;
      expect(local.bodyMedium?.fontFamily, 'Nunito');
      expect(local.headlineSmall?.fontFamily, 'Quicksand');
    },
  );

  testWidgets('the app owns sign-in, local use, and privacy actions', (
    tester,
  ) async {
    final taps = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        theme: miauTheme(Brightness.light),
        home: MiauWelcome(
          title: 'Bem-vinda ao Miau',
          description: 'Escolha como começar.',
          primaryAction: MiauWelcomeAction(
            label: 'Continuar com Google',
            onPressed: () => taps.add('google'),
          ),
          secondaryActions: [
            MiauWelcomeAction(
              label: 'Continuar sem conta',
              onPressed: () => taps.add('guest'),
            ),
          ],
          legalActions: [
            MiauWelcomeAction(
              label: 'Privacidade',
              onPressed: () => taps.add('privacy'),
            ),
          ],
        ),
      ),
    );
    expect(taps, isEmpty);
    await tester.tap(find.text('Continuar com Google'));
    await tester.tap(find.text('Continuar sem conta'));
    await tester.tap(find.text('Privacidade'));
    expect(taps, ['google', 'guest', 'privacy']);
  });

  testWidgets('fits 320 px, large text and dark mode; busy blocks duplicates', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 460);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    var calls = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: miauTheme(Brightness.dark),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: const TextScaler.linear(2)),
          child: child!,
        ),
        home: MiauWelcome(
          title: 'Bem-vinda ao seu espaço Miau',
          description: 'Você pode continuar sem conta e entrar mais tarde.',
          busy: true,
          primaryAction: MiauWelcomeAction(
            label: 'Continuar com Google',
            onPressed: () => calls++,
          ),
          secondaryActions: [
            MiauWelcomeAction(
              label: 'Continuar sem conta',
              onPressed: () => calls++,
            ),
          ],
          legalActions: [
            MiauWelcomeAction(
              label: 'Política de privacidade',
              onPressed: () {},
            ),
          ],
        ),
      ),
    );
    await tester.ensureVisible(find.text('Continuar com Google'));
    await tester.tap(find.text('Continuar com Google'));
    await tester.ensureVisible(find.text('Continuar sem conta'));
    await tester.tap(find.text('Continuar sem conta'));
    expect(calls, 0);
    await tester.ensureVisible(find.text('Política de privacidade'));
    expect(tester.takeException(), isNull);
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
  });
}
