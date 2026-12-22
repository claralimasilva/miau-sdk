import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:miau_sdk/miau_sdk.dart';

void main() {
  test('Miau spacing tokens are stable', () {
    expect(MiauSpacing.buttonGap, 8);
    expect(MiauSpacing.actionGroupGap, 12);
    expect(MiauSpacing.minTouchTarget, 48);
  });

  testWidgets('actions keep eight logical pixels before and after wrapping', (
    tester,
  ) async {
    const first = ValueKey('first');
    const second = ValueKey('second');

    Future<void> show(double width) => tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: SizedBox(
            width: width,
            child: const MiauActionGroup(
              children: [
                SizedBox(key: first, width: 64, height: 48),
                SizedBox(key: second, width: 64, height: 48),
              ],
            ),
          ),
        ),
      ),
    );

    await show(136);
    var a = tester.getRect(find.byKey(first));
    var b = tester.getRect(find.byKey(second));
    expect(b.left - a.right, MiauSpacing.buttonGap);
    expect(b.top, a.top);

    await show(120);
    a = tester.getRect(find.byKey(first));
    b = tester.getRect(find.byKey(second));
    expect(b.top - a.bottom, MiauSpacing.buttonGap);
    expect(b.left, a.left);
    expect(tester.takeException(), isNull);
  });
}
