/// Basic parser that converts XAML text into AST nodes.
library;

import 'package:collection/collection.dart';
import 'package:xml/xml.dart';

import 'ast.dart';

class XamlParser {
  XamlDocument parse(
    String source, {
    Uri? uri,
  }) {
    final document = XmlDocument.parse(source);
    final rootElement = document.rootElement;
    final rootNode = _convertElement(rootElement, uri);
    return XamlDocument(
      root: rootNode,
      location: _locationOf(document, uri),
    );
  }

  ElementNode _convertElement(XmlElement element, Uri? uri) {
    final namespace = element.name.namespaceUri ?? element.name.prefix ?? '';
    final isDirective = element.name.prefix == 'x';
    final properties = <PropertyNode>[];
    final directives = <DirectiveNode>[];

    for (final attribute in element.attributes) {
      if (attribute.name.prefix == 'xmlns' || attribute.name.local == 'xmlns') {
        continue;
      }
      final prop = _convertAttribute(attribute, uri);
      if (prop is DirectiveNode) {
        directives.add(prop);
      } else if (prop is PropertyNode) {
        properties.add(prop);
      }
    }

    final children = <XamlNode>[];
    for (final child in element.children) {
      if (child is XmlElement) {
        children.add(_convertElement(child, uri));
      } else if (child is XmlText) {
        final text = child.text.trim();
        if (text.isNotEmpty) {
          children.add(
            TextNode(
              text: text,
              location: _locationOf(child, uri),
            ),
          );
        }
      }
    }

    return ElementNode(
      namespace: namespace,
      name: element.name.local,
      properties: properties,
      children: children,
      directives: directives,
      isDirective: isDirective,
      location: _locationOf(element, uri),
    );
  }

  XamlNode _convertAttribute(XmlAttribute attribute, Uri? uri) {
    final prefix = attribute.name.prefix ?? '';
    final name = attribute.name.local;
    final value = _parseValue(attribute.value.trim());
    final location = _locationOf(attribute, uri);

    if (prefix == 'x') {
      return DirectiveNode(
        name: name,
        value: value,
        location: location,
      );
    }

    return PropertyNode(
      name: name,
      value: value,
      location: location,
    );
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
          final args = _parseArgs(argsString);
          return ResourceValue(
            key: args['key'] ?? '',
            isDynamic: (args['mode'] ?? '').toLowerCase() == 'dynamic',
          );
        case 'wire':
          final args = _parseArgs(argsString);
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
          return ExpressionValue(
            expression: expr,
            isConst: expr.startsWith('const ') || !expr.contains('context'),
          );
        case 'anim':
          return AnimationValue(argsString);
        case 'Trigger':
          final args = _parseArgs(argsString);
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
              (args['negate'] ?? args['not'] ?? 'false').toLowerCase() ==
                  'true';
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
    final args = _parseArgs(argsString);
    final modeValue = args['mode'];
    return BindingExpression(
      path: args['path'] ?? '',
      target: args['target'],
      source: args['source'],
      converter: args['converter'],
      converterParameter: args['converterParameter'],
      mode: _bindingModeFromString(modeValue),
    );
  }

  BindingMode _bindingModeFromString(String? value) {
    if (value == null) {
      return BindingMode.oneWay;
    }
    return BindingMode.values.firstWhereOrNull(
          (mode) => mode.name.toLowerCase() == value.toLowerCase(),
        ) ??
        BindingMode.oneWay;
  }

  Map<String, String> _parseArgs(String input) {
    if (input.isEmpty) {
      return const <String, String>{};
    }
    final regExp = RegExp(
      r'''(\w+)=((?:"[^"]*")|(?:'[^']*')|(?:\{[^}]*\})|(?:[^\s]+))''',
    );
    final matches = regExp.allMatches(input);
    final result = <String, String>{};
    for (final match in matches) {
      final key = match.group(1);
      final value = match.group(2);
      if (key == null || value == null) {
        continue;
      }
      result[key] = value.trim().replaceAll(RegExp('^["\']|["\']\$'), '');
    }
    return result;
  }

  XamlLocation _locationOf(XmlNode node, Uri? uri) {
    return XamlLocation(
      uri: uri,
      offset: -1,
      line: -1,
      column: -1,
      length: 0,
    );
  }
}
