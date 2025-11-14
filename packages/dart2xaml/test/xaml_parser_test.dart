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
      final column = document.root.children.first as ElementNode;
      expect(column.name, 'Column');
      final text = column.children.first as ElementNode;
      final dataProperty = text.properties.firstWhere((prop) => prop.name == 'data');
      expect(dataProperty.value, isA<BindingValue>());
      final binding = (dataProperty.value as BindingValue).binding;
      expect(binding.path, 'count');
      final buttonRow = column.children.whereType<ElementNode>().last;
      expect(buttonRow.name, 'Row');
      expect(buttonRow.children.length, 2);
    });
  });
}
