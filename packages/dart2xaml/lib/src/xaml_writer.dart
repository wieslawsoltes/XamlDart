import 'ast.dart';

typedef ElementAnnotationProvider = Map<String, String>? Function(
  ElementNode node,
);

typedef PropertyElementAnnotationProvider = Map<String, String>? Function(
  PropertyElementNode node,
);

class XamlWriter {
  const XamlWriter({
    this.indent = '  ',
    this.preserveWhitespace = false,
    this.elementAnnotationProvider,
    this.propertyElementAnnotationProvider,
  });

  final String indent;
  final bool preserveWhitespace;
  final ElementAnnotationProvider? elementAnnotationProvider;
  final PropertyElementAnnotationProvider? propertyElementAnnotationProvider;

  String writeDocument(XamlDocument document) {
    final buffer = StringBuffer();
    _writeElement(buffer, document.root, 0);
    return preserveWhitespace ? buffer.toString() : buffer.toString().trimRight();
  }

  void _writeElement(StringBuffer buffer, ElementNode element, int depth) {
    if (!preserveWhitespace) {
      buffer.write(indent * depth);
    }
    buffer.write('<');
    buffer.write(_qualifiedName(element.namespacePrefix, element.name));
    for (final directive in element.directives) {
      buffer.write(' ');
      buffer.write('x:${directive.name}="');
      buffer.write(_escapeAttribute(_valueToString(directive.value)));
      buffer.write('"');
    }
    for (final property in element.properties) {
      buffer.write(' ');
      buffer.write(_attributeName(property));
      buffer.write('="');
      buffer.write(_escapeAttribute(_valueToString(property.value)));
      buffer.write('"');
    }
    final annotations = elementAnnotationProvider?.call(element);
    if (annotations != null) {
      for (final entry in annotations.entries) {
        buffer.write(' ');
        buffer.write(entry.key);
        buffer.write('="');
        buffer.write(_escapeAttribute(entry.value));
        buffer.write('"');
      }
    }

    final hasChildren =
        element.children.isNotEmpty || element.propertyElements.isNotEmpty;
    if (!hasChildren) {
      if (preserveWhitespace) {
        buffer.write(' />');
      } else {
        buffer.writeln(' />');
      }
      return;
    }
    buffer.write('>');
    if (!preserveWhitespace) {
      buffer.writeln();
    }

    for (final propertyElement in element.propertyElements) {
      _writePropertyElement(buffer, propertyElement, depth + 1);
    }

    for (final child in element.children) {
      if (child is ElementNode) {
        _writeElement(buffer, child, depth + 1);
      } else if (child is TextNode) {
        buffer.write(child.text);
      }
    }

    if (!preserveWhitespace) {
      buffer.write(indent * depth);
    }
    buffer.write('</');
    buffer.write(_qualifiedName(element.namespacePrefix, element.name));
    buffer.write('>');
    if (!preserveWhitespace) {
      buffer.writeln();
    }
  }

  void _writePropertyElement(
    StringBuffer buffer,
    PropertyElementNode element,
    int depth,
  ) {
    if (!preserveWhitespace) {
      buffer.write(indent * depth);
    }
    buffer.write('<');
    final owner = _qualifiedName(element.namespacePrefix, element.ownerName);
    buffer.write('$owner.${element.name}');
    for (final property in element.properties) {
      buffer.write(' ');
      buffer.write(_attributeName(property));
      buffer.write('="');
      buffer.write(_escapeAttribute(_valueToString(property.value)));
      buffer.write('"');
    }
    final annotations = propertyElementAnnotationProvider?.call(element);
    if (annotations != null) {
      for (final entry in annotations.entries) {
        buffer.write(' ');
        buffer.write(entry.key);
        buffer.write('="');
        buffer.write(_escapeAttribute(entry.value));
        buffer.write('"');
      }
    }
    if (element.propertyElements.isEmpty && element.children.isEmpty) {
      if (preserveWhitespace) {
        buffer.write(' />');
      } else {
        buffer.writeln(' />');
      }
      return;
    }
    buffer.write('>');
    if (!preserveWhitespace) {
      buffer.writeln();
    }
    for (final propertyElement in element.propertyElements) {
      _writePropertyElement(buffer, propertyElement, depth + 1);
    }
    for (final child in element.children) {
      if (child is ElementNode) {
        _writeElement(buffer, child, depth + 1);
      } else if (child is TextNode) {
        buffer.write(child.text);
      }
    }
    if (!preserveWhitespace) {
      buffer.write(indent * depth);
      buffer.writeln('</$owner.${element.name}>');
    } else {
      buffer.write('</$owner.${element.name}>');
    }
  }

  String _qualifiedName(String? prefix, String name) {
    if (prefix == null || prefix.isEmpty) {
      return name;
    }
    return '$prefix:$name';
  }

  String _attributeName(PropertyNode property) {
    if (property.ownerName != null && property.ownerName!.isNotEmpty) {
      final ownerPrefix = property.ownerNamespacePrefix;
      final owner = ownerPrefix != null && ownerPrefix.isNotEmpty
          ? '$ownerPrefix:${property.ownerName}'
          : property.ownerName;
      return '$owner.${property.name}';
    }
    return property.name;
  }

  String _escapeAttribute(String value) => value
      .replaceAll('&', '&amp;')
      .replaceAll('"', '&quot;')
      .replaceAll("'", '&apos;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;');

  String _valueToString(XamlValue value) {
    if (value is LiteralValue) {
      return value.text;
    }
    if (value is ExpressionValue) {
      return value.expression;
    }
    if (value is BindingValue) {
      return '{bind ${value.binding.path}}';
    }
    if (value is ResourceValue) {
      return '{res ${value.key}}';
    }
    if (value is WireValue) {
      final args = value.arguments.isEmpty
          ? ''
          : ' args=${value.arguments.join(',')}';
      return '{wire method=${value.methodName}$args}';
    }
    if (value is AnimationValue) {
      return '{anim ${value.timeline}}';
    }
    return value.toString();
  }
}
