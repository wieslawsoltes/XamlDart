import 'package:flutter_test/flutter_test.dart';
import 'package:xaml_runtime_loader/xaml_runtime_loader.dart';
import 'package:dart2xaml/dart2xaml.dart';

const _registryJson =
    '{"namespaces":[{"prefix":"","uri":"urn:flutter","package":"package:flutter/widgets.dart"}],"widgets":[{"tag":"Page","class":"FxPage","import":"package:xaml_runtime/runtime.dart","properties":{"child":{"name":"child","type":"Widget","isChildProperty":true}}},{"tag":"Text","class":"Text","import":"package:flutter/widgets.dart","properties":{"data":{"name":"data","type":"String","required":true}}},{"tag":"Column","class":"Column","import":"package:flutter/widgets.dart","properties":{"children":{"name":"children","type":"List<Widget>","isList":true}}},{"tag":"Row","class":"Row","import":"package:flutter/widgets.dart","properties":{"children":{"name":"children","type":"List<Widget>","isList":true}}},{"tag":"ElevatedButton","class":"ElevatedButton","import":"package:flutter/material.dart","properties":{"onPressed":{"name":"onPressed","type":"VoidCallback"},"child":{"name":"child","type":"Widget","isChildProperty":true}}}]}';

void main() {
  test('parses directive nodes', () {
    final registry = WidgetRegistry.fromJson(_registryJson);
    final parser = RuntimeXamlParser(registry: registry);
    const xml = '''
<Page xmlns="urn:flutter" xmlns:x="urn:fx" x:Class="ui/CounterPage" x:DataType="package:app/viewmodels/counter_vm.dart#CounterVM" x:AdapterSignature="abc123">
  <Column>
    <Text data="{bind path=count}">
      <x:VisualStates initial="normal">
        <x:VisualState name="normal">
          <x:Setter property="data" value="normal" />
        </x:VisualState>
      </x:VisualStates>
      <x:Triggers>
        <x:Trigger condition="{Trigger state=normal binding={bind path=hasCount}}">
          <Text data="extra" />
        </x:Trigger>
      </x:Triggers>
    </Text>
  </Column>
</Page>
''';
    final document = parser.parse(xml);
    final root = document.root;
    expect(root.directiveChildren, isEmpty);
    expect(document.className, 'ui/CounterPage');
    expect(document.dataType, 'CounterVM');
    expect(document.adapterSignature, 'abc123');
    final columnElement = root.children.single.element;
    expect(columnElement.directiveChildren, isEmpty);
    final textElem = columnElement.children.single.element;
    expect(textElem.directiveChildren, isEmpty);
    final visualState = textElem.visualState;
    expect(visualState, isNotNull);
    expect(visualState!.states, hasLength(1));
    expect(visualState.triggers, hasLength(1));
  });

  test('routes children to slots and property elements', () {
    final registry = WidgetRegistry.fromJson(_registryJson);
    final parser = RuntimeXamlParser(registry: registry);
    const xml = '''
<Page xmlns="urn:flutter">
  <Column>
    <Text data="first" />
    <Text data="second" />
  </Column>
</Page>
''';
    final document = parser.parse(xml);
    final pageChild = document.root.children.single;
    expect(pageChild.propertyName, isNull);
    final column = pageChild.element;
    expect(column.children.length, 2);
    expect(
        column.children.where((slot) => slot.propertyName == null).length, 2);

    const propertyElementXml = '''
<Row xmlns="urn:flutter">
  <Row.children>
    <Text data="one" />
    <Text data="two" />
  </Row.children>
</Row>
''';
    final rowDocument = parser.parse(propertyElementXml);
    final rowRoot = rowDocument.root;
    expect(rowRoot.children.length, 2);
    expect(rowRoot.children.every((slot) => slot.propertyName == 'children'),
        isTrue);
  });

  test('parses resources into runtime entries', () {
    final registry = WidgetRegistry.fromJson(_registryJson);
    final parser = RuntimeXamlParser(registry: registry);
    const xml = '''
<Page xmlns="urn:flutter" xmlns:x="urn:fx">
  <x:Resources>
    <x:Resource key="Greeting" value="Hello" />
  </x:Resources>
  <Column />
</Page>
''';
    final document = parser.parse(xml);
    final resources = document.root.resources;
    expect(resources, hasLength(1));
    final entry = resources.first;
    expect(entry.key, 'Greeting');
    expect(entry.value, isA<RuntimeLiteralValue>());
  });

  test('captures attached property elements for alternate owners', () {
    final registry = WidgetRegistry({
      'Host': WidgetMetadata(
        tagName: 'Host',
        dartClass: 'SizedBox',
        importUri: 'package:flutter/widgets.dart',
        properties: const {},
      ),
      'Grid': WidgetMetadata(
        tagName: 'Grid',
        dartClass: 'Grid',
        importUri: 'package:flutter/widgets.dart',
        properties: const {},
        attachedProperties: const {
          'RowDefinitions': PropertyMetadata(
            name: 'rowDefinitions',
            type: 'List<Object?>',
            isList: true,
            isChildProperty: true,
          ),
        },
      ),
      'RowDefinition': WidgetMetadata(
        tagName: 'RowDefinition',
        dartClass: 'SizedBox',
        importUri: 'package:flutter/widgets.dart',
        properties: const {},
      ),
    });
    final parser = RuntimeXamlParser(registry: registry);
    const xml = '''
<Host xmlns="urn:flutter">
  <Grid.RowDefinitions>
    <RowDefinition />
  </Grid.RowDefinitions>
</Host>
''';
    final document = parser.parse(xml);
    final attached = document.root.attachedProperties.single;
    expect(attached.children, hasLength(1));
    expect(attached.children.first.metadata.tagName, 'RowDefinition');
  });

  test('parses template property elements into RuntimeTemplateValue', () {
    final registry = WidgetRegistry({
      'TemplateHost': WidgetMetadata(
        tagName: 'TemplateHost',
        dartClass: 'TemplateHost',
        importUri: 'package:test/template.dart',
        properties: const {
          'builder': PropertyMetadata(
            name: 'builder',
            type: 'XamlTemplateBuilder<dynamic>',
          ),
        },
      ),
      'Text': WidgetMetadata(
        tagName: 'Text',
        dartClass: 'Text',
        importUri: 'package:flutter/widgets.dart',
        properties: const {
          'data': PropertyMetadata(name: 'data', type: 'String'),
        },
      ),
    });
    const xml = '''
<TemplateHost xmlns="urn:flutter">
  <TemplateHost.builder as="person" index="idx">
    <Text data="{bind path=person}" />
  </TemplateHost.builder>
</TemplateHost>
''';
    final parser = RuntimeXamlParser(registry: registry);
    final document = parser.parse(xml);
    final builderProp = document.root.properties.singleWhere(
      (prop) => prop.metadata.name == 'builder',
    );
    expect(builderProp.value, isA<RuntimeTemplateValue>());
    final templateValue = builderProp.value as RuntimeTemplateValue;
    expect(templateValue.kind, RuntimeTemplateKind.templateBuilder);
    expect(templateValue.itemAlias, 'person');
    expect(templateValue.indexAlias, 'idx');
    expect(templateValue.template.metadata.tagName, 'Text');
  });
}
