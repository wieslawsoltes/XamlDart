import 'package:dart2xaml/dart2xaml.dart';
import 'package:test/test.dart';

void main() {
  group('XamlParser', () {
    test('parses simple counter page snippet', () {
      const source = '''
<Page xmlns="urn:flutter" xmlns:x="urn:fx" x:Class="CounterPage">
  <Column>
    <Text data="{bind path=count}" />
    <Row>
      <ElevatedButton onPressed="{wire method=increment}" />
      <ElevatedButton onPressed="{wire method=decrement}" />
    </Row>
  </Column>
</Page>
''';

      final document = XamlParser().parse(source);
      expect(document.root.qualifiedName, 'urn:flutter:Page');
      final column = document.root.children.whereType<ElementNode>().first;
      expect(column.name, 'Column');
      final text = column.children.whereType<ElementNode>().first;
      final dataProperty = text.properties.firstWhere((prop) => prop.name == 'data');
      expect(dataProperty.value, isA<BindingValue>());
      final binding = (dataProperty.value as BindingValue).binding;
      expect(binding.path, 'count');
      final buttonRow = column.children.whereType<ElementNode>().last;
      expect(buttonRow.name, 'Row');
      expect(buttonRow.children.whereType<ElementNode>().length, 2);
    });

    test('captures element, attribute, and text locations', () {
      const source = '<Page xmlns="urn:flutter">\n'
          '  <Text data="hello"> hi </Text>\n'
          '</Page>';
      final document = XamlParser().parse(source);
      expect(document.root.location.offset, 0);
      final text = document.root.children.whereType<ElementNode>().first;
      expect(text.location.offset, source.indexOf('<Text'));
      final dataProperty = text.properties.firstWhere(
        (prop) => prop.name == 'data',
      );
      expect(dataProperty.location.offset, source.indexOf('data='));
      final textNode = text.children.whereType<TextNode>().first;
      expect(textNode.text, ' hi ');
      expect(textNode.location.offset, source.indexOf(' hi '));
    });

    test('records property elements as separate nodes', () {
      const source = '''
<Page xmlns="urn:flutter">
  <Grid>
    <Grid.RowDefinitions>
      <RowDefinition />
    </Grid.RowDefinitions>
  </Grid>
</Page>
''';
      final document = XamlParser().parse(source);
      final grid = document.root.children.whereType<ElementNode>().first;
      expect(grid.propertyElements.length, 1);
      final rowDefinitions = grid.propertyElements.first;
      expect(rowDefinitions.name, 'RowDefinitions');
      expect(rowDefinitions.ownerName, 'Grid');
      expect(rowDefinitions.children.whereType<ElementNode>().single, isA<ElementNode>());
    });

    test('preserves namespace prefix for directive elements', () {
      const source = '''
<Page xmlns="urn:flutter" xmlns:x="urn:fx">
  <x:If test="{bind path=flag}">
    <Text data="Hi" />
  </x:If>
</Page>
''';
      final document = XamlParser().parse(source);
      final directive = document.root.children.whereType<ElementNode>().first;
      expect(directive.isDirective, isTrue);
      expect(directive.namespacePrefix, 'x');
      expect(directive.namespaceUri, 'urn:fx');
      final testProperty = directive.properties.firstWhere(
        (prop) => prop.name == 'test',
      );
      expect(testProperty.value, isA<BindingValue>());
    });
  });
}
