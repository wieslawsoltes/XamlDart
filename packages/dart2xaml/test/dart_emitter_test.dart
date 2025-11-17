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
    'Scaffold': WidgetMetadata(
      tagName: 'Scaffold',
      dartClass: 'Scaffold',
      importUri: 'package:flutter/material.dart',
      properties: const {
        'body': PropertyMetadata(
          name: 'body',
          type: 'Widget',
          isChildProperty: true,
        ),
      },
      constFriendly: false,
    ),
    'BuilderHost': WidgetMetadata(
      tagName: 'BuilderHost',
      dartClass: 'BuilderHost',
      importUri: 'package:flutter/widgets.dart',
      properties: const {
        'builder': PropertyMetadata(
          name: 'builder',
          type: 'WidgetBuilder',
        ),
      },
      constFriendly: false,
    ),
    'Button': WidgetMetadata(
      tagName: 'Button',
      dartClass: 'ElevatedButton',
      importUri: 'package:flutter/material.dart',
      properties: const {
        'onPressed': PropertyMetadata(name: 'onPressed', type: 'VoidCallback?'),
        'child': PropertyMetadata(
          name: 'child',
          type: 'Widget',
          isChildProperty: true,
        ),
      },
      constFriendly: false,
    ),
    'Slider': WidgetMetadata(
      tagName: 'Slider',
      dartClass: 'Slider',
      importUri: 'package:flutter/material.dart',
      properties: const {
        'value': PropertyMetadata(
          name: 'value',
          type: 'double',
        ),
        'onChanged': PropertyMetadata(
          name: 'onChanged',
          type: 'ValueChanged<double>',
        ),
      },
      constFriendly: false,
    ),
    'Grid': WidgetMetadata(
      tagName: 'Grid',
      dartClass: 'Grid',
      importUri: 'package:test/layout.dart',
      properties: const {},
      attachedProperties: const {
        'Row': PropertyMetadata(
          name: 'row',
          type: 'int',
          attachedWrapperClass: 'GridPlacement',
          attachedWrapperImport: 'package:test/layout.dart',
          attachedValueParameter: 'row',
        ),
        'Column': PropertyMetadata(
          name: 'column',
          type: 'int',
          attachedWrapperClass: 'GridPlacement',
          attachedWrapperImport: 'package:test/layout.dart',
          attachedValueParameter: 'column',
        ),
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
    final result = emitter.emitWidget(analyzed, functionName: 'buildTree');
    final code = result.code;

    expect(code, contains('Widget buildTree'));
    expect(code, contains('return Column('));
    expect(code, contains("'Hello'"));
    expect(
      code,
      contains(
        "xamlBind<String>(context, vm, const BindingRequest(path: 'count'))",
      ),
    );
    expect(code, contains("ValueKey('CountText')"));
    expect(code, contains('XamlNamedElement('));
    expect(code, contains("name: 'CountText'"));
  });

  test('emits widget class with resources when directives are present', () {
    const source = '''
<Column xmlns="urn:flutter" xmlns:x="urn:fx" x:Class="ui/Foo" x:DataType="package:app/viewmodels/foo_vm.dart#FooVm">
  <x:Resources>
    <x:Resource key="Answer" value="{val 42}" />
  </x:Resources>
  <Text data="Hello" />
</Column>
''';

    final analyzer = BindingAnalyzer(registry: _registry());
    final document = XamlParser().parse(source);
    final analyzed = analyzer.analyze(document);
    final emitter = DartEmitter();
    final result = emitter.emitWidget(analyzed);
    final code = result.code;

    expect(code, contains('class UiFoo extends StatelessWidget'));
    expect(code, contains('final FooVm vm;'));
    expect(code, contains('ResourceScope('));
    expect(code, contains("dictionary.set('Answer', 42);"));
  });

  test('emits property elements targeting named child slots', () {
    const source = '''
<Scaffold xmlns="urn:flutter">
  <Scaffold.body>
    <Text data="Hello" />
  </Scaffold.body>
</Scaffold>
''';

    final analyzer = BindingAnalyzer(registry: _registry());
    final document = XamlParser().parse(source);
    final analyzed = analyzer.analyze(document);
    final emitter = DartEmitter();
    final result =
        emitter.emitWidget(analyzed, functionName: 'buildScaffold');
    final code = result.code;
    expect(code, contains('body: const Text('));
    expect(code, contains("data: 'Hello'"));
  });

  test('emits typed closures for WidgetBuilder properties', () {
    const source = '''
<BuilderHost xmlns="urn:flutter">
  <BuilderHost.builder>
    <Text data="Inner" />
  </BuilderHost.builder>
</BuilderHost>
''';

    final analyzer = BindingAnalyzer(registry: _registry());
    final document = XamlParser().parse(source);
    final analyzed = analyzer.analyze(document);
    final emitter = DartEmitter();
    final result = emitter.emitWidget(analyzed, functionName: 'buildHost');
    final code = result.code;
    expect(code, contains('builder: (BuildContext context)'));
    expect(code, contains('return const Text('));
    expect(code, contains("data: 'Inner'"));
  });

  test('emits xamlCommand wrappers for wires', () {
    const source = '''
<Button xmlns="urn:flutter" xmlns:x="urn:fx" onPressed="{wire method=save}">
  <Text data="Tap" />
</Button>
''';

    final analyzer = BindingAnalyzer(registry: _registry());
    final document = XamlParser().parse(source);
    final analyzed = analyzer.analyze(document);
    final emitter = DartEmitter();
    final result = emitter.emitWidget(analyzed, functionName: 'buildButton');
    final code = result.code;

    expect(
      code,
      contains(
        "xamlCommand(context, vm, 'save').asCallback()",
      ),
    );
  });

  test('emits binding source descriptors for resources', () {
    const source = '''
<Text xmlns="urn:flutter" xmlns:x="urn:fx" data="{bind path=AccentColor source=Resource}" />
''';

    final analyzer = BindingAnalyzer(registry: _registry());
    final document = XamlParser().parse(source);
    final analyzed = analyzer.analyze(document);
    final emitter = DartEmitter();
    final result = emitter.emitWidget(analyzed, functionName: 'buildText');
    final code = result.code;

    expect(
      code,
      contains(
        'BindingRequest(path: \'AccentColor\', source: BindingSourceDescriptor.resource())',
      ),
    );
  });

  test('emits xamlUpdateBinding for two-way bindings', () {
    const source = '''
<Slider xmlns="urn:flutter" xmlns:x="urn:fx" value="{bind path=progress mode=TwoWay}" />
''';

    final analyzer = BindingAnalyzer(registry: _registry());
    final document = XamlParser().parse(source);
    final analyzed = analyzer.analyze(document);
    final emitter = DartEmitter();
    final result = emitter.emitWidget(analyzed, functionName: 'buildSlider');
    final code = result.code;

    expect(
        code,
        contains(
            "value: xamlBind<double>(context, vm, const BindingRequest(path: 'progress', mode: BindingMode.twoWay))"));
    expect(code, contains('onChanged: (double value) {'));
    expect(
      code,
      contains(
        "xamlUpdateBinding(context, vm, const BindingRequest(path: 'progress', mode: BindingMode.twoWay), value);",
      ),
    );
  });

  test('emits attached property wrappers', () {
    const source = '''
<Column xmlns="urn:flutter">
  <Text Grid.Row="2" Grid.Column="1" data="Hi" />
</Column>
''';

    final analyzer = BindingAnalyzer(registry: _registry());
    final document = XamlParser().parse(source);
    final analyzed = analyzer.analyze(document);
    final emitter = DartEmitter();
    final result =
        emitter.emitWidget(analyzed, functionName: 'buildAttached');
    final code = result.code;

    expect(code, contains('GridPlacement('));
    expect(code, contains('row: 2'));
    expect(code, contains('column: 1'));
  });

  test('includes source map metadata for element locations', () {
    const source = '''
<Column xmlns="urn:flutter" xmlns:x="urn:fx">
  <Text data="Hello" />
  <Text data="World" />
</Column>
''';

    final analyzer = BindingAnalyzer(registry: _registry());
    final document = XamlParser()
        .parse(source, uri: Uri.parse('package:app/ui/sample.xaml'));
    final analyzed = analyzer.analyze(document);
    final emitter = DartEmitter();
    final result = emitter.emitWidget(
      analyzed,
      functionName: 'buildSample',
      sourceUri: Uri.parse('package:app/ui/sample.xaml'),
    );
    final map = result.sourceMap;
    expect(map, isNotNull);
    expect(map!.entries, isNotEmpty);
    final first = map.entries.first;
    expect(first.originalUri, 'package:app/ui/sample.xaml');
    expect(first.originalLine, greaterThan(0));
    expect(first.generatedLine, greaterThan(0));
  });
}
