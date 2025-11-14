import 'package:dart2xaml/dart2xaml.dart';
import 'package:test/test.dart';

WidgetRegistry _testRegistry() {
  return WidgetRegistry({
    'Column': WidgetMetadata(
      tagName: 'Column',
      dartClass: 'Column',
      importUri: 'package:flutter/widgets.dart',
      properties: const {
        'children': PropertyMetadata(
          name: 'children',
          type: 'List<Widget>',
          isList: true,
        ),
      },
    ),
    'Text': WidgetMetadata(
      tagName: 'Text',
      dartClass: 'Text',
      importUri: 'package:flutter/widgets.dart',
      properties: const {
        'data': PropertyMetadata(name: 'data', type: 'String'),
        'style': PropertyMetadata(name: 'style', type: 'TextStyle'),
      },
    ),
    'ElevatedButton': WidgetMetadata(
      tagName: 'ElevatedButton',
      dartClass: 'ElevatedButton',
      importUri: 'package:flutter/material.dart',
      properties: const {
        'onPressed': PropertyMetadata(
          name: 'onPressed',
          type: 'VoidCallback',
          supportsBinding: false,
        ),
        'child': PropertyMetadata(
          name: 'child',
          type: 'Widget',
          supportsBinding: false,
        ),
      },
    ),
    'Padding': WidgetMetadata(
      tagName: 'Padding',
      dartClass: 'Padding',
      importUri: 'package:flutter/widgets.dart',
      properties: const {
        'padding': PropertyMetadata(
          name: 'padding',
          type: 'EdgeInsets',
        ),
        'child': PropertyMetadata(
          name: 'child',
          type: 'Widget',
        ),
      },
    ),
  });
}

void main() {
  test('analyzes bindings, literals, and wires', () {
    const source = '''
<Column xmlns="urn:flutter">
  <Text data="{bind path=count}" />
  <Padding padding="{val EdgeInsets.all(12)}" />
  <ElevatedButton onPressed="{wire method=increment}" />
</Column>
''';

    final parser = XamlParser();
    final document = parser.parse(source);
    final analyzer = BindingAnalyzer(registry: _testRegistry());
    final result = analyzer.analyze(document);

    expect(result.metadata.tagName, 'Column');
    expect(result.children.length, 3);

    final text = result.children[0];
    final textProp = text.properties.first;
    expect(textProp.value, isA<BindingPropertyValue>());
    final binding = textProp.value as BindingPropertyValue;
    expect(binding.binding.path, 'count');
    expect(binding.propertyType, 'String');

    final padding = result.children[1];
    final paddingProp = padding.properties.first;
    expect(paddingProp.value, isA<LiteralPropertyValue>());
    final literal = paddingProp.value as LiteralPropertyValue;
    expect(literal.expression, 'EdgeInsets.all(12)');
    expect(literal.isConst, isTrue);

    final button = result.children[2];
    final buttonProp = button.properties.first;
    expect(buttonProp.value, isA<WirePropertyValue>());
    final wire = buttonProp.value as WirePropertyValue;
    expect(wire.methodName, 'increment');
  });

  test('throws when binding not supported', () {
    const source = '''
<ElevatedButton xmlns="urn:flutter" onPressed="{bind path=foo}" />
''';

    final document = XamlParser().parse(source);
    final analyzer = BindingAnalyzer(registry: _testRegistry());

    expect(
      () => analyzer.analyze(document),
      throwsA(isA<BindingAnalysisException>()),
    );
  });
}
