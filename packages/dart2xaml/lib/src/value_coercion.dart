/// Converts literal XAML values into typed Dart expressions.
library;

import 'ast.dart';
import 'registry.dart';

/// Thrown when a literal cannot be coerced into the target type.
class ValueCoercionException implements FormatException {
  ValueCoercionException(this.message, [this.source, this.offset]);

  @override
  final String? source;

  @override
  final int? offset;

  @override
  final String message;
}

/// Result of converting a literal value to a Dart expression.
class CoercionResult {
  const CoercionResult({
    required this.expression,
    required this.isConst,
  });

  final String expression;
  final bool isConst;
}

typedef LiteralConverter = CoercionResult Function(
  String input,
  PropertyMetadata metadata,
);

/// Registry of converters keyed by Dart type names.
class ValueConverterRegistry {
  ValueConverterRegistry(this._converters);

  factory ValueConverterRegistry.standard() {
    return ValueConverterRegistry({
      'String': _stringConverter,
      'int': _intConverter,
      'double': _doubleConverter,
      'num': _numConverter,
      'bool': _boolConverter,
      'Color': _colorConverter,
      'EdgeInsets': _edgeInsetsConverter,
      'EdgeInsetsGeometry': _edgeInsetsConverter,
      'Duration': _durationConverter,
      'Alignment': _enumConverter(
        'Alignment',
        {
          'center': 'Alignment.center',
          'topLeft': 'Alignment.topLeft',
          'topRight': 'Alignment.topRight',
          'bottomLeft': 'Alignment.bottomLeft',
          'bottomRight': 'Alignment.bottomRight',
          'topCenter': 'Alignment.topCenter',
          'bottomCenter': 'Alignment.bottomCenter',
          'centerLeft': 'Alignment.centerLeft',
          'centerRight': 'Alignment.centerRight',
        },
      ),
      'MainAxisAlignment': _enumConverter(
        'MainAxisAlignment',
        {
          'start': 'MainAxisAlignment.start',
          'end': 'MainAxisAlignment.end',
          'center': 'MainAxisAlignment.center',
          'spacebetween': 'MainAxisAlignment.spaceBetween',
          'spacearound': 'MainAxisAlignment.spaceAround',
          'spaceevenly': 'MainAxisAlignment.spaceEvenly',
        },
      ),
      'CrossAxisAlignment': _enumConverter(
        'CrossAxisAlignment',
        {
          'start': 'CrossAxisAlignment.start',
          'end': 'CrossAxisAlignment.end',
          'center': 'CrossAxisAlignment.center',
          'stretch': 'CrossAxisAlignment.stretch',
          'baseline': 'CrossAxisAlignment.baseline',
        },
      ),
      'MainAxisSize': _enumConverter(
        'MainAxisSize',
        {
          'min': 'MainAxisSize.min',
          'max': 'MainAxisSize.max',
        },
      ),
      'Axis': _enumConverter(
        'Axis',
        {
          'horizontal': 'Axis.horizontal',
          'vertical': 'Axis.vertical',
        },
      ),
    });
  }

  final Map<String, LiteralConverter> _converters;

  LiteralConverter? operator [](String typeName) => _converters[typeName];

  ValueConverterRegistry register(String typeName, LiteralConverter converter) {
    final updated = Map<String, LiteralConverter>.from(_converters)
      ..[typeName] = converter;
    return ValueConverterRegistry(updated);
  }
}

/// Converts literal values to Dart expressions by inspecting metadata.
class PropertyValueCoercer {
  PropertyValueCoercer({ValueConverterRegistry? registry})
      : registry = registry ?? ValueConverterRegistry.standard();

  final ValueConverterRegistry registry;

  CoercionResult coerce(PropertyMetadata metadata, XamlValue value) {
    if (value is ExpressionValue) {
      if (!metadata.supportsExpression) {
        throw ValueCoercionException(
          'Property ${metadata.name} does not allow expressions.',
        );
      }
      return CoercionResult(
        expression: value.expression,
        isConst: value.isConst,
      );
    }

    if (value is! LiteralValue) {
      throw ValueCoercionException(
        'Only literal values are supported for ${metadata.name} at this stage.',
      );
    }

    final converter = registry[metadata.type];
    if (converter == null) {
      // Default to treating the literal as a raw Dart expression string.
      return CoercionResult(
        expression: value.text,
        isConst: false,
      );
    }
    return converter(value.text, metadata);
  }
}

CoercionResult _stringConverter(String input, PropertyMetadata metadata) {
  return CoercionResult(
    expression: _quotedString(input),
    isConst: true,
  );
}

CoercionResult _intConverter(String input, PropertyMetadata metadata) {
  final value = int.tryParse(input);
  if (value == null) {
    throw ValueCoercionException('Invalid integer literal: $input');
  }
  return CoercionResult(
    expression: value.toString(),
    isConst: true,
  );
}

CoercionResult _doubleConverter(String input, PropertyMetadata metadata) {
  final value = double.tryParse(input);
  if (value == null) {
    throw ValueCoercionException('Invalid double literal: $input');
  }
  final text = value.toString();
  return CoercionResult(
    expression: text.contains('.') ? text : '$text.0',
    isConst: true,
  );
}

CoercionResult _numConverter(String input, PropertyMetadata metadata) {
  return _doubleConverter(input, metadata);
}

CoercionResult _boolConverter(String input, PropertyMetadata metadata) {
  final lower = input.toLowerCase();
  if (lower == 'true' || lower == 'false') {
    return CoercionResult(
      expression: lower,
      isConst: true,
    );
  }
  throw ValueCoercionException('Invalid bool literal: $input');
}

CoercionResult _colorConverter(String input, PropertyMetadata metadata) {
  final normalized = input.replaceAll('#', '').toUpperCase();
  final hex = switch (normalized.length) {
    6 => 'FF$normalized',
    8 => normalized,
    _ => throw ValueCoercionException(
        'Colors must be #RRGGBB or #AARRGGBB (got $input)',
      ),
  };
  final value = int.tryParse(hex, radix: 16);
  if (value == null) {
    throw ValueCoercionException('Invalid color literal: $input');
  }
  final expression = 'const Color(0x${hex.padLeft(8, '0')})';
  return CoercionResult(
    expression: expression,
    isConst: true,
  );
}

CoercionResult _edgeInsetsConverter(String input, PropertyMetadata metadata) {
  final tokens = input.split(',').map((token) => token.trim()).toList()
    ..removeWhere((token) => token.isEmpty);
  if (tokens.isEmpty) {
    throw ValueCoercionException('EdgeInsets cannot be empty.');
  }

  List<double> parseNumbers(List<String> source) {
    final values = <double>[];
    for (final token in source) {
      final parsed = double.tryParse(token);
      if (parsed == null) {
        throw ValueCoercionException('Invalid number "$token" in EdgeInsets.');
      }
      values.add(parsed);
    }
    return values;
  }

  String expression;
  if (tokens.length == 1) {
    final numbers = parseNumbers(tokens);
    expression = 'const EdgeInsets.all(${_formatDouble(numbers.first)})';
  } else if (tokens.length == 2) {
    final numbers = parseNumbers(tokens);
    expression =
        'const EdgeInsets.symmetric(horizontal: ${_formatDouble(numbers[0])}, vertical: ${_formatDouble(numbers[1])})';
  } else if (tokens.length == 4) {
    final numbers = parseNumbers(tokens);
    expression =
        'const EdgeInsets.fromLTRB(${_formatDouble(numbers[0])}, ${_formatDouble(numbers[1])}, ${_formatDouble(numbers[2])}, ${_formatDouble(numbers[3])})';
  } else {
    throw ValueCoercionException(
      'EdgeInsets literal must have 1, 2, or 4 values (got ${tokens.length}).',
    );
  }

  return CoercionResult(expression: expression, isConst: true);
}

CoercionResult Function(String, PropertyMetadata) _enumConverter(
  String typeName,
  Map<String, String> values,
) {
  return (input, metadata) {
    final key = input.replaceAll(RegExp(r'\s+'), '').toLowerCase();
    final expression = values[key];
    if (expression == null) {
      throw ValueCoercionException(
        'Unknown $typeName value "$input". Expected one of ${values.keys}.',
      );
    }
    return CoercionResult(expression: expression, isConst: true);
  };
}

CoercionResult _durationConverter(String input, PropertyMetadata metadata) {
  final tokens = input.split(':');
  if (tokens.length != 3) {
    throw ValueCoercionException(
      'Duration literal must be HH:MM:SS (got $input)',
    );
  }
  final hours = int.tryParse(tokens[0]);
  final minutes = int.tryParse(tokens[1]);
  final totalSeconds = double.tryParse(tokens[2]);
  if (hours == null || minutes == null || totalSeconds == null) {
    throw ValueCoercionException('Invalid duration literal: $input');
  }
  final secs = totalSeconds.truncate();
  final millis = ((totalSeconds - secs) * 1000).round();
  return CoercionResult(
    expression:
        'const Duration(hours: $hours, minutes: $minutes, seconds: $secs, milliseconds: $millis)',
    isConst: true,
  );
}

String _quotedString(String value) {
  final escaped = value
      .replaceAll(r'\', r'\\')
      .replaceAll("'", r"\'")
      .replaceAll('\n', r'\n');
  return "'$escaped'";
}

String _formatDouble(double value) {
  if (value.isNaN || !value.isFinite) {
    throw ValueCoercionException('EdgeInsets contains invalid number $value');
  }
  if (value == value.roundToDouble()) {
    return value.toStringAsFixed(0);
  }
  final text = value.toString();
  return text.contains('.') ? text : '$text.0';
}
