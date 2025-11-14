import 'package:dart2xaml/dart2xaml.dart';
import 'package:test/test.dart';

WidgetRegistry _registry() {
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
      constFriendly: false,
    ),
    'Text': WidgetMetadata(
      tagName: 'Text',
      dartClass: 'Text',
      importUri: 'package:flutter/widgets.dart',
      constFriendly: true,
      properties: const {
        'data': PropertyMetadata(name: 'data', type: 'String'),
      },
    ),
  });
}

void main() {
  test('emits Dart code for simple tree', () {
    const source = '''
<Column xmlns="urn:flutter" xmlns:x="urn:fx">
  <Text data="Hello" />
  <Text x:Name="CountText" data="{bind path=count}" />
</Column>
''';

    final analyzer = BindingAnalyzer(registry: _registry());
    final document = XamlParser().parse(source);
    final analyzed = analyzer.analyze(document);

    final emitter = DartEmitter();
    final code = emitter.emitWidget(analyzed, functionName: 'buildTree');

    expect(code, contains('Widget buildTree'));
    expect(code, contains('return Column('));
    expect(code, contains("'Hello'"));
    expect(code, contains("xamlBind<String>(context, vm, 'count')"));
    expect(code, contains("ValueKey('CountText')"));
  });
}
