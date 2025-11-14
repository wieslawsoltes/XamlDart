/// Analyzes binding markup into strongly typed descriptors.
library;

import 'package:collection/collection.dart';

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

class ElementPropertyValue extends PropertyValueDescription {
  const ElementPropertyValue(this.element);

  final AnalyzedElement element;
}

enum TemplateBindingKind { item, indexValue }

class TemplateBindingValue extends PropertyValueDescription {
  const TemplateBindingValue({
    required this.kind,
    this.propertyPath,
  });

  final TemplateBindingKind kind;
  final String? propertyPath;
}

class TemplatePropertyValue extends PropertyValueDescription {
  const TemplatePropertyValue({
    required this.template,
    this.itemAlias,
    this.indexAlias,
  });

  final AnalyzedElement template;
  final String? itemAlias;
  final String? indexAlias;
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
    return _analyzeElement(document.root, templateContext: null);
  }

  AnalyzedElement _analyzeElement(
    ElementNode node, {
    TemplateContext? templateContext,
  }) {
    if (node.isDirective && node.name == 'If') {
      final propertyNode = node.properties.firstWhere(
        (prop) => prop.name == 'test',
        orElse: () => throw BindingAnalysisException(
          'x:If requires a test attribute.',
          location: node.location,
        ),
      );
      final metadata = PropertyMetadata(
        name: 'test',
        type: 'bool',
      );
      final testValue = _describeValue(
        propertyNode.value,
        metadata,
        propertyNode,
        templateContext,
      );
      final childElements = node.children.whereType<ElementNode>().toList();
      final analyzedChildren = childElements
          .map((child) =>
              _analyzeElement(child, templateContext: templateContext))
          .toList();
      final widgetMetadata = WidgetMetadata(
        tagName: 'XamlIf',
        dartClass: 'XamlIf',
        importUri: 'package:xaml_runtime/runtime.dart',
        properties: const {
          'test': PropertyMetadata(name: 'test', type: 'bool'),
          'child': PropertyMetadata(
            name: 'child',
            type: 'Widget',
            isChildProperty: true,
          ),
        },
      );
      final childProperty = widgetMetadata.properties['child'];
      final childPropertyValue =
          analyzedChildren.isNotEmpty && childProperty != null
              ? ElementPropertyValue(analyzedChildren.first)
              : null;
      return AnalyzedElement(
        node: node,
        metadata: widgetMetadata,
        properties: [
          AnalyzedProperty(
            metadata: metadata,
            value: testValue,
            location: propertyNode.location,
          ),
          if (childProperty != null && childPropertyValue != null)
            AnalyzedProperty(
              metadata: childProperty,
              value: childPropertyValue,
              location: childElements.first.location,
            ),
        ],
        children: const [],
        name: node.directives
            .where((directive) => directive.name == 'Name')
            .map((directive) => (directive.value as LiteralValue).text)
            .firstOrNull,
      );
    }
    if (node.isDirective && node.name == 'For') {
      final itemsProp = node.properties.firstWhere(
        (prop) => prop.name == 'items',
        orElse: () => throw BindingAnalysisException(
          'x:For requires items attribute.',
          location: node.location,
        ),
      );
      final metadata = PropertyMetadata(
        name: 'items',
        type: 'Iterable<dynamic>',
      );
      final itemsValue =
          _describeValue(itemsProp.value, metadata, itemsProp, templateContext);
      final child = node.children.whereType<ElementNode>().firstOrNull;
      final widgetMetadata = WidgetMetadata(
        tagName: 'XamlFor',
        dartClass: 'XamlFor',
        importUri: 'package:xaml_runtime/runtime.dart',
        properties: const {
          'items': PropertyMetadata(name: 'items', type: 'Iterable<dynamic>'),
          'builder': PropertyMetadata(
            name: 'builder',
            type: 'Widget',
            isChildProperty: false,
          ),
        },
      );
      final itemAlias = _literalAttribute(node, 'as');
      final indexAlias = _literalAttribute(node, 'index');
      TemplatePropertyValue? builderValue;
      final builderProperty = widgetMetadata.properties['builder'];
      if (builderProperty != null && child != null) {
        final templateElement = _analyzeElement(
          child,
          templateContext: TemplateContext(
            itemAlias: itemAlias ?? 'item',
            indexAlias: indexAlias ?? 'index',
          ),
        );
        builderValue = TemplatePropertyValue(
          template: templateElement,
          itemAlias: itemAlias ?? 'item',
          indexAlias: indexAlias ?? 'index',
        );
      }
      return AnalyzedElement(
        node: node,
        metadata: widgetMetadata,
        properties: [
          AnalyzedProperty(
            metadata: metadata,
            value: itemsValue,
            location: itemsProp.location,
          ),
          if (builderProperty != null && builderValue != null)
            AnalyzedProperty(
              metadata: builderProperty,
              value: builderValue,
              location: child?.location ?? node.location,
            ),
        ],
        children: const [],
        name: null,
      );
    }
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
      final analyzedValue =
          _describeValue(property.value, metadata, property, templateContext);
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
        .map((child) => _analyzeElement(child, templateContext: templateContext))
        .toList();

    return AnalyzedElement(
      node: node,
      metadata: widgetMetadata,
      properties: properties,
      children: children,
      name: elementName,
    );
  }

  String? _literalAttribute(ElementNode node, String name) {
    final property =
        node.properties.firstWhereOrNull((prop) => prop.name == name);
    if (property == null) {
      return null;
    }
    final value = property.value;
    if (value is LiteralValue && value.text.isNotEmpty) {
      return value.text;
    }
    return null;
  }

  PropertyValueDescription _describeValue(
    XamlValue value,
    PropertyMetadata metadata,
    PropertyNode property,
    TemplateContext? templateContext,
  ) {
    if (value is BindingValue) {
      final templateBinding = templateContext == null
          ? null
          : _resolveTemplateBinding(value.binding, templateContext);
      if (templateBinding != null) {
        return templateBinding;
      }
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

  TemplateBindingValue? _resolveTemplateBinding(
    BindingExpression binding,
    TemplateContext context,
  ) {
    TemplateBindingValue? matchAlias(String? alias, TemplateBindingKind kind) {
      if (alias == null || alias.isEmpty) {
        return null;
      }
      if (binding.path == alias) {
        return TemplateBindingValue(kind: kind);
      }
      final prefix = '$alias.';
      if (binding.path.startsWith(prefix)) {
        final remainder = binding.path.substring(prefix.length);
        return TemplateBindingValue(
          kind: kind,
          propertyPath: remainder,
        );
      }
      return null;
    }

    return matchAlias(context.itemAlias, TemplateBindingKind.item) ??
        matchAlias(context.indexAlias, TemplateBindingKind.indexValue);
  }
}

class TemplateContext {
  const TemplateContext({this.itemAlias, this.indexAlias});

  final String? itemAlias;
  final String? indexAlias;
}
