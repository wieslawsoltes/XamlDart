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
    'Scaffold': WidgetMetadata(
      tagName: 'Scaffold',
      dartClass: 'Scaffold',
      importUri: 'package:flutter/material.dart',
      constFriendly: false,
      properties: const {
        'body': PropertyMetadata(
          name: 'body',
          type: 'Widget',
          isChildProperty: true,
        ),
        'appBar': PropertyMetadata(
          name: 'appBar',
          type: 'Widget',
          isChildProperty: true,
        ),
      },
    ),
    'AppBar': WidgetMetadata(
      tagName: 'AppBar',
      dartClass: 'AppBar',
      importUri: 'package:flutter/material.dart',
      constFriendly: false,
      properties: const {
        'actions': PropertyMetadata(
          name: 'actions',
          type: 'List<Widget>',
          isList: true,
          isChildProperty: true,
        ),
        'title': PropertyMetadata(
          name: 'title',
          type: 'Widget',
          isChildProperty: true,
        ),
      },
    ),
    'ItemsHost': WidgetMetadata(
      tagName: 'ItemsHost',
      dartClass: 'ItemsHost',
      importUri: 'package:flutter/widgets.dart',
      properties: const {
        'items': PropertyMetadata(
          name: 'items',
          type: 'List<Widget>',
          isList: true,
          isChildProperty: true,
        ),
      },
    ),
    'Grid': WidgetMetadata(
      tagName: 'Grid',
      dartClass: 'Grid',
      importUri: 'package:flutter/widgets.dart',
      properties: const {},
      attachedProperties: const {
        'Row': PropertyMetadata(name: 'row', type: 'int'),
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
    final result = analyzer.analyze(document).root;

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
    expect(literal.expression, 'const EdgeInsets.all(12)');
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

  test('captures x:Else and resource directives', () {
    const source = '''
<Column xmlns="urn:flutter" xmlns:x="urn:fx">
  <x:If test="{val true}">
    <Text data="when true" />
  </x:If>
  <x:Else>
    <Text data="when false" />
  </x:Else>
  <x:Resources>
    <x:Resource key="Answer" value="{val 42}" />
  </x:Resources>
</Column>
''';

    final document = XamlParser().parse(source);
    final analyzer = BindingAnalyzer(registry: _testRegistry());
    final analyzed = analyzer.analyze(document).root;
    expect(analyzed.children.length, 1);
    final conditional = analyzed.children.first;
    expect(conditional.metadata.dartClass, 'XamlIf');
    final elseProp = conditional.properties
        .firstWhere((prop) => prop.metadata.name == 'elseChild');
    expect(elseProp.value, isA<ElementPropertyValue>());
    final childElement =
        (elseProp.value as ElementPropertyValue).element.metadata.dartClass;
    expect(childElement, 'Text');
    expect(conditional.key, isNull);
    expect(
      conditional.properties.first.metadata.name,
      'test',
    );
    expect(analyzed.resources, isNotEmpty);
    final resource = analyzed.resources.first;
    expect(resource.key, 'Answer');
    expect(resource.value, isA<LiteralPropertyValue>());
  });

  test('supports property elements for named child slots', () {
    const source = '''
<Scaffold xmlns="urn:flutter">
  <Scaffold.body>
    <Text data="Body" />
  </Scaffold.body>
</Scaffold>
''';

    final document = XamlParser().parse(source);
    final analyzer = BindingAnalyzer(registry: _testRegistry());
    final result = analyzer.analyze(document).root;
    final bodyProp =
        result.properties.firstWhere((prop) => prop.metadata.name == 'body');
    expect(bodyProp.value, isA<ElementPropertyValue>());
  });

  test('captures property elements producing list values', () {
    const source = '''
<AppBar xmlns="urn:flutter">
  <AppBar.actions>
    <Text data="One" />
    <Text data="Two" />
  </AppBar.actions>
</AppBar>
''';

    final document = XamlParser().parse(source);
    final analyzer = BindingAnalyzer(registry: _testRegistry());
    final result = analyzer.analyze(document).root;
    final actions =
        result.properties.firstWhere((prop) => prop.metadata.name == 'actions');
    expect(actions.value, isA<ElementListPropertyValue>());
    final value = actions.value as ElementListPropertyValue;
    expect(value.elements.length, 2);
  });

  test('infers default child slot metadata for arbitrary names', () {
    const source = '''
<ItemsHost xmlns="urn:flutter">
  <Text data="First" />
  <Text data="Second" />
</ItemsHost>
''';

    final document = XamlParser().parse(source);
    final analyzer = BindingAnalyzer(registry: _testRegistry());
    final result = analyzer.analyze(document).root;
    expect(result.childProperty?.name, 'items');
    expect(result.children.length, 2);
  });

  test('x:Resource entries can declare template types', () {
    const source = '''
<Column xmlns="urn:flutter" xmlns:x="urn:fx">
  <x:Resources>
    <x:Resource key="Builder" type="WidgetBuilder">
      <Text data="hi" />
    </x:Resource>
  </x:Resources>
</Column>
''';

    final document = XamlParser().parse(source);
    final analyzer = BindingAnalyzer(registry: _testRegistry());
    final result = analyzer.analyze(document).root;
    expect(result.resources, isNotEmpty);
    final value = result.resources.first.value;
    expect(value, isA<TemplatePropertyValue>());
    final template = value as TemplatePropertyValue;
    expect(template.signature.requiresContext, isTrue);
    expect(template.signature.requiresItem, isFalse);
  });

  test('captures attached property from attribute', () {
    const source = '''
<Column xmlns="urn:flutter">
  <Text Grid.Row="2" data="Hi" />
</Column>
''';

    final document = XamlParser().parse(source);
    final analyzer = BindingAnalyzer(registry: _testRegistry());
    final analyzed = analyzer.analyze(document).root;
    final text = analyzed.children.first;
    expect(text.attachedProperties, hasLength(1));
    final attached = text.attachedProperties.first;
    expect(attached.owner.tagName, 'Grid');
    expect(attached.metadata.name, 'row');
    expect(attached.value, isA<LiteralPropertyValue>());
    final literal = attached.value as LiteralPropertyValue;
    expect(literal.expression, '2');
  });

  test('captures attached property from property element', () {
    const source = '''
<Column xmlns="urn:flutter">
  <Text>
    <Grid.Row>3</Grid.Row>
  </Text>
</Column>
''';

    final document = XamlParser().parse(source);
    final analyzer = BindingAnalyzer(registry: _testRegistry());
    final analyzed = analyzer.analyze(document).root;
    final text = analyzed.children.first;
    expect(text.attachedProperties, hasLength(1));
    final attached = text.attachedProperties.first;
    expect(attached.owner.tagName, 'Grid');
    final literal = attached.value as LiteralPropertyValue;
    expect(literal.expression, '3');
  });

  test('visual state triggers register listenable bindings', () {
    const source = '''
<Text xmlns="urn:flutter" xmlns:x="urn:fx" data="Static">
  <x:VisualStates initial="normal">
    <x:VisualState name="normal">
      <x:Setter property="style" value="{val TextStyle()}" />
    </x:VisualState>
  </x:VisualStates>
  <x:Triggers>
    <x:Trigger state="warning" binding="{bind path=flag}" type="bool" />
  </x:Triggers>
</Text>
''';

    final document = XamlParser().parse(source);
    final analyzer = BindingAnalyzer(registry: _testRegistry());
    final analyzed = analyzer.analyze(document);
    expect(analyzed.bindings, hasLength(1));
    final usage = analyzed.bindings.first;
    expect(usage.binding.path, 'flag');
    expect(usage.resultKind, BindingResultKind.listenable);
    expect(usage.listenableValueType, 'bool');
  });
}
