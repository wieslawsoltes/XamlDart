library xaml_runtime_loader_parser;

import 'package:collection/collection.dart';
import 'package:dart2xaml/dart2xaml.dart';
import 'package:xml/xml.dart';

/// Parses XAML text at runtime using the shared widget registry metadata.
class RuntimeXamlParser {
  RuntimeXamlParser({required this.registry, PropertyValueCoercer? coercer})
      : coercer = coercer ?? PropertyValueCoercer();

  final WidgetRegistry registry;
  final PropertyValueCoercer coercer;

  RuntimeXamlDocument parse(String source, {Uri? uri}) {
    final document = XmlDocument.parse(source);
    final root = _convertElement(document.rootElement, uri);
    return RuntimeXamlDocument(root: root);
  }

  RuntimeXamlElement _convertElement(XmlElement element, Uri? uri) {
    final namespace = element.name.namespaceUri ?? element.name.prefix ?? '';
    if (element.name.prefix == 'x') {
      throw ArgumentError(
        'Directive elements such as <${element.name.local}> cannot be used as roots.',
      );
    }
    final widgetMetadata = registry[element.name.local];
    if (widgetMetadata == null) {
      throw ArgumentError('Unknown widget "${element.name.local}".');
    }

    final properties = <RuntimeXamlProperty>[];
    final directives = <RuntimeXamlDirective>[];
    final directiveChildren = <RuntimeDirectiveElement>[];

    for (final attribute in element.attributes) {
      if (attribute.name.prefix == 'xmlns' || attribute.name.local == 'xmlns') {
        continue;
      }
      final prefix = attribute.name.prefix ?? '';
      final name = attribute.name.local;
      if (prefix == 'x') {
        directives.add(
          RuntimeXamlDirective(name: name, value: attribute.value.trim()),
        );
        continue;
      }
      final metadata = widgetMetadata.properties[name];
      if (metadata == null) {
        throw ArgumentError(
          'Widget ${widgetMetadata.tagName} has no property "$name".',
        );
      }
      final value = _describeValue(attribute.value.trim(), metadata);
      properties.add(RuntimeXamlProperty(metadata: metadata, value: value));
    }

    final children = <RuntimeXamlChild>[];
    for (final child in element.children.whereType<XmlElement>()) {
      if (child.name.prefix == 'x') {
        directiveChildren.add(_convertDirectiveElement(child, uri));
        continue;
      }
      final propertyElementName =
          _propertyElementName(child, widgetMetadata.tagName);
      if (propertyElementName != null) {
        final propertyChildren = child.children.whereType<XmlElement>();
        for (final propertyChild in propertyChildren) {
          children.add(
            RuntimeXamlChild(
              propertyName: propertyElementName,
              element: _convertElement(propertyChild, uri),
            ),
          );
        }
        continue;
      }
      children.add(
        RuntimeXamlChild(
          propertyName: null,
          element: _convertElement(child, uri),
        ),
      );
    }

    return RuntimeXamlElement(
      metadata: widgetMetadata,
      namespace: namespace,
      directives: directives,
      directiveChildren: directiveChildren,
      properties: properties,
      children: children,
    );
  }

  String? _propertyElementName(XmlElement element, String ownerTag) {
    final localName = element.name.local;
    final dotIndex = localName.indexOf('.');
    if (dotIndex == -1) {
      return null;
    }
    final owner = localName.substring(0, dotIndex);
    if (owner != ownerTag) {
      return null;
    }
    final propertyName = localName.substring(dotIndex + 1);
    if (propertyName.isEmpty) {
      return null;
    }
    return propertyName;
  }

  RuntimeDirectiveElement _convertDirectiveElement(
    XmlElement element,
    Uri? uri,
  ) {
    final name = element.name.local;
    final properties = <String, String>{};
    for (final attribute in element.attributes) {
      if (attribute.name.prefix == 'xmlns' || attribute.name.local == 'xmlns') {
        continue;
      }
      properties[attribute.name.local] = attribute.value.trim();
    }
    final directiveChildren = <RuntimeDirectiveElement>[];
    final elementChildren = <RuntimeXamlElement>[];
    for (final child in element.children.whereType<XmlElement>()) {
      if (child.name.prefix == 'x') {
        directiveChildren.add(_convertDirectiveElement(child, uri));
      } else {
        elementChildren.add(_convertElement(child, uri));
      }
    }
    return RuntimeDirectiveElement(
      name: name,
      properties: properties,
      directiveChildren: directiveChildren,
      elementChildren: elementChildren,
    );
  }

  RuntimePropertyValue _describeValue(String raw, PropertyMetadata metadata) {
    final parsedValue = _parseValue(raw);
    if (parsedValue is BindingValue) {
      return RuntimeBindingValue(binding: parsedValue.binding);
    }
    if (parsedValue is ResourceValue) {
      return RuntimeResourceValue(
        key: parsedValue.key,
        isDynamic: parsedValue.isDynamic,
      );
    }
    if (parsedValue is WireValue) {
      return RuntimeWireValue(
        methodName: parsedValue.methodName,
        arguments: parsedValue.arguments,
      );
    }
    if (parsedValue is LiteralValue || parsedValue is ExpressionValue) {
      final coerced = coercer.coerce(metadata, parsedValue);
      return RuntimeLiteralValue(
        expression: coerced.expression,
        isConst: coerced.isConst,
      );
    }
    if (parsedValue is AnimationValue) {
      return RuntimeLiteralValue(
        expression: parsedValue.timeline,
        isConst: false,
      );
    }
    throw ArgumentError('Unsupported value "$raw" for ${metadata.name}.');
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
      mode: BindingMode.values.firstWhereOrNull(
            (mode) =>
                mode.name.toLowerCase() == (modeValue ?? '').toLowerCase(),
          ) ??
          BindingMode.oneWay,
    );
  }

  Map<String, String> _parseArgs(String input) {
    if (input.isEmpty) {
      return const <String, String>{};
    }
    final regExp = RegExp(r'''(\w+)=((?:"[^"]*")|(?:'[^']*')|(?:[^\s]+))''');
    final matches = regExp.allMatches(input);
    final result = <String, String>{};
    for (final match in matches) {
      final key = match.group(1);
      final value = match.group(2);
      if (key == null || value == null) {
        continue;
      }
      result[key] = value.trim().replaceAll(RegExp(r'''^["']|["']$'''), '');
    }
    return result;
  }
}

class RuntimeXamlDocument {
  const RuntimeXamlDocument({required this.root});

  final RuntimeXamlElement root;
}

class RuntimeXamlElement {
  const RuntimeXamlElement({
    required this.metadata,
    required this.namespace,
    required this.directives,
    required this.directiveChildren,
    required this.properties,
    required this.children,
  });

  final WidgetMetadata metadata;
  final String namespace;
  final List<RuntimeXamlDirective> directives;
  final List<RuntimeDirectiveElement> directiveChildren;
  final List<RuntimeXamlProperty> properties;
  final List<RuntimeXamlChild> children;
}

class RuntimeXamlDirective {
  const RuntimeXamlDirective({required this.name, required this.value});

  final String name;
  final String value;
}

class RuntimeDirectiveElement {
  const RuntimeDirectiveElement({
    required this.name,
    required this.properties,
    required this.directiveChildren,
    required this.elementChildren,
  });

  final String name;
  final Map<String, String> properties;
  final List<RuntimeDirectiveElement> directiveChildren;
  final List<RuntimeXamlElement> elementChildren;
}

class RuntimeXamlProperty {
  const RuntimeXamlProperty({required this.metadata, required this.value});

  final PropertyMetadata metadata;
  final RuntimePropertyValue value;
}

class RuntimeXamlChild {
  const RuntimeXamlChild({
    required this.propertyName,
    required this.element,
  });

  final String? propertyName;
  final RuntimeXamlElement element;
}

sealed class RuntimePropertyValue {
  const RuntimePropertyValue();
}

class RuntimeLiteralValue extends RuntimePropertyValue {
  const RuntimeLiteralValue({required this.expression, required this.isConst});

  final String expression;
  final bool isConst;
}

class RuntimeBindingValue extends RuntimePropertyValue {
  const RuntimeBindingValue({required this.binding});

  final BindingExpression binding;
}

class RuntimeResourceValue extends RuntimePropertyValue {
  const RuntimeResourceValue({required this.key, required this.isDynamic});

  final String key;
  final bool isDynamic;
}

class RuntimeWireValue extends RuntimePropertyValue {
  const RuntimeWireValue({required this.methodName, required this.arguments});

  final String methodName;
  final List<String> arguments;
}
