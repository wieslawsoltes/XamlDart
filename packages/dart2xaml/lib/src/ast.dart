/// Core AST and value models for the Flutter-first XAML dialect.
library;

import 'package:meta/meta.dart';

/// Represents where a node originates inside a XAML source file.
@immutable
class XamlLocation {
  const XamlLocation({
    this.uri,
    required this.offset,
    required this.line,
    required this.column,
    required this.length,
  });

  final Uri? uri;
  final int offset;
  final int line;
  final int column;
  final int length;

  static const XamlLocation unknown = XamlLocation(
    uri: null,
    offset: -1,
    line: -1,
    column: -1,
    length: 0,
  );
}

/// Base type for every parsed XAML node.
sealed class XamlNode {
  const XamlNode({this.location = XamlLocation.unknown});

  final XamlLocation location;
}

/// Root document node.
class XamlDocument extends XamlNode {
  const XamlDocument({
    required this.root,
    super.location = XamlLocation.unknown,
  });

  final ElementNode root;
}

/// Represents an element such as `<Column>`.
class ElementNode extends XamlNode {
  const ElementNode({
    required this.namespace,
    required this.name,
    this.properties = const [],
    this.children = const [],
    this.directives = const [],
    this.isDirective = false,
    super.location = XamlLocation.unknown,
  });

  final String namespace;
  final String name;
  final List<PropertyNode> properties;
  final List<XamlNode> children;
  final List<DirectiveNode> directives;
  final bool isDirective;

  String get qualifiedName => namespace.isEmpty ? name : '$namespace:$name';
}

/// Represents a property assignment within an element.
class PropertyNode extends XamlNode {
  const PropertyNode({
    required this.name,
    required this.value,
    super.location = XamlLocation.unknown,
  });

  final String name;
  final XamlValue value;
}

/// Represents a directive such as `x:If`.
class DirectiveNode extends XamlNode {
  const DirectiveNode({
    required this.name,
    required this.value,
    super.location = XamlLocation.unknown,
  });

  final String name;
  final XamlValue value;
}

/// Represents raw text inside an element.
class TextNode extends XamlNode {
  const TextNode({
    required this.text,
    super.location = XamlLocation.unknown,
  });

  final String text;
}

/// Base sealed class for any property value.
sealed class XamlValue {
  const XamlValue();
}

/// A literal (string) value.
class LiteralValue extends XamlValue {
  const LiteralValue(this.text);

  final String text;
}

/// A compiled constant expression (`{val ...}`).
class ExpressionValue extends XamlValue {
  const ExpressionValue({
    required this.expression,
    this.isConst = false,
  });

  final String expression;
  final bool isConst;
}

/// `{bind ...}` markup.
class BindingValue extends XamlValue {
  const BindingValue(this.binding);

  final BindingExpression binding;
}

/// `{res key=...}` markup.
class ResourceValue extends XamlValue {
  const ResourceValue({
    required this.key,
    this.isDynamic = false,
  });

  final String key;
  final bool isDynamic;
}

/// `{wire ...}` markup (event -> handler).
class WireValue extends XamlValue {
  const WireValue({
    required this.methodName,
    this.arguments = const [],
  });

  final String methodName;
  final List<String> arguments;
}

/// `{Trigger ...}` markup (visual state trigger descriptor).
class TriggerValue extends XamlValue {
  const TriggerValue({
    required this.state,
    required this.binding,
    this.equals,
    this.valueType,
    this.negate = false,
  });

  final String state;
  final BindingExpression binding;
  final XamlValue? equals;
  final String? valueType;
  final bool negate;
}

/// `{anim ...}` placeholder.
class AnimationValue extends XamlValue {
  const AnimationValue(this.timeline);

  final String timeline;
}

/// Binding metadata captured from `{bind}` markup.
class BindingExpression {
  BindingExpression({
    required this.path,
    this.mode = BindingMode.oneWay,
    this.target,
    this.converter,
    this.converterParameter,
    this.source,
  });

  final String path;
  final BindingMode mode;
  final String? target;
  final String? converter;
  final String? converterParameter;
  final String? source;
}

/// Supported binding directions.
enum BindingMode {
  oneWay,
  twoWay,
  oneTime,
  oneWayToSource,
}
