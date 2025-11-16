import 'package:dart2xaml/dart2xaml.dart';
import 'package:test/test.dart';

void main() {
  group('parseMarkupExtensionArgs', () {
    test('returns empty map for empty input', () {
      expect(parseMarkupExtensionArgs(''), isEmpty);
    });

    test('parses simple key value pairs', () {
      final args = parseMarkupExtensionArgs('path=Foo mode=TwoWay');
      expect(args, containsPair('path', 'Foo'));
      expect(args, containsPair('mode', 'TwoWay'));
    });

    test('keeps quoted values intact', () {
      final args =
          parseMarkupExtensionArgs('method="increment" args="count, total"');
      expect(args['method'], equals('increment'));
      expect(args['args'], equals('count, total'));
    });

    test('supports nested markup extensions', () {
      final args = parseMarkupExtensionArgs(
        'path=Foo converterParameter={bind path=Bar converterParameter={res key=Baz}}',
      );
      expect(args['path'], equals('Foo'));
      expect(
        args['converterParameter'],
        equals('{bind path=Bar converterParameter={res key=Baz}}'),
      );
    });

    test('ignores braces inside quotes when parsing', () {
      final args = parseMarkupExtensionArgs(
        'converterParameter={bind path="Foo {Bar}" mode=OneWay} mode=TwoWay',
      );
      expect(
        args['converterParameter'],
        equals('{bind path="Foo {Bar}" mode=OneWay}'),
      );
      expect(args['mode'], equals('TwoWay'));
    });
  });
}
