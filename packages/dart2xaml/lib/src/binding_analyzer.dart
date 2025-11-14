/// Analyzes binding markup into strongly typed descriptors.
library;

import 'ast.dart';
import 'registry.dart';
import 'value_coercion.dart';

/// Thrown when the analyzer encounters invalid binding usage.
class BindingAnalysisException implements Exception {
  BindingAnalysisException(this.message, {this.location});

  final String message;
  final XamlLocation? location;

  @override
  String toString() => 'BindingAnalysisException($message)';
}

/// Holds the analysis result for a widget element.
class AnalyzedElement {
  const AnalyzedElement({
    required this.node,
    required this.metadata,
    required this.properties,
    required this.children,
    this.name,
  });

  final ElementNode node;
  final WidgetMetadata metadata;
  final List<AnalyzedProperty> properties;
  final List<AnalyzedElement> children;
  final String? name;
}

class AnalyzedProperty {
  const AnalyzedProperty({
    required this.metadata,
    required this.value,
    required this.location,
  });

  final PropertyMetadata metadata;
  final PropertyValueDescription value;
  final XamlLocation location;
}

sealed class PropertyValueDescription {
  const PropertyValueDescription();
}

class LiteralPropertyValue extends PropertyValueDescription {
  const LiteralPropertyValue({
    required this.expression,
    required this.isConst,
  });

  final String expression;
  final bool isConst;
}

class BindingPropertyValue extends PropertyValueDescription {
  const BindingPropertyValue({
    required this.binding,
    required this.propertyType,
  });

  final BindingExpression binding;
  final String propertyType;
}

class WirePropertyValue extends PropertyValueDescription {
  const WirePropertyValue({
    required this.methodName,
    required this.arguments,
  });

  final String methodName;
  final List<String> arguments;
}

class ResourcePropertyValue extends PropertyValueDescription {
  const ResourcePropertyValue({
    required this.key,
    required this.isDynamic,
  });

  final String key;
  final bool isDynamic;
}

/// Converts parsed AST nodes into binding descriptors backed by metadata.
class BindingAnalyzer {
  BindingAnalyzer({
    required this.registry,
    PropertyValueCoercer? coercer,
  }) : coercer = coercer ?? PropertyValueCoercer();

  final WidgetRegistry registry;
  final PropertyValueCoercer coercer;

  AnalyzedElement analyze(XamlDocument document) {
    return _analyzeElement(document.root);
  }

  AnalyzedElement _analyzeElement(ElementNode node) {
    final widgetMetadata = registry[node.name];
    if (widgetMetadata == null) {
      throw BindingAnalysisException(
        'Unknown widget "${node.name}".',
        location: node.location,
      );
    }

    final properties = <AnalyzedProperty>[];
    String? elementName;
    for (final directive in node.directives) {
      if (directive.name == 'Name' && directive.value is LiteralValue) {
        elementName = (directive.value as LiteralValue).text;
      }
    }
    for (final property in node.properties) {
      if (property.name == 'xmlns' || property.name.startsWith('xmlns:')) {
        continue;
      }
      final metadata = widgetMetadata.properties[property.name];
      if (metadata == null) {
        throw BindingAnalysisException(
          'Widget ${widgetMetadata.tagName} has no property "${property.name}".',
          location: property.location,
        );
      }
      final analyzedValue = _describeValue(property.value, metadata, property);
      properties.add(
        AnalyzedProperty(
          metadata: metadata,
          value: analyzedValue,
          location: property.location,
        ),
      );
    }

    final children = node.children
        .whereType<ElementNode>()
        .map(_analyzeElement)
        .toList();

    return AnalyzedElement(
      node: node,
      metadata: widgetMetadata,
      properties: properties,
      children: children,
      name: elementName,
    );
  }

  PropertyValueDescription _describeValue(
    XamlValue value,
    PropertyMetadata metadata,
    PropertyNode property,
  ) {
    if (value is BindingValue) {
      if (!metadata.supportsBinding) {
        throw BindingAnalysisException(
          'Property ${metadata.name} does not support bindings.',
          location: property.location,
        );
      }
      return BindingPropertyValue(
        binding: value.binding,
        propertyType: metadata.type,
      );
    }
    if (value is WireValue) {
      return WirePropertyValue(
        methodName: value.methodName,
        arguments: value.arguments,
      );
    }
    if (value is ResourceValue) {
      return ResourcePropertyValue(
        key: value.key,
        isDynamic: value.isDynamic,
      );
    }
    if (value is LiteralValue || value is ExpressionValue) {
      final literalResult = coercer.coerce(metadata, value);
      return LiteralPropertyValue(
        expression: literalResult.expression,
        isConst: literalResult.isConst,
      );
    }
    throw BindingAnalysisException(
      'Unsupported value type ${value.runtimeType} for ${metadata.name}.',
      location: property.location,
    );
  }
}
