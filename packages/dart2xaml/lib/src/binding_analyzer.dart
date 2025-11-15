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
    this.visualState,
  });

  final ElementNode node;
  final WidgetMetadata metadata;
  final List<AnalyzedProperty> properties;
  final List<AnalyzedElement> children;
  final String? name;
  final VisualStateManagerDescription? visualState;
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

class VisualStatePropertyValue extends PropertyValueDescription {
  const VisualStatePropertyValue({
    required this.propertyName,
    required this.propertyType,
    this.fallback,
  });

  final String propertyName;
  final String propertyType;
  final PropertyValueDescription? fallback;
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

    ElementNode? visualStatesNode;
    ElementNode? triggersNode;
    final childElements = <ElementNode>[];
    for (final child in node.children.whereType<ElementNode>()) {
      if (child.isDirective && child.name == 'VisualStates') {
        visualStatesNode = child;
        continue;
      }
      if (child.isDirective && child.name == 'Triggers') {
        triggersNode = child;
        continue;
      }
      childElements.add(child);
    }

    final visualState = _parseVisualStateManager(
      widgetMetadata,
      visualStatesNode,
      triggersNode,
      node.location,
    );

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
      final stateProperty =
          visualState?.propertyMetadata[property.name] ?? metadata;
      final propertyValue = visualState != null &&
              visualState.propertyMetadata.containsKey(property.name)
          ? VisualStatePropertyValue(
              propertyName: property.name,
              propertyType: stateProperty.type,
              fallback: analyzedValue,
            )
          : analyzedValue;
      properties.add(
        AnalyzedProperty(
          metadata: metadata,
          value: propertyValue,
          location: property.location,
        ),
      );
    }

    if (visualState != null) {
      for (final entry in visualState.propertyMetadata.entries) {
        final exists =
            properties.any((prop) => prop.metadata.name == entry.key);
        if (!exists) {
          properties.add(
            AnalyzedProperty(
              metadata: entry.value,
              value: VisualStatePropertyValue(
                propertyName: entry.key,
                propertyType: entry.value.type,
                fallback: null,
              ),
              location: node.location,
            ),
          );
        }
      }
    }

    final children = childElements
        .map((child) => _analyzeElement(child, templateContext: templateContext))
        .toList();

    return AnalyzedElement(
      node: node,
      metadata: widgetMetadata,
      properties: properties,
      children: children,
      name: elementName,
      visualState: visualState,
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

  VisualStateManagerDescription? _parseVisualStateManager(
    WidgetMetadata widget,
    ElementNode? visualStatesNode,
    ElementNode? triggersNode,
    XamlLocation location,
  ) {
    if (visualStatesNode == null) {
      if (triggersNode != null) {
        throw BindingAnalysisException(
          'x:Triggers requires an accompanying x:VisualStates declaration.',
          location: triggersNode.location,
        );
      }
    } else if (!visualStatesNode.isDirective ||
        visualStatesNode.name != 'VisualStates') {
      throw BindingAnalysisException(
        'Invalid x:VisualStates directive.',
        location: visualStatesNode.location,
      );
    }
    if (visualStatesNode == null) {
      return null;
    }

    final states = <VisualStateDefinition>[];
    final propertyMetadata = <String, PropertyMetadata>{};
    for (final stateNode in visualStatesNode.children.whereType<ElementNode>()) {
      if (!stateNode.isDirective || stateNode.name != 'VisualState') {
        continue;
      }
      states.add(
        _parseVisualStateDefinition(stateNode, widget, propertyMetadata),
      );
    }

    if (states.isEmpty) {
      throw BindingAnalysisException(
        'x:VisualStates requires at least one x:VisualState child.',
        location: visualStatesNode.location,
      );
    }

    final triggers = _parseVisualStateTriggers(triggersNode);

    final initialState = _literalAttribute(visualStatesNode, 'initial');
    final defaultDuration =
        _expressionAttribute(visualStatesNode, 'defaultDuration', 'Duration');
    final defaultCurve =
        _expressionAttribute(visualStatesNode, 'defaultCurve', 'Curve');
    final stateBindingProp = _bindingAttribute(
      visualStatesNode,
      'state',
      defaultType: 'ValueListenable<String?>',
    );

    return VisualStateManagerDescription(
      states: states,
      triggers: triggers,
      initialState: initialState,
      defaultDurationExpression: defaultDuration,
      defaultCurveExpression: defaultCurve,
      stateBinding: stateBindingProp,
      propertyMetadata: propertyMetadata,
    );
  }

  VisualStateDefinition _parseVisualStateDefinition(
    ElementNode node,
    WidgetMetadata widget,
    Map<String, PropertyMetadata> propertyMetadata,
  ) {
    final name = _literalAttribute(node, 'name');
    if (name == null || name.isEmpty) {
      throw BindingAnalysisException(
        'x:VisualState requires a name attribute.',
        location: node.location,
      );
    }
    final duration = _expressionAttribute(node, 'duration', 'Duration');
    final curve = _expressionAttribute(node, 'curve', 'Curve');
    final setters = <VisualStatePropertySetter>[];
    for (final setterNode in node.children.whereType<ElementNode>()) {
      if (!setterNode.isDirective || setterNode.name != 'Setter') {
        continue;
      }
      final propertyName = _literalAttribute(setterNode, 'property');
      if (propertyName == null || propertyName.isEmpty) {
        throw BindingAnalysisException(
          'x:Setter requires a property attribute.',
          location: setterNode.location,
        );
      }
      final metadata = widget.properties[propertyName];
      if (metadata == null) {
        throw BindingAnalysisException(
          'Widget ${widget.tagName} has no property "$propertyName" to animate.',
          location: setterNode.location,
        );
      }
      final valueNode = setterNode.properties
          .firstWhereOrNull((prop) => prop.name == 'value');
      if (valueNode == null) {
        throw BindingAnalysisException(
          'x:Setter for $propertyName requires a value.',
          location: setterNode.location,
        );
      }
      final expression =
          _expressionFromValue(valueNode.value, metadata.type, propertyName);
      setters.add(
        VisualStatePropertySetter(
          propertyName: propertyName,
          propertyType: metadata.type,
          expression: expression,
        ),
      );
      propertyMetadata[propertyName] = metadata;
    }

    if (setters.isEmpty) {
      throw BindingAnalysisException(
        'x:VisualState "$name" must declare at least one x:Setter.',
        location: node.location,
      );
    }

    return VisualStateDefinition(
      name: name,
      properties: setters,
      durationExpression: duration,
      curveExpression: curve,
    );
  }

  List<VisualStateTriggerDescription> _parseVisualStateTriggers(
    ElementNode? triggersNode,
  ) {
    if (triggersNode == null) {
      return const [];
    }
    final triggers = <VisualStateTriggerDescription>[];
    for (final triggerNode in triggersNode.children.whereType<ElementNode>()) {
      if (!triggerNode.isDirective || triggerNode.name != 'Trigger') {
        continue;
      }
      triggers.add(_parseVisualTrigger(triggerNode));
    }
    return triggers;
  }

  VisualStateTriggerDescription _parseVisualTrigger(ElementNode node) {
    TriggerValue? triggerValue;
    final conditionProp =
        node.properties.firstWhereOrNull((prop) => prop.name == 'condition');
    if (conditionProp != null && conditionProp.value is TriggerValue) {
      triggerValue = conditionProp.value as TriggerValue;
    }
    final state = triggerValue?.state ?? _literalAttribute(node, 'state') ?? '';
    if (state.isEmpty) {
      throw BindingAnalysisException(
        'x:Trigger requires a state name.',
        location: node.location,
      );
    }
    final binding =
        triggerValue?.binding ?? _requireBinding(node, 'binding');
    final equalsValue =
        triggerValue?.equals ?? _findPropertyNode(node, 'equals')?.value;
    final equalsExpression = equalsValue == null
        ? null
        : _expressionFromValue(equalsValue, 'Object?', 'equals');
    final negateAttr = _boolAttribute(node, 'negate');

    return VisualStateTriggerDescription(
      stateName: state,
      binding: binding,
      valueType: triggerValue?.valueType ??
          _literalAttribute(node, 'type') ??
          'bool',
      equalsExpression: equalsExpression,
      negate: triggerValue?.negate ?? negateAttr ?? false,
    );
  }

  BindingExpression _requireBinding(ElementNode node, String name) {
    final prop = _findPropertyNode(node, name);
    if (prop == null) {
      throw BindingAnalysisException(
        'x:Trigger requires a binding expression.',
        location: node.location,
      );
    }
    final value = prop.value;
    if (value is BindingValue) {
      return value.binding;
    }
    if (value is LiteralValue) {
      return BindingExpression(path: value.text);
    }
    throw BindingAnalysisException(
      'Property $name must be a binding expression.',
      location: prop.location,
    );
  }

  PropertyNode? _findPropertyNode(ElementNode node, String name) {
    return node.properties.firstWhereOrNull((prop) => prop.name == name);
  }

  BindingAttributeDescription? _bindingAttribute(
    ElementNode node,
    String name, {
    String defaultType = 'ValueListenable<dynamic>',
  }) {
    final prop = _findPropertyNode(node, name);
    if (prop == null) {
      return null;
    }
    final value = prop.value;
    if (value is BindingValue) {
      return BindingAttributeDescription(
        binding: value.binding,
        valueType: _literalAttribute(node, '${name}Type') ?? defaultType,
      );
    }
    if (value is LiteralValue) {
      return BindingAttributeDescription(
        binding: BindingExpression(path: value.text),
        valueType: _literalAttribute(node, '${name}Type') ?? defaultType,
      );
    }
    throw BindingAnalysisException(
      'Attribute $name must be a binding expression.',
      location: prop.location,
    );
  }

  String? _expressionAttribute(
    ElementNode node,
    String name,
    String type,
  ) {
    final prop = _findPropertyNode(node, name);
    if (prop == null) {
      return null;
    }
    return _expressionFromValue(prop.value, type, name);
  }

  String _expressionFromValue(
    XamlValue value,
    String type,
    String propertyName,
  ) {
    final result = coercer.coerce(
      PropertyMetadata(
        name: propertyName,
        type: type,
      ),
      value,
    );
    return result.expression;
  }

  bool? _boolAttribute(ElementNode node, String name) {
    final raw = _literalAttribute(node, name);
    if (raw == null) {
      return null;
    }
    final lower = raw.toLowerCase();
    if (lower == 'true') {
      return true;
    }
    if (lower == 'false') {
      return false;
    }
    throw BindingAnalysisException(
      'Invalid boolean literal "$raw" for $name.',
      location: node.location,
    );
  }
}

class TemplateContext {
  const TemplateContext({this.itemAlias, this.indexAlias});

  final String? itemAlias;
  final String? indexAlias;
}

class VisualStateManagerDescription {
  const VisualStateManagerDescription({
    required this.states,
    required this.triggers,
    required this.propertyMetadata,
    this.initialState,
    this.defaultDurationExpression,
    this.defaultCurveExpression,
    this.stateBinding,
  });

  final List<VisualStateDefinition> states;
  final List<VisualStateTriggerDescription> triggers;
  final Map<String, PropertyMetadata> propertyMetadata;
  final String? initialState;
  final String? defaultDurationExpression;
  final String? defaultCurveExpression;
  final BindingAttributeDescription? stateBinding;
}

class VisualStateDefinition {
  const VisualStateDefinition({
    required this.name,
    required this.properties,
    this.durationExpression,
    this.curveExpression,
  });

  final String name;
  final List<VisualStatePropertySetter> properties;
  final String? durationExpression;
  final String? curveExpression;
}

class VisualStatePropertySetter {
  const VisualStatePropertySetter({
    required this.propertyName,
    required this.propertyType,
    required this.expression,
  });

  final String propertyName;
  final String propertyType;
  final String expression;
}

class VisualStateTriggerDescription {
  const VisualStateTriggerDescription({
    required this.stateName,
    required this.binding,
    required this.valueType,
    this.equalsExpression,
    this.negate = false,
  });

  final String stateName;
  final BindingExpression binding;
  final String valueType;
  final String? equalsExpression;
  final bool negate;
}

class BindingAttributeDescription {
  const BindingAttributeDescription({
    required this.binding,
    required this.valueType,
  });

  final BindingExpression binding;
  final String valueType;
}
