import 'package:flutter_test/flutter_test.dart';
import 'package:xaml_runtime_loader/xaml_runtime_loader.dart';
import 'package:dart2xaml/dart2xaml.dart';

const _registryJson =
    '{"widgets":[{"tag":"Page","class":"FxPage","import":"package:xaml_runtime/runtime.dart","properties":{"child":{"name":"child","type":"Widget","isChildProperty":true}}},{"tag":"Text","class":"Text","import":"package:flutter/widgets.dart","properties":{"data":{"name":"data","type":"String","required":true}}},{"tag":"Column","class":"Column","import":"package:flutter/widgets.dart","properties":{"children":{"name":"children","type":"List<Widget>","isList":true}}},{"tag":"Row","class":"Row","import":"package:flutter/widgets.dart","properties":{"children":{"name":"children","type":"List<Widget>","isList":true}}},{"tag":"ElevatedButton","class":"ElevatedButton","import":"package:flutter/material.dart","properties":{"onPressed":{"name":"onPressed","type":"VoidCallback"},"child":{"name":"child","type":"Widget","isChildProperty":true}}}]}';

void main() {
  test('parses directive nodes', () {
    final registry = WidgetRegistry.fromJson(_registryJson);
    final parser = RuntimeXamlParser(registry: registry);
    const xml = '''
<Page xmlns="urn:flutter" xmlns:x="urn:fx" x:Class="ui/CounterPage" x:DataType="CounterVM">
  <Column>
    <Text data="{bind path=count}">
      <x:VisualStates initial="normal">
        <x:VisualState name="normal">
          <x:Setter property="style" value="{val TextStyle(color: Colors.black)}" />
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
    final columnElement = root.children.single.element;
    expect(columnElement.directiveChildren, isEmpty);
    final textElem = columnElement.children.single.element;
    expect(textElem.directiveChildren.length, 2);
    final visualStates = textElem.directiveChildren.first;
    expect(visualStates.name, 'VisualStates');
    expect(visualStates.directiveChildren.first.name, 'VisualState');
    final trigger = textElem.directiveChildren[1];
    expect(trigger.name, 'Triggers');
    expect(
        trigger.directiveChildren.first.elementChildren.first.metadata.tagName,
        'Text');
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
}
