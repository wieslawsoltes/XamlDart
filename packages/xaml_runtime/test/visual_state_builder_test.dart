import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xaml_runtime/runtime.dart';

void main() {
  testWidgets('VisualStateBuilder switches state via trigger',
      (tester) async {
    final trigger = ValueNotifier<bool>(false);

    await tester.pumpWidget(
      MaterialApp(
        home: VisualStateBuilder(
          states: const [
            VisualState(
              name: 'normal',
              properties: [
                VisualStateProperty(name: 'opacity', value: 0.5),
              ],
            ),
            VisualState(
              name: 'active',
              properties: [
                VisualStateProperty(name: 'opacity', value: 1.0),
              ],
            ),
          ],
          triggers: [
            VisualStateTrigger<bool>(
              stateName: 'active',
              listenable: trigger,
            ),
          ],
          builder: (context, values) {
            final opacity = values.get<double>('opacity') ?? 0.0;
            return Opacity(
              opacity: opacity,
              child: const Text('stateful'),
            );
          },
        ),
      ),
    );

    expect(
      tester.widget<Opacity>(find.byType(Opacity)).opacity,
      moreOrLessEquals(0.5),
    );

    trigger.value = true;
    await tester.pumpAndSettle();

    expect(
      tester.widget<Opacity>(find.byType(Opacity)).opacity,
      moreOrLessEquals(1.0),
    );
  });

  testWidgets('VisualStateBuilder respects stateListenable', (tester) async {
    final state = ValueNotifier<String?>('normal');

    await tester.pumpWidget(
      MaterialApp(
        home: VisualStateBuilder(
          states: const [
            VisualState(
              name: 'normal',
              properties: [
                VisualStateProperty(name: 'color', value: Colors.red),
              ],
            ),
            VisualState(
              name: 'alert',
              properties: [
                VisualStateProperty(name: 'color', value: Colors.green),
              ],
            ),
          ],
          stateListenable: state,
          builder: (context, values) {
            final color = values.get<Color>('color') ?? Colors.transparent;
            return Container(color: color, child: const Text('state'));
          },
        ),
      ),
    );

    Color? containerColor() =>
        (tester.widget<Container>(find.byType(Container))).color;

    expect(containerColor(), equals(Colors.red));

    state.value = 'alert';
    await tester.pumpAndSettle();

    expect(containerColor(), equals(Colors.green));
  });
}
