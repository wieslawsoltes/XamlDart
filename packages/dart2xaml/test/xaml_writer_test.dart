import 'package:dart2xaml/dart2xaml.dart';
import 'package:test/test.dart';

void main() {
  test('preserves whitespace when requested', () {
    const source = '<Grid>\n  <TextBlock Text="Hello" />\n</Grid>';
    final parser = XamlParser();
    final document = parser.parse(source);
    final writer = XamlWriter(preserveWhitespace: true);
    final roundTripped = writer.writeDocument(document);
    expect(roundTripped, equals(source));
  });

  test('writes annotations for editor metadata', () {
    const source = '<Grid><TextBlock Text="Hello" /></Grid>';
    final parser = XamlParser();
    final document = parser.parse(source);
    final writer = XamlWriter(
      preserveWhitespace: true,
      elementAnnotationProvider: (node) {
        if (node.name == 'TextBlock') {
          return {'x:EditorNodeId': 'node_1'};
        }
        return null;
      },
    );
    final output = writer.writeDocument(document);
    expect(output.contains('x:EditorNodeId="node_1"'), isTrue);
  });
}
