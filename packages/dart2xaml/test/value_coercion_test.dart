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

    test('coerces border radius literals', () {
      final single =
          coercer.coerce(_prop('BorderRadius'), const LiteralValue('8'));
      expect(
        single.expression,
        'const BorderRadius.all(Radius.circular(8))',
      );
      final corners = coercer.coerce(
        _prop('BorderRadius'),
        const LiteralValue('1,2,3,4'),
      );
      expect(
        corners.expression,
        'const BorderRadius.only(topLeft: Radius.circular(1), topRight: Radius.circular(2), bottomRight: Radius.circular(3), bottomLeft: Radius.circular(4))',
      );
      expect(single.isConst, isTrue);
    });

    test('coerces text align literal', () {
      final result =
          coercer.coerce(_prop('TextAlign'), const LiteralValue('center'));
      expect(result.expression, 'TextAlign.center');
      expect(result.isConst, isTrue);
    });

    test('coerces floating action button location literals', () {
      final result = coercer.coerce(
        _prop('FloatingActionButtonLocation'),
        const LiteralValue('endFloat'),
      );
      expect(
        result.expression,
        'FloatingActionButtonLocation.endFloat',
      );
      expect(result.isConst, isTrue);
    });

    test('passes expression values', () {
      final result = coercer.coerce(
        _prop('EdgeInsets'),
        const ExpressionValue(expression: 'EdgeInsets.zero'),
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

    test('coerces TextStyle expression into const form', () {
      final result = coercer.coerce(
        _prop('TextStyle'),
        const ExpressionValue(expression: 'TextStyle(fontSize: 32)'),
      );
      expect(result.expression, 'const TextStyle(fontSize: 32)');
      expect(result.isConst, isTrue);
    });

    test('coerces Color expression referencing palette', () {
      final result = coercer.coerce(
        _prop('Color'),
        const ExpressionValue(expression: 'Colors.green.shade200'),
      );
      expect(result.expression, 'Colors.green.shade200');
      expect(result.isConst, isTrue);
    });

    test('allows ThemeData expressions but marks non-const', () {
      final result = coercer.coerce(
        _prop('ThemeData'),
        const ExpressionValue(expression: 'ThemeData.light()'),
      );
      expect(result.expression, 'ThemeData.light()');
      expect(result.isConst, isFalse);
    });

    test('rejects non-const widget expressions by default', () {
      expect(
        () => coercer.coerce(
          _prop('Widget'),
          const ExpressionValue(expression: 'Text(\'hi\')'),
        ),
        throwsA(isA<ValueCoercionException>()),
      );
    });

    test('allows Icons expression for IconData', () {
      final result = coercer.coerce(
        _prop('IconData'),
        const ExpressionValue(expression: 'Icons.add'),
      );
      expect(result.expression, 'Icons.add');
      expect(result.isConst, isTrue);
    });

    test('rejects const BorderRadius.circular expressions', () {
      expect(
        () => coercer.coerce(
          _prop('BorderRadius'),
          const ExpressionValue(expression: 'const BorderRadius.circular(8)'),
        ),
        throwsA(isA<ValueCoercionException>()),
      );
    });
  });
}
