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
    this.literal,
  });

  final String expression;
  final bool isConst;
  final Object? literal;
}

typedef LiteralConverter = CoercionResult Function(
  String input,
  PropertyMetadata metadata,
);

typedef ExpressionConverter = CoercionResult Function(
  String input,
  PropertyMetadata metadata,
);

enum EdgeInsetsLiteralKind { all, symmetric, ltrb }

class EdgeInsetsLiteral {
  const EdgeInsetsLiteral._({
    required this.kind,
    this.value,
    this.horizontal,
    this.vertical,
    this.left,
    this.top,
    this.right,
    this.bottom,
  });

  const EdgeInsetsLiteral.all(double value)
      : this._(kind: EdgeInsetsLiteralKind.all, value: value);

  const EdgeInsetsLiteral.symmetric({
    required double horizontal,
    required double vertical,
  }) : this._(
          kind: EdgeInsetsLiteralKind.symmetric,
          horizontal: horizontal,
          vertical: vertical,
        );

  const EdgeInsetsLiteral.ltrb({
    required double left,
    required double top,
    required double right,
    required double bottom,
  }) : this._(
          kind: EdgeInsetsLiteralKind.ltrb,
          left: left,
          top: top,
          right: right,
          bottom: bottom,
        );

  final EdgeInsetsLiteralKind kind;
  final double? value;
  final double? horizontal;
  final double? vertical;
  final double? left;
  final double? top;
  final double? right;
  final double? bottom;
}

enum BorderRadiusLiteralKind { all, only }

class BorderRadiusLiteral {
  const BorderRadiusLiteral._({
    required this.kind,
    this.radius,
    this.topLeft,
    this.topRight,
    this.bottomRight,
    this.bottomLeft,
  });

  const BorderRadiusLiteral.all(double radius)
      : this._(
          kind: BorderRadiusLiteralKind.all,
          radius: radius,
        );

  const BorderRadiusLiteral.only({
    required double topLeft,
    required double topRight,
    required double bottomRight,
    required double bottomLeft,
  }) : this._(
          kind: BorderRadiusLiteralKind.only,
          topLeft: topLeft,
          topRight: topRight,
          bottomRight: bottomRight,
          bottomLeft: bottomLeft,
        );

  final BorderRadiusLiteralKind kind;
  final double? radius;
  final double? topLeft;
  final double? topRight;
  final double? bottomRight;
  final double? bottomLeft;
}

class DurationLiteral {
  const DurationLiteral({
    required this.hours,
    required this.minutes,
    required this.seconds,
    required this.milliseconds,
  });

  final int hours;
  final int minutes;
  final int seconds;
  final int milliseconds;
}

const Map<String, String> _alignmentEnumValues = {
  'center': 'Alignment.center',
  'topleft': 'Alignment.topLeft',
  'topright': 'Alignment.topRight',
  'bottomleft': 'Alignment.bottomLeft',
  'bottomright': 'Alignment.bottomRight',
  'topcenter': 'Alignment.topCenter',
  'bottomcenter': 'Alignment.bottomCenter',
  'centerleft': 'Alignment.centerLeft',
  'centerright': 'Alignment.centerRight',
};

const Map<String, String> _floatingActionButtonLocationValues = {
  'starttop': 'FloatingActionButtonLocation.startTop',
  'ministarttop': 'FloatingActionButtonLocation.miniStartTop',
  'centertop': 'FloatingActionButtonLocation.centerTop',
  'minicentertop': 'FloatingActionButtonLocation.miniCenterTop',
  'endtop': 'FloatingActionButtonLocation.endTop',
  'miniendtop': 'FloatingActionButtonLocation.miniEndTop',
  'startfloat': 'FloatingActionButtonLocation.startFloat',
  'ministartfloat': 'FloatingActionButtonLocation.miniStartFloat',
  'centerfloat': 'FloatingActionButtonLocation.centerFloat',
  'minicenterfloat': 'FloatingActionButtonLocation.miniCenterFloat',
  'endfloat': 'FloatingActionButtonLocation.endFloat',
  'miniendfloat': 'FloatingActionButtonLocation.miniEndFloat',
  'startdocked': 'FloatingActionButtonLocation.startDocked',
  'ministartdocked': 'FloatingActionButtonLocation.miniStartDocked',
  'centerdocked': 'FloatingActionButtonLocation.centerDocked',
  'minicenterdocked': 'FloatingActionButtonLocation.miniCenterDocked',
  'enddocked': 'FloatingActionButtonLocation.endDocked',
  'minienddocked': 'FloatingActionButtonLocation.miniEndDocked',
  'endcontained': 'FloatingActionButtonLocation.endContained',
};

const Map<String, String> _textInputTypeValues = {
  'datetime': 'TextInputType.datetime',
  'emailaddress': 'TextInputType.emailAddress',
  'multiline': 'TextInputType.multiline',
  'name': 'TextInputType.name',
  'none': 'TextInputType.none',
  'number': 'TextInputType.number',
  'phone': 'TextInputType.phone',
  'streetaddress': 'TextInputType.streetAddress',
  'text': 'TextInputType.text',
  'url': 'TextInputType.url',
  'visiblepassword': 'TextInputType.visiblePassword',
};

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
      'Alignment': _enumConverter('Alignment', _alignmentEnumValues),
      'AlignmentGeometry': _enumConverter(
        'AlignmentGeometry',
        _alignmentEnumValues,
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
      'TextAlign': _enumConverter(
        'TextAlign',
        {
          'left': 'TextAlign.left',
          'right': 'TextAlign.right',
          'center': 'TextAlign.center',
          'justify': 'TextAlign.justify',
          'start': 'TextAlign.start',
          'end': 'TextAlign.end',
        },
      ),
      'TextBaseline': _enumConverter(
        'TextBaseline',
        {
          'alphabetic': 'TextBaseline.alphabetic',
          'ideographic': 'TextBaseline.ideographic',
        },
      ),
      'WrapAlignment': _enumConverter(
        'WrapAlignment',
        {
          'start': 'WrapAlignment.start',
          'end': 'WrapAlignment.end',
          'center': 'WrapAlignment.center',
          'spacebetween': 'WrapAlignment.spaceBetween',
          'spacearound': 'WrapAlignment.spaceAround',
          'spaceevenly': 'WrapAlignment.spaceEvenly',
        },
      ),
      'AutovalidateMode': _enumConverter(
        'AutovalidateMode',
        {
          'disabled': 'AutovalidateMode.disabled',
          'always': 'AutovalidateMode.always',
          'onuserinteraction': 'AutovalidateMode.onUserInteraction',
        },
      ),
      'Clip': _enumConverter(
        'Clip',
        {
          'none': 'Clip.none',
          'hardedge': 'Clip.hardEdge',
          'antialias': 'Clip.antiAlias',
          'antialiaswithsavelayer': 'Clip.antiAliasWithSaveLayer',
        },
      ),
      'FlexFit': _enumConverter(
        'FlexFit',
        {
          'tight': 'FlexFit.tight',
          'loose': 'FlexFit.loose',
        },
      ),
      'StackFit': _enumConverter(
        'StackFit',
        {
          'loose': 'StackFit.loose',
          'expand': 'StackFit.expand',
          'passthrough': 'StackFit.passthrough',
        },
      ),
      'FloatingActionButtonLocation': _enumConverter(
        'FloatingActionButtonLocation',
        _floatingActionButtonLocationValues,
      ),
      'TextInputType': _enumConverter(
        'TextInputType',
        _textInputTypeValues,
      ),
      'BorderRadius': _borderRadiusConverter,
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

final Map<String, ExpressionConverter> _defaultExpressionConverters =
    Map<String, ExpressionConverter>.unmodifiable({
  'EdgeInsets': _constConstructorExpressionConverter(['EdgeInsets']),
  'EdgeInsetsGeometry': _constConstructorExpressionConverter(
    ['EdgeInsets', 'EdgeInsetsDirectional'],
  ),
  'BorderRadius': _borderRadiusExpressionConverter,
  'TextStyle': _constConstructorExpressionConverter(['TextStyle']),
  'Duration': _constConstructorExpressionConverter(['Duration']),
  'Color': _colorExpressionConverter,
  'IconData': _iconDataExpressionConverter,
  'ThemeData': _themeDataExpressionConverter,
  'ShapeBorder': _constConstructorExpressionConverter([
    'RoundedRectangleBorder',
    'ContinuousRectangleBorder',
    'BeveledRectangleBorder',
    'StadiumBorder',
    'CircleBorder',
    'UnderlineInputBorder',
    'OutlineInputBorder',
    'InputBorder',
  ]),
  'Decoration': _constConstructorExpressionConverter([
    'BoxDecoration',
    'ShapeDecoration',
    'FlutterLogoDecoration',
    'UnderlineTabIndicator',
  ]),
});

/// Converts literal values to Dart expressions by inspecting metadata.
class PropertyValueCoercer {
  PropertyValueCoercer({
    ValueConverterRegistry? registry,
    Map<String, ExpressionConverter>? expressionConverters,
  })  : registry = registry ?? ValueConverterRegistry.standard(),
        expressionConverters = Map<String, ExpressionConverter>.unmodifiable(
          expressionConverters ?? _defaultExpressionConverters,
        );

  final ValueConverterRegistry registry;
  final Map<String, ExpressionConverter> expressionConverters;

  CoercionResult coerce(PropertyMetadata metadata, XamlValue value) {
    if (value is ExpressionValue) {
      if (!metadata.supportsExpression) {
        throw ValueCoercionException(
          'Property ${metadata.name} does not allow expressions.',
        );
      }
      return _coerceExpression(metadata, value);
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
        literal: value.text,
      );
    }
    return converter(value.text, metadata);
  }

  CoercionResult _coerceExpression(
    PropertyMetadata metadata,
    ExpressionValue value,
  ) {
    final raw = value.expression.trim();
    if (raw.isEmpty) {
      throw ValueCoercionException(
        'Expression for ${metadata.name} cannot be empty.',
      );
    }
    final converter = expressionConverters[metadata.type];
    if (converter != null) {
      return converter(raw, metadata);
    }
    return _coerceDefaultExpression(raw, metadata);
  }

  CoercionResult _coerceDefaultExpression(
    String expression,
    PropertyMetadata metadata,
  ) {
    final trimmed = expression.trim();
    if (trimmed.startsWith('const ')) {
      return CoercionResult(expression: trimmed, isConst: true);
    }
    if (_isNumericLiteral(trimmed) ||
        _isBoolLiteral(trimmed) ||
        _isStringLiteral(trimmed)) {
      return CoercionResult(expression: trimmed, isConst: true);
    }
    throw ValueCoercionException(
      'Expression "${metadata.name}" must be const or use supported constructors.',
    );
  }
}

CoercionResult _stringConverter(String input, PropertyMetadata metadata) {
  return CoercionResult(
    expression: _quotedString(input),
    isConst: true,
    literal: input,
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
    literal: value,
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
    literal: value,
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
      literal: lower == 'true',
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
    literal: value,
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
  EdgeInsetsLiteral literal;
  if (tokens.length == 1) {
    final numbers = parseNumbers(tokens);
    expression = 'const EdgeInsets.all(${_formatDouble(numbers.first)})';
    literal = EdgeInsetsLiteral.all(numbers.first);
  } else if (tokens.length == 2) {
    final numbers = parseNumbers(tokens);
    expression =
        'const EdgeInsets.symmetric(horizontal: ${_formatDouble(numbers[0])}, vertical: ${_formatDouble(numbers[1])})';
    literal = EdgeInsetsLiteral.symmetric(
      horizontal: numbers[0],
      vertical: numbers[1],
    );
  } else if (tokens.length == 4) {
    final numbers = parseNumbers(tokens);
    expression =
        'const EdgeInsets.fromLTRB(${_formatDouble(numbers[0])}, ${_formatDouble(numbers[1])}, ${_formatDouble(numbers[2])}, ${_formatDouble(numbers[3])})';
    literal = EdgeInsetsLiteral.ltrb(
      left: numbers[0],
      top: numbers[1],
      right: numbers[2],
      bottom: numbers[3],
    );
  } else {
    throw ValueCoercionException(
      'EdgeInsets literal must have 1, 2, or 4 values (got ${tokens.length}).',
    );
  }

  return CoercionResult(
    expression: expression,
    isConst: true,
    literal: literal,
  );
}

CoercionResult _borderRadiusConverter(String input, PropertyMetadata metadata) {
  final tokens = input.split(',').map((token) => token.trim()).toList()
    ..removeWhere((token) => token.isEmpty);
  if (tokens.isEmpty) {
    throw ValueCoercionException('BorderRadius cannot be empty.');
  }

  List<double> parseNumbers(List<String> source) {
    final values = <double>[];
    for (final token in source) {
      final parsed = double.tryParse(token);
      if (parsed == null) {
        throw ValueCoercionException(
          'Invalid number "$token" in BorderRadius.',
        );
      }
      values.add(parsed);
    }
    return values;
  }

  String expression;
  BorderRadiusLiteral literal;
  if (tokens.length == 1) {
    final numbers = parseNumbers(tokens);
    expression =
        'const BorderRadius.all(Radius.circular(${_formatDouble(numbers.first)}))';
    literal = BorderRadiusLiteral.all(numbers.first);
  } else if (tokens.length == 4) {
    final numbers = parseNumbers(tokens);
    expression = 'const BorderRadius.only('
        'topLeft: Radius.circular(${_formatDouble(numbers[0])}), '
        'topRight: Radius.circular(${_formatDouble(numbers[1])}), '
        'bottomRight: Radius.circular(${_formatDouble(numbers[2])}), '
        'bottomLeft: Radius.circular(${_formatDouble(numbers[3])}))';
    literal = BorderRadiusLiteral.only(
      topLeft: numbers[0],
      topRight: numbers[1],
      bottomRight: numbers[2],
      bottomLeft: numbers[3],
    );
  } else {
    throw ValueCoercionException(
      'BorderRadius literal must have 1 or 4 values (got ${tokens.length}).',
    );
  }

  return CoercionResult(
    expression: expression,
    isConst: true,
    literal: literal,
  );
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
    return CoercionResult(
      expression: expression,
      isConst: true,
      literal: key,
    );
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
    literal: DurationLiteral(
      hours: hours,
      minutes: minutes,
      seconds: secs,
      milliseconds: millis,
    ),
  );
}

ExpressionConverter _constConstructorExpressionConverter(
  List<String> allowedTypes,
) {
  return (raw, metadata) {
    final trimmed = raw.trim();
    final hasConst = trimmed.startsWith('const ');
    final normalized =
        hasConst ? trimmed.substring(6).trimLeft() : trimmed;
    for (final typeName in allowedTypes) {
      if (_matchesTypeExpression(normalized, typeName)) {
        final isCall = normalized.contains('(');
        if (hasConst || !isCall) {
          return CoercionResult(expression: trimmed, isConst: true);
        }
        return CoercionResult(expression: 'const $normalized', isConst: true);
      }
    }
    throw ValueCoercionException(
      'Expressions for ${metadata.name} must start with one of ${allowedTypes.join(', ')}.',
    );
  };
}

bool _matchesTypeExpression(String expression, String typeName) {
  return expression.startsWith('$typeName.') ||
      expression.startsWith('$typeName(');
}

CoercionResult _colorExpressionConverter(
  String raw,
  PropertyMetadata metadata,
) {
  final trimmed = raw.trim();
  final hasConst = trimmed.startsWith('const ');
  final normalized =
      hasConst ? trimmed.substring(6).trimLeft() : trimmed;
  if (normalized.startsWith('Colors.')) {
    return CoercionResult(expression: normalized, isConst: true);
  }
  if (_matchesTypeExpression(normalized, 'Color')) {
    if (hasConst) {
      return CoercionResult(expression: trimmed, isConst: true);
    }
    return CoercionResult(expression: 'const $normalized', isConst: true);
  }
  throw ValueCoercionException(
    'Color expressions must use Colors.* or Color constructors.',
  );
}

CoercionResult _iconDataExpressionConverter(
  String raw,
  PropertyMetadata metadata,
) {
  final trimmed = raw.trim();
  final hasConst = trimmed.startsWith('const ');
  final normalized =
      hasConst ? trimmed.substring(6).trimLeft() : trimmed;
  if (normalized.startsWith('Icons.')) {
    return CoercionResult(expression: normalized, isConst: true);
  }
  if (_matchesTypeExpression(normalized, 'IconData')) {
    if (hasConst) {
      return CoercionResult(expression: trimmed, isConst: true);
    }
    return CoercionResult(expression: 'const $normalized', isConst: true);
  }
  throw ValueCoercionException(
    'IconData expressions must reference Icons.* or IconData constructors.',
  );
}

CoercionResult _borderRadiusExpressionConverter(
  String raw,
  PropertyMetadata metadata,
) {
  final trimmed = raw.trim();
  final hasConst = trimmed.startsWith('const ');
  final normalized =
      hasConst ? trimmed.substring(6).trimLeft() : trimmed;
  if (normalized.startsWith('BorderRadius.circular')) {
    if (hasConst) {
      throw ValueCoercionException(
        'BorderRadius.circular is not const.',
      );
    }
    return CoercionResult(expression: normalized, isConst: false);
  }
  return _constConstructorExpressionConverter(['BorderRadius'])(raw, metadata);
}

CoercionResult _themeDataExpressionConverter(
  String raw,
  PropertyMetadata metadata,
) {
  final trimmed = raw.trim();
  if (trimmed.startsWith('const ')) {
    throw ValueCoercionException('ThemeData constructors are not const.');
  }
  if (_matchesTypeExpression(trimmed, 'ThemeData')) {
    return CoercionResult(expression: trimmed, isConst: false);
  }
  throw ValueCoercionException(
    'Theme expressions must start with ThemeData.',
  );
}

bool _isNumericLiteral(String input) {
  return double.tryParse(input) != null;
}

bool _isBoolLiteral(String input) {
  return input == 'true' || input == 'false';
}

bool _isStringLiteral(String input) {
  if (input.length < 2) {
    return false;
  }
  final start = input.codeUnitAt(0);
  final end = input.codeUnitAt(input.length - 1);
  if ((start == 0x27 && end == 0x27) || (start == 0x22 && end == 0x22)) {
    return true;
  }
  return false;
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
