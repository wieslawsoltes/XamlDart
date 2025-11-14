import 'package:dart2xaml/dart2xaml.dart';
import 'package:test/test.dart';

PropertyMetadata _prop(String type, {bool supportsExpression = true}) {
  return PropertyMetadata(
    name: 'value',
    type: type,
    supportsExpression: supportsExpression,
  );
}

void main() {
  group('PropertyValueCoercer', () {
    final coercer = PropertyValueCoercer();

    test('coerces string literal', () {
      final result = coercer.coerce(_prop('String'), const LiteralValue('Hello'));
      expect(result.expression, "'Hello'");
      expect(result.isConst, isTrue);
    });

    test('coerces int literal', () {
      final result = coercer.coerce(_prop('int'), const LiteralValue('42'));
      expect(result.expression, '42');
    });

    test('coerces bool literal', () {
      final result = coercer.coerce(_prop('bool'), const LiteralValue('true'));
      expect(result.expression, 'true');
    });

    test('coerces enum literal', () {
      final result = coercer.coerce(
        _prop('MainAxisAlignment'),
        const LiteralValue('SpaceBetween'),
      );
      expect(result.expression, 'MainAxisAlignment.spaceBetween');
    });

    test('coerces color literal', () {
      final result = coercer.coerce(_prop('Color'), const LiteralValue('#336699'));
      expect(result.expression, 'const Color(0xFF336699)');
    });

    test('coerces edge insets literals', () {
      final result = coercer.coerce(_prop('EdgeInsets'), const LiteralValue('12'));
      expect(result.expression, 'const EdgeInsets.all(12)');

      final symmetric = coercer.coerce(_prop('EdgeInsets'), const LiteralValue('8,16'));
      expect(
        symmetric.expression,
        'const EdgeInsets.symmetric(horizontal: 8, vertical: 16)',
      );

      final ltrb = coercer.coerce(_prop('EdgeInsets'), const LiteralValue('1,2,3,4'));
      expect(
        ltrb.expression,
        'const EdgeInsets.fromLTRB(1, 2, 3, 4)',
      );
    });

    test('coerces duration literal', () {
      final result = coercer.coerce(_prop('Duration'), const LiteralValue('01:02:03.500'));
      expect(
        result.expression,
        'const Duration(hours: 1, minutes: 2, seconds: 3, milliseconds: 500)',
      );
    });

    test('passes expression values', () {
      final result = coercer.coerce(
        _prop('EdgeInsets'),
        const ExpressionValue(expression: 'EdgeInsets.zero', isConst: true),
      );
      expect(result.expression, 'EdgeInsets.zero');
      expect(result.isConst, isTrue);
    });

    test('rejects expressions when disabled', () {
      expect(
        () => coercer.coerce(
          _prop('EdgeInsets', supportsExpression: false),
          const ExpressionValue(expression: 'EdgeInsets.zero'),
        ),
        throwsA(isA<ValueCoercionException>()),
      );
    });

    test('throws on invalid literal', () {
      expect(
        () => coercer.coerce(_prop('int'), const LiteralValue('abc')),
        throwsA(isA<ValueCoercionException>()),
      );
    });
  });
}
