/// Parser that converts XAML text into AST nodes with location info.
library;

import 'package:xml/xml_events.dart';

import 'ast.dart';
import 'markup_extension_parser.dart';

class XamlParser {
  XamlDocument parse(
    String source, {
    Uri? uri,
  }) {
    final builder = _XamlAstBuilder(
      source: source,
      uri: uri,
    );
    return builder.build();
  }
}

class _XamlAstBuilder {
  _XamlAstBuilder({
    required this.source,
    required this.uri,
  }) : _lineTracker = _LineTracker(source);

  final String source;
  final Uri? uri;
  final _LineTracker _lineTracker;
  final List<_Frame> _stack = [];
  final List<_NamespaceScope> _namespaceStack = [];
  ElementNode? _root;

  XamlDocument build() {
    final events = parseEvents(
      source,
      withBuffer: true,
      withLocation: true,
      withParent: true,
      validateDocument: true,
      validateNesting: true,
    );
    for (final event in events) {
      if (event is XmlStartElementEvent) {
        _handleStartElement(event);
      } else if (event is XmlEndElementEvent) {
        _closeCurrentFrame();
      } else if (event is XmlTextEvent) {
        _handleText(event.text, event.start, event.stop);
      } else if (event is XmlCDATAEvent) {
        _handleCdata(event.text, event.start, event.stop);
      }
    }
    if (_root == null) {
      throw StateError('No root element found in XAML document.');
    }
    final documentLocation = _createLocation(0, source.length);
    return XamlDocument(root: _root!, location: documentLocation);
  }

  void _handleStartElement(XmlStartElementEvent event) {
    final parentScope =
        _namespaceStack.isEmpty ? _NamespaceScope.root() : _namespaceStack.last;
    final currentScope = parentScope.child();
    final attributeSpans = _scanAttributeSpans(event);
    final attributes = _zipAttributes(event.attributes, attributeSpans);

    for (final attr in attributes) {
      if (_isNamespaceAttribute(attr.name)) {
        final prefix = _namespacePrefix(attr.name);
        currentScope.set(prefix, attr.value.trim());
      }
    }

    final nameInfo = _NameInfo.parse(event.name);
    final namespaceUri = currentScope.lookup(nameInfo.prefix);
    final frameLocation = _createLocation(event.start, event.stop);

    if (nameInfo.isPropertyElement) {
      final propertyFrame = _PropertyFrame(
        nameInfo: nameInfo,
        namespaceUri: namespaceUri,
        namespacePrefix: nameInfo.prefix,
        location: frameLocation,
      );
      _stack.add(propertyFrame);
    } else {
      final elementFrame = _ElementFrame(
        nameInfo: nameInfo,
        namespaceUri: namespaceUri,
        namespacePrefix: nameInfo.prefix,
        location: frameLocation,
        isDirective: nameInfo.prefix == 'x',
      );
      _stack.add(elementFrame);
    }
    _namespaceStack.add(currentScope);

    final currentFrame = _stack.last;
    for (final attr in attributes) {
      if (_isNamespaceAttribute(attr.name)) {
        continue;
      }
      final attrInfo = _NameInfo.parse(attr.name);
      final propertyName =
          (attrInfo.propertyName ?? attrInfo.localName).trim();
      final ownerName = attrInfo.propertyOwner;
      final ownerNamespaceUri = ownerName == null
          ? null
          : _attributeOwnerNamespace(
              currentScope,
              attrInfo.prefix,
              namespaceUri,
            );
      final ownerNamespacePrefix = ownerName == null
          ? null
          : (attrInfo.prefix.isNotEmpty
              ? attrInfo.prefix
              : currentFrame.namespacePrefix);
      final value = _parseValue(attr.value.trim());
      if (attr.prefix == 'x') {
        currentFrame.directives.add(
          DirectiveNode(
            name: attr.localName,
            value: value,
            location: attr.location,
          ),
        );
      } else {
        currentFrame.properties.add(
          PropertyNode(
            name: propertyName,
            ownerName: ownerName,
            ownerNamespaceUri: ownerNamespaceUri,
            ownerNamespacePrefix: ownerNamespacePrefix,
            value: value,
            location: attr.location,
          ),
        );
      }
    }

    if (event.isSelfClosing) {
      _closeCurrentFrame();
    }
  }

  String? _attributeOwnerNamespace(
    _NamespaceScope scope,
    String prefix,
    String fallbackNamespace,
  ) {
    if (prefix.isNotEmpty) {
      final resolved = scope.lookup(prefix);
      if (resolved.isNotEmpty) {
        return resolved;
      }
    }
    if (fallbackNamespace.isNotEmpty) {
      return fallbackNamespace;
    }
    final defaultNamespace = scope.lookup('');
    if (defaultNamespace.isNotEmpty) {
      return defaultNamespace;
    }
    return null;
  }

  void _closeCurrentFrame() {
    if (_stack.isEmpty) {
      return;
    }
    final frame = _stack.removeLast();
    _namespaceStack.removeLast();
    if (frame is _PropertyFrame) {
      final node = frame.build();
      if (_stack.isEmpty) {
        throw StateError('Property element "${node.name}" has no parent.');
      }
      _stack.last.propertyElements.add(node);
      return;
    }
    if (frame is _ElementFrame) {
      final node = frame.build();
      if (_stack.isEmpty) {
        _root = node;
      } else {
        _stack.last.children.add(node);
      }
    }
  }

  void _handleText(String raw, int? start, int? stop) {
    if (_stack.isEmpty) {
      return;
    }
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      return;
    }
    final absoluteStart = _trimmedStart(raw, start);
    final absoluteEnd = absoluteStart + trimmed.length;
    final location = _createLocation(absoluteStart, absoluteEnd);
    _stack.last.children.add(
      TextNode(
        text: trimmed,
        location: location,
      ),
    );
  }

  void _handleCdata(String text, int? start, int? stop) {
    if (_stack.isEmpty) {
      return;
    }
    if (start == null || stop == null) {
      _stack.last.children.add(
        TextNode(text: text, location: XamlLocation.unknown),
      );
      return;
    }
    final dataStart = start + 9; // <![CDATA[
    final dataEnd = stop - 3; // ]]>
    final spanStart = dataEnd > dataStart ? dataStart : start;
    final spanEnd = dataEnd > dataStart ? dataEnd : stop;
    final location = _createLocation(spanStart, spanEnd);
    _stack.last.children.add(
      TextNode(
        text: text,
        location: location,
      ),
    );
  }

  List<_AttributeSnapshot> _zipAttributes(
    List<XmlEventAttribute> attributes,
    List<_AttributeSpan> spans,
  ) {
    final result = <_AttributeSnapshot>[];
    for (var i = 0; i < attributes.length; i++) {
    final attribute = attributes[i];
    final span = i < spans.length ? spans[i] : null;
    result.add(
        _AttributeSnapshot(
          name: attribute.name,
          value: attribute.value,
          prefix: _attributePrefix(attribute.name),
          localName: _attributeLocalName(attribute.name),
          location: span == null
              ? XamlLocation.unknown
              : _createLocation(span.start, span.end),
        ),
      );
    }
    return result;
  }

  List<_AttributeSpan> _scanAttributeSpans(XmlStartElementEvent event) {
    final start = event.start;
    final stop = event.stop;
    if (start == null || stop == null || start < 0 || stop <= start) {
      return const <_AttributeSpan>[];
    }
    final buffer = source.substring(start, stop);
    final spans = <_AttributeSpan>[];
    var index = 0;
    if (buffer.startsWith('<')) {
      index++;
    }
    while (index < buffer.length &&
        !_isWhitespace(buffer.codeUnitAt(index)) &&
        buffer[index] != '>' &&
        buffer[index] != '/') {
      index++;
    }
    while (index < buffer.length) {
      index = _consumeWhitespace(buffer, index);
      if (index >= buffer.length) {
        break;
      }
      final char = buffer[index];
      if (char == '>' || char == '/') {
        break;
      }
      final attrStart = index;
      while (index < buffer.length &&
          !_isWhitespace(buffer.codeUnitAt(index)) &&
          buffer[index] != '=' &&
          buffer[index] != '>') {
        index++;
      }
      final nameEnd = index;
      index = _consumeWhitespace(buffer, index);
      if (index < buffer.length && buffer[index] == '=') {
        index++;
        index = _consumeWhitespace(buffer, index);
        if (index < buffer.length) {
          final quote = buffer[index];
          if (quote == '"' || quote == '\'') {
            index++;
            while (index < buffer.length && buffer[index] != quote) {
              index++;
            }
            if (index < buffer.length) {
              index++;
            }
          } else {
            while (index < buffer.length &&
                !_isWhitespace(buffer.codeUnitAt(index)) &&
                buffer[index] != '>') {
              index++;
            }
          }
        }
      }
      spans.add(
        _AttributeSpan(
          start: start + attrStart,
          end: start + index,
          name: buffer.substring(attrStart, nameEnd),
        ),
      );
    }
    return spans;
  }

  int _consumeWhitespace(String buffer, int index) {
    while (index < buffer.length && _isWhitespace(buffer.codeUnitAt(index))) {
      index++;
    }
    return index;
  }

  XamlLocation _createLocation(int? start, int? stop) {
    if (start == null || stop == null || start < 0 || stop < start) {
      return XamlLocation.unknown;
    }
    final position = _lineTracker.positionOf(start);
    return XamlLocation(
      uri: uri,
      offset: start,
      line: position.line,
      column: position.column,
      length: stop - start,
    );
  }

  int _trimmedStart(String value, int? start) {
    final offset = start ?? 0;
    var relative = 0;
    while (relative < value.length) {
      final code = value.codeUnitAt(relative);
      if (!_isWhitespace(code)) {
        break;
      }
      relative++;
    }
    return offset + relative;
  }

  static bool _isNamespaceAttribute(String name) =>
      name == 'xmlns' || name.startsWith('xmlns:');

  static String _namespacePrefix(String name) {
    if (name == 'xmlns') {
      return '';
    }
    return name.substring(name.indexOf(':') + 1);
  }

  static String _attributePrefix(String name) {
    final index = name.indexOf(':');
    return index == -1 ? '' : name.substring(0, index);
  }

  static String _attributeLocalName(String name) {
    final index = name.indexOf(':');
    return index == -1 ? name : name.substring(index + 1);
  }

  static bool _isWhitespace(int codeUnit) =>
      codeUnit == 0x20 ||
      codeUnit == 0x09 ||
      codeUnit == 0x0A ||
      codeUnit == 0x0D;
}

abstract class _Frame {
  _Frame({
    required this.nameInfo,
    required this.namespaceUri,
    required this.namespacePrefix,
    required this.location,
  });

  final _NameInfo nameInfo;
  final String namespaceUri;
  final String? namespacePrefix;
  final XamlLocation location;
  final List<PropertyNode> properties = [];
  final List<DirectiveNode> directives = [];
  final List<XamlNode> children = [];
  final List<PropertyElementNode> propertyElements = [];
}

class _ElementFrame extends _Frame {
  _ElementFrame({
    required super.nameInfo,
    required super.namespaceUri,
    required super.namespacePrefix,
    required super.location,
    required this.isDirective,
  });

  final bool isDirective;

  ElementNode build() {
    return ElementNode(
      namespaceUri: namespaceUri,
      namespacePrefix: namespacePrefix,
      name: nameInfo.localName,
      properties: List<PropertyNode>.unmodifiable(properties),
      propertyElements:
          List<PropertyElementNode>.unmodifiable(propertyElements),
      children: List<XamlNode>.unmodifiable(children),
      directives: List<DirectiveNode>.unmodifiable(directives),
      isDirective: isDirective,
      location: location,
    );
  }
}

class _PropertyFrame extends _Frame {
  _PropertyFrame({
    required super.nameInfo,
    required super.namespaceUri,
    required super.namespacePrefix,
    required super.location,
  });

  PropertyElementNode build() {
    return PropertyElementNode(
      ownerName: nameInfo.propertyOwner ?? '',
      name: nameInfo.propertyName ?? '',
      namespaceUri: namespaceUri,
      namespacePrefix: namespacePrefix,
      properties: List<PropertyNode>.unmodifiable(properties),
      propertyElements:
          List<PropertyElementNode>.unmodifiable(propertyElements),
      children: List<XamlNode>.unmodifiable(children),
      directives: List<DirectiveNode>.unmodifiable(directives),
      location: location,
    );
  }
}

class _NamespaceScope {
  _NamespaceScope(this._bindings);

  factory _NamespaceScope.root() => _NamespaceScope({'': ''});

  final Map<String, String> _bindings;

  _NamespaceScope child() => _NamespaceScope(Map<String, String>.from(_bindings));

  void set(String prefix, String uri) {
    _bindings[prefix] = uri;
  }

  String lookup(String? prefix) => _bindings[prefix ?? ''] ?? '';
}

class _NameInfo {
  _NameInfo({
    required this.prefix,
    required this.localName,
    this.propertyOwner,
    this.propertyName,
  });

  final String prefix;
  final String localName;
  final String? propertyOwner;
  final String? propertyName;

  bool get isPropertyElement => propertyOwner != null && propertyName != null;

  static _NameInfo parse(String name) {
    final colonIndex = name.indexOf(':');
    final prefix = colonIndex == -1 ? '' : name.substring(0, colonIndex);
    final local =
        colonIndex == -1 ? name : name.substring(colonIndex + 1);
    final dotIndex = local.indexOf('.');
    if (dotIndex == -1) {
      return _NameInfo(prefix: prefix, localName: local);
    }
    final owner = local.substring(0, dotIndex);
    final property = local.substring(dotIndex + 1);
    return _NameInfo(
      prefix: prefix,
      localName: local,
      propertyOwner: owner,
      propertyName: property,
    );
  }
}

class _AttributeSpan {
  _AttributeSpan({
    required this.start,
    required this.end,
    required this.name,
  });

  final int start;
  final int end;
  final String name;
}

class _AttributeSnapshot {
  _AttributeSnapshot({
    required this.name,
    required this.value,
    required this.prefix,
    required this.localName,
    required this.location,
  });

  final String name;
  final String value;
  final String prefix;
  final String localName;
  final XamlLocation location;
}

class _LineTracker {
  _LineTracker(String source) : _lineOffsets = _computeOffsets(source);

  final List<int> _lineOffsets;

  static List<int> _computeOffsets(String input) {
    final offsets = <int>[0];
    for (var i = 0; i < input.length; i++) {
      final code = input.codeUnitAt(i);
      if (code == 0x0A) {
        offsets.add(i + 1);
      } else if (code == 0x0D) {
        if (i + 1 < input.length && input.codeUnitAt(i + 1) == 0x0A) {
          offsets.add(i + 2);
          i++;
        } else {
          offsets.add(i + 1);
        }
      }
    }
    return offsets;
  }

  _LinePosition positionOf(int offset) {
    if (_lineOffsets.isEmpty) {
      return const _LinePosition(line: 1, column: 1);
    }
    var low = 0;
    var high = _lineOffsets.length - 1;
    while (low <= high) {
      final mid = (low + high) >> 1;
      final value = _lineOffsets[mid];
      if (value <= offset) {
        low = mid + 1;
      } else {
        high = mid - 1;
      }
    }
    final lineIndex = (low - 1).clamp(0, _lineOffsets.length - 1);
    final lineStart = _lineOffsets[lineIndex];
    return _LinePosition(
      line: lineIndex + 1,
      column: (offset - lineStart) + 1,
    );
  }
}

class _LinePosition {
  const _LinePosition({
    required this.line,
    required this.column,
  });

  final int line;
  final int column;
}

XamlValue _parseValue(String text) {
  if (text.startsWith('{') && text.endsWith('}')) {
    final inner = text.substring(1, text.length - 1).trim();
    final spaceIndex = inner.indexOf(' ');
    final keyword =
        (spaceIndex == -1 ? inner : inner.substring(0, spaceIndex)).trim();
    final argsString =
        spaceIndex == -1 ? '' : inner.substring(spaceIndex + 1).trim();

    switch (keyword) {
      case 'bind':
        return BindingValue(_parseBinding(argsString));
      case 'res':
        final args = parseMarkupExtensionArgs(argsString);
        return ResourceValue(
          key: args['key'] ?? '',
          isDynamic: (args['mode'] ?? '').toLowerCase() == 'dynamic',
        );
      case 'wire':
        final args = parseMarkupExtensionArgs(argsString);
        final arguments = args['args']
                ?.split(',')
                .map((e) => e.trim())
                .where((element) => element.isNotEmpty)
                .toList(growable: false) ??
            const <String>[];
        return WireValue(
          methodName: args['method'] ?? '',
          arguments: arguments,
        );
      case 'val':
        final expr = argsString.trim();
        final normalized = expr.trimLeft();
        return ExpressionValue(
          expression: expr,
          isConst: normalized.startsWith('const '),
        );
      case 'anim':
        return AnimationValue(argsString);
      case 'Trigger':
        final args = parseMarkupExtensionArgs(argsString);
        final bindingArg = args['binding'];
        BindingExpression? binding;
        if (bindingArg != null) {
          final parsed = _parseValue(bindingArg);
          if (parsed is BindingValue) {
            binding = parsed.binding;
          } else if (parsed is LiteralValue) {
            binding = BindingExpression(path: parsed.text);
          }
        }
        if (binding == null) {
          throw ArgumentError('Trigger requires a binding argument.');
        }
        XamlValue? equalsValue;
        final equalsArg = args['equals'];
        if (equalsArg != null) {
          equalsValue = _parseValue(equalsArg);
        }
        final negateFlag =
            (args['negate'] ?? args['not'] ?? 'false').toLowerCase() == 'true';
        return TriggerValue(
          state: args['state'] ?? '',
          binding: binding,
          equals: equalsValue,
          valueType: args['type'],
          negate: negateFlag,
        );
    }
  }

  return LiteralValue(text);
}

BindingExpression _parseBinding(String argsString) {
  final args = parseMarkupExtensionArgs(argsString);
  final modeValue = args['mode'];
  return BindingExpression(
    path: args['path'] ?? '',
    target: args['target'],
    source: _bindingSourceFromString(args['source']),
    converter: args['converter'],
    converterParameter: args['converterParameter'],
    mode: _bindingModeFromString(modeValue),
  );
}

BindingSourceDescriptor? _bindingSourceFromString(String? raw) {
  if (raw == null) {
    return null;
  }
  final trimmed = raw.trim();
  if (trimmed.isEmpty) {
    return null;
  }
  final normalized = trimmed.toLowerCase();
  if (normalized == 'vm' || normalized == 'viewmodel') {
    return const BindingSourceDescriptor.viewModel();
  }
  if (normalized == 'resource' || normalized == 'resources') {
    return const BindingSourceDescriptor.resource();
  }
  if (normalized.startsWith('elementname') ||
      normalized.startsWith('element')) {
    final name = _extractBindingSourceName(trimmed);
    if (name != null && name.isNotEmpty) {
      return BindingSourceDescriptor.element(name);
    }
    return null;
  }
  if (normalized.startsWith('template')) {
    final name = _extractBindingSourceName(trimmed);
    if (name != null && name.isNotEmpty) {
      return BindingSourceDescriptor.template(name);
    }
    return null;
  }
  return null;
}

String? _extractBindingSourceName(String raw) {
  final separators = ['=', ':'];
  for (final separator in separators) {
    final index = raw.indexOf(separator);
    if (index != -1 && index < raw.length - 1) {
      return raw.substring(index + 1).trim();
    }
  }
  final spaceIndex = raw.indexOf(' ');
  if (spaceIndex != -1 && spaceIndex < raw.length - 1) {
    return raw.substring(spaceIndex + 1).trim();
  }
  return null;
}

BindingMode _bindingModeFromString(String? value) {
  if (value == null) {
    return BindingMode.oneWay;
  }
  for (final mode in BindingMode.values) {
    if (mode.name.toLowerCase() == value.toLowerCase()) {
      return mode;
    }
  }
  return BindingMode.oneWay;
}
