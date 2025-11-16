import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xaml_runtime/runtime.dart';

void main() {
  testWidgets('xamlResource dynamic flag controls rebuilds', (tester) async {
    final dictionary = ResourceDictionary()
      ..set('Accent', Colors.green);
    var staticBuilds = 0;
    var dynamicBuilds = 0;

    await tester.pumpWidget(
      MaterialApp(
        home: ResourceScope(
          dictionary: dictionary,
          child: Column(
            children: [
              Builder(
                builder: (context) {
                  staticBuilds++;
                  final color = xamlResource<Color>(
                    context,
                    'Accent',
                    dynamic: false,
                  );
                  return Container(
                    key: const ValueKey('static'),
                    color: color,
                  );
                },
              ),
              Builder(
                builder: (context) {
                  dynamicBuilds++;
                  final color = xamlResource<Color>(
                    context,
                    'Accent',
                    dynamic: true,
                  );
                  return Container(
                    key: const ValueKey('dynamic'),
                    color: color,
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );

    expect(staticBuilds, 1);
    expect(dynamicBuilds, 1);

    dictionary.set('Accent', Colors.blue);
    await tester.pump();

    expect(staticBuilds, 1);
    expect(dynamicBuilds, 2);
    expect(
      tester.widget<Container>(find.byKey(const ValueKey('static'))).color,
      equals(Colors.green),
    );
    expect(
      tester.widget<Container>(find.byKey(const ValueKey('dynamic'))).color,
      equals(Colors.blue),
    );
  });

  testWidgets('xamlResource falls back to ancestor dictionaries',
      (tester) async {
    final parent = ResourceDictionary()..set('Accent', Colors.cyan);
    final child = ResourceDictionary();
    var builds = 0;

    await tester.pumpWidget(
      MaterialApp(
        home: ResourceScope(
          dictionary: parent,
          child: ResourceScope(
            dictionary: child,
            child: Builder(
              builder: (context) {
                builds++;
                final color = xamlResource<Color>(
                  context,
                  'Accent',
                  dynamic: true,
                );
                return Container(color: color);
              },
            ),
          ),
        ),
      ),
    );

    expect(builds, 1);
    expect(
      tester.widget<Container>(find.byType(Container)).color,
      equals(Colors.cyan),
    );

    parent.set('Accent', Colors.deepOrange);
    await tester.pump();

    expect(builds, 2);
    expect(
      tester.widget<Container>(find.byType(Container)).color,
      equals(Colors.deepOrange),
    );
  });

  testWidgets('xamlResource resolves Theme resources', (tester) async {
    const titleStyle = TextStyle(fontSize: 22, fontWeight: FontWeight.w600);

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(
          textTheme: const TextTheme(titleLarge: titleStyle),
          colorScheme: const ColorScheme.light(primary: Colors.purple),
        ),
        home: Builder(
          builder: (context) {
            final textStyle = xamlResource<TextStyle>(
              context,
              'Theme.textTheme.titleLarge',
            );
            final primary = xamlResource<Color>(
              context,
              'colorScheme.primary',
            );
            return Column(
              children: [
                Text('theme', style: textStyle),
                Container(key: const ValueKey('primary'), color: primary),
              ],
            );
          },
        ),
      ),
    );

    final resolvedStyle = tester.widget<Text>(find.text('theme')).style;
    expect(resolvedStyle?.fontSize, equals(titleStyle.fontSize));
    expect(resolvedStyle?.fontWeight, equals(titleStyle.fontWeight));
    expect(
      tester.widget<Container>(find.byKey(const ValueKey('primary'))).color,
      equals(Colors.purple),
    );
  });

  testWidgets('FxPage preserves inherited resources', (tester) async {
    final dictionary = ResourceDictionary()..set('Accent', Colors.teal);

    await tester.pumpWidget(
      MaterialApp(
        home: ResourceScope(
          dictionary: dictionary,
          child: FxPage(
            child: Builder(
              builder: (context) {
                final color = xamlResource<Color>(context, 'Accent');
                return Container(color: color);
              },
            ),
          ),
        ),
      ),
    );

    expect(
      tester.widget<Container>(find.byType(Container)).color,
      equals(Colors.teal),
    );
  });
}
