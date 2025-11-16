/// Shared helpers for parsing markup-extension arguments.
///
/// The parser tokenizes `key=value` pairs while keeping nested markup
/// extensions (`{bind ...}`) and quoted literals intact so both the analyzer
/// and runtime loader can interpret the same syntax surface.
Map<String, String> parseMarkupExtensionArgs(String input) {
  if (input.isEmpty) {
    return const <String, String>{};
  }

  final result = <String, String>{};
  var index = 0;

  while (index < input.length) {
    index = _skipWhitespace(input, index);
    if (index >= input.length) {
      break;
    }

    final keyStart = index;
    while (index < input.length) {
      final char = input[index];
      if (_isWhitespace(char.codeUnitAt(0)) || char == '=') {
        break;
      }
      index++;
    }
    if (index >= input.length) {
      break;
    }

    final key = input.substring(keyStart, index).trim();
    if (key.isEmpty) {
      index++;
      continue;
    }

    index = _skipWhitespace(input, index);
    if (index >= input.length || input[index] != '=') {
      result.putIfAbsent(key, () => '');
      continue;
    }
    index++;

    index = _skipWhitespace(input, index);
    if (index >= input.length) {
      result[key] = '';
      break;
    }

    final parsed = _consumeValue(input, index);
    result[key] = parsed.value;
    index = parsed.position;
  }

  return result;
}

({String value, int position}) _consumeValue(String input, int start) {
  if (start >= input.length) {
    return (value: '', position: input.length);
  }

  final char = input[start];
  if (char == '"' || char == '\'') {
    return _consumeQuotedValue(input, start, char);
  }
  if (char == '{') {
    return _consumeBracedValue(input, start);
  }

  var index = start;
  while (index < input.length && !_isWhitespace(input.codeUnitAt(index))) {
    index++;
  }
  return (value: input.substring(start, index), position: index);
}

({String value, int position}) _consumeQuotedValue(
  String input,
  int start,
  String quote,
) {
  final buffer = StringBuffer();
  var index = start + 1;
  while (index < input.length) {
    final char = input[index];
    if (char == quote) {
      index++;
      break;
    }
    buffer.write(char);
    index++;
  }
  return (value: buffer.toString(), position: index);
}

({String value, int position}) _consumeBracedValue(String input, int start) {
  final buffer = StringBuffer();
  var index = start;
  var depth = 0;
  String? quote;

  while (index < input.length) {
    final char = input[index];
    buffer.write(char);

    if (quote != null) {
      if (char == quote) {
        quote = null;
      }
    } else if (char == '"' || char == '\'') {
      quote = char;
    } else if (char == '{') {
      depth++;
    } else if (char == '}') {
      depth--;
      if (depth == 0) {
        index++;
        break;
      }
    }
    index++;
  }

  return (value: buffer.toString(), position: index);
}

int _skipWhitespace(String input, int index) {
  var current = index;
  while (current < input.length && _isWhitespace(input.codeUnitAt(current))) {
    current++;
  }
  return current;
}

bool _isWhitespace(int codeUnit) =>
    codeUnit == 0x20 ||
    codeUnit == 0x09 ||
    codeUnit == 0x0A ||
    codeUnit == 0x0D;
