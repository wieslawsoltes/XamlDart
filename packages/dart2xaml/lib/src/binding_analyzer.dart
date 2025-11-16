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
class AnalyzedDocument {
  const AnalyzedDocument({
    required this.root,
    this.className,
    this.dataType,
    this.bindings = const [],
  });

  final AnalyzedElement root;
  final String? className;
  final DirectiveTypeReference? dataType;
  final List<BindingUsage> bindings;
}

class DirectiveTypeReference {
  const DirectiveTypeReference({
    required this.typeName,
    this.importUri,
  });

  final String typeName;
  final String? importUri;
}

class AnalyzedElement {
  const AnalyzedElement({
    required this.node,
    required this.metadata,
    required this.properties,
    required this.children,
    this.name,
    this.key,
    this.resources = const [],
    this.visualState,
    this.childProperty,
    this.attachedProperties = const [],
  });

  final ElementNode node;
  final WidgetMetadata metadata;
  final List<AnalyzedProperty> properties;
  final List<AnalyzedElement> children;
  final String? name;
  final String? key;
  final List<ResourceAssignment> resources;
  final VisualStateManagerDescription? visualState;
  final PropertyMetadata? childProperty;
  final List<AttachedPropertyAssignment> attachedProperties;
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

class ElementListPropertyValue extends PropertyValueDescription {
  const ElementListPropertyValue(this.elements);

  final List<AnalyzedElement> elements;
}

class AttachedPropertyAssignment {
  const AttachedPropertyAssignment({
    required this.owner,
    required this.ownerNamespaceUri,
    required this.metadata,
    required this.value,
    required this.location,
  });

  final WidgetMetadata owner;
  final String ownerNamespaceUri;
  final PropertyMetadata metadata;
  final PropertyValueDescription value;
  final XamlLocation location;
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
    this.signature = const TemplateSignature(),
  });

  final AnalyzedElement template;
  final String? itemAlias;
  final String? indexAlias;
  final TemplateSignature signature;
}

class TemplateSignature {
  const TemplateSignature({
    this.requiresContext = true,
    this.requiresItem = true,
    this.requiresIndex = true,
    this.contextType = 'BuildContext',
    this.itemType = 'dynamic',
    this.indexType = 'int',
    this.wrapperClass,
    this.isConstWrapper = false,
  });

  final bool requiresContext;
  final bool requiresItem;
  final bool requiresIndex;
  final String contextType;
  final String itemType;
  final String indexType;
  final String? wrapperClass;
  final bool isConstWrapper;
}

class ResourceAssignment {
  const ResourceAssignment({
    required this.key,
    required this.value,
    this.isDynamic = false,
    this.location = XamlLocation.unknown,
  });

  final String key;
  final PropertyValueDescription value;
  final bool isDynamic;
  final XamlLocation location;
}

/// Converts parsed AST nodes into binding descriptors backed by metadata.
class BindingAnalyzer {
  BindingAnalyzer({
    required this.registry,
    PropertyValueCoercer? coercer,
  }) : coercer = coercer ?? PropertyValueCoercer();

  final WidgetRegistry registry;
  final PropertyValueCoercer coercer;

  AnalyzedDocument analyze(XamlDocument document) {
    final analyzedRoot = _analyzeElement(document.root, templateContext: null);
    final root = document.root;
    final className = _directiveLiteral(root, 'Class');
    final dataType = _parseTypeReference(_directiveLiteral(root, 'DataType'));
    final bindingUsages = <BindingUsage>[];
    _collectBindingUsage(analyzedRoot, bindingUsages);
    return AnalyzedDocument(
      root: analyzedRoot,
      className: className,
      dataType: dataType,
      bindings: List<BindingUsage>.unmodifiable(bindingUsages),
    );
  }

  AnalyzedElement _analyzeElement(
    ElementNode node, {
    TemplateContext? templateContext,
    ElementNode? elseNode,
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
          'elseChild': PropertyMetadata(
            name: 'elseChild',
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
      final elseChildNode =
          elseNode?.children.whereType<ElementNode>().firstOrNull;
      final elseProperty = widgetMetadata.properties['elseChild'];
      final elsePropertyValue = elseChildNode == null || elseProperty == null
          ? null
          : ElementPropertyValue(
              _analyzeElement(elseChildNode, templateContext: templateContext),
            );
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
          if (elseProperty != null && elsePropertyValue != null)
            AnalyzedProperty(
              metadata: elseProperty,
              value: elsePropertyValue,
              location: elseChildNode?.location ?? node.location,
            ),
        ],
        children: const [],
        name: node.directives
            .where((directive) => directive.name == 'Name')
            .map((directive) => (directive.value as LiteralValue).text)
            .firstOrNull,
        key: _directiveLiteral(node, 'Key'),
        resources: const [],
        childProperty: null,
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
            type: 'XamlTemplateBuilder<dynamic>',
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
        final signature = _templateSignatureForType(builderProperty.type) ??
            const TemplateSignature();
        builderValue = TemplatePropertyValue(
          template: templateElement,
          itemAlias: itemAlias ?? 'item',
          indexAlias: indexAlias ?? 'index',
          signature: signature,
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
        key: _directiveLiteral(node, 'Key'),
        resources: const [],
        childProperty: null,
      );
    }
    final widgetMetadata = registry.lookup(node.namespaceUri, node.name);
    if (widgetMetadata == null) {
      throw BindingAnalysisException(
        'Unknown widget "${node.qualifiedName}".',
        location: node.location,
      );
    }

    ElementNode? visualStatesNode;
    ElementNode? triggersNode;
    final resources = <ResourceAssignment>[];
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
      if (child.isDirective && child.name == 'Resources') {
        resources.addAll(_parseResources(child, templateContext));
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
    final assignedProperties = <String>{};
    final attachedProperties = <AttachedPropertyAssignment>[];
    final assignedAttached = <String>{};
    String? elementName;
    String? elementKey;
    for (final directive in node.directives) {
      if (directive.name == 'Name' && directive.value is LiteralValue) {
        elementName = (directive.value as LiteralValue).text;
        continue;
      }
      if (directive.name == 'Key' && directive.value is LiteralValue) {
        elementKey = (directive.value as LiteralValue).text;
      }
    }
    for (final property in node.properties) {
      if (property.name == 'xmlns' || property.name.startsWith('xmlns:')) {
        continue;
      }
      if (_isAttachedAttribute(property, node)) {
        final attached = _analyzeAttachedAttribute(
          property,
          node,
          templateContext,
        );
        _trackAttachedAssignment(attached, assignedAttached);
        attachedProperties.add(attached);
        continue;
      }
      final metadata = widgetMetadata.properties[property.name];
      if (metadata == null) {
        throw BindingAnalysisException(
          'Widget ${widgetMetadata.tagName} has no property "${property.name}".',
          location: property.location,
        );
      }
      if (!assignedProperties.add(metadata.name)) {
        throw BindingAnalysisException(
          'Property ${metadata.name} is assigned multiple times on ${widgetMetadata.tagName}.',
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

    properties.addAll(
      _analyzePropertyElements(
        node,
        widgetMetadata,
        templateContext,
        assignedProperties,
        attachedProperties,
        assignedAttached,
      ),
    );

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

    final childProperty = _inferChildProperty(
      widgetMetadata,
      childElements,
      node,
      assignedProperties,
    );
    final children = childProperty == null
        ? const <AnalyzedElement>[]
        : _analyzeChildren(childElements, templateContext: templateContext);

    return AnalyzedElement(
      node: node,
      metadata: widgetMetadata,
      properties: properties,
      children: children,
      name: elementName,
      key: elementKey,
      resources: List<ResourceAssignment>.unmodifiable(resources),
      visualState: visualState,
      childProperty: childProperty,
      attachedProperties:
          List<AttachedPropertyAssignment>.unmodifiable(attachedProperties),
    );
  }

  List<AnalyzedElement> _analyzeChildren(
    List<ElementNode> nodes, {
    TemplateContext? templateContext,
  }) {
    final results = <AnalyzedElement>[];
    var index = 0;
    while (index < nodes.length) {
      final child = nodes[index];
      if (child.isDirective && child.name == 'Else') {
        throw BindingAnalysisException(
          'x:Else must follow an x:If directive.',
          location: child.location,
        );
      }
      if (child.isDirective && child.name == 'If') {
        ElementNode? elseNode;
        if (index + 1 < nodes.length) {
          final next = nodes[index + 1];
          if (next.isDirective && next.name == 'Else') {
            elseNode = next;
            index++;
          }
        }
        results.add(
          _analyzeElement(
            child,
            templateContext: templateContext,
            elseNode: elseNode,
          ),
        );
        index++;
        continue;
      }
      results.add(
        _analyzeElement(child, templateContext: templateContext),
      );
      index++;
    }
    return results;
  }

  List<AnalyzedProperty> _analyzePropertyElements(
    ElementNode node,
    WidgetMetadata widgetMetadata,
    TemplateContext? templateContext,
    Set<String> assignedProperties,
    List<AttachedPropertyAssignment> attachedProperties,
    Set<String> assignedAttached,
  ) {
    if (node.propertyElements.isEmpty) {
      return const [];
    }
    final analyzed = <AnalyzedProperty>[];
    for (final element in node.propertyElements) {
      if (_isAttachedPropertyElement(element, node)) {
        final attached = _analyzeAttachedPropertyElement(
          element,
          templateContext,
          node,
        );
        _trackAttachedAssignment(attached, assignedAttached);
        attachedProperties.add(attached);
        continue;
      }
      final metadata = widgetMetadata.properties[element.name];
      if (metadata == null) {
        throw BindingAnalysisException(
          'Widget ${widgetMetadata.tagName} has no property "${element.name}".',
          location: element.location,
        );
      }
      if (!assignedProperties.add(metadata.name)) {
        throw BindingAnalysisException(
          'Property ${metadata.name} is assigned multiple times on ${widgetMetadata.tagName}.',
          location: element.location,
        );
      }
      final itemAlias = _literalPropertyAttribute(element, 'as');
      final indexAlias = _literalPropertyAttribute(element, 'index');
      final value = _valueFromPropertyElement(
        element,
        metadata,
        templateContext,
        itemAlias: itemAlias,
        indexAlias: indexAlias,
      );
      analyzed.add(
        AnalyzedProperty(
          metadata: metadata,
          value: value,
          location: element.location,
        ),
      );
    }
    return analyzed;
  }

  PropertyValueDescription _valueFromPropertyElement(
    PropertyElementNode element,
    PropertyMetadata metadata,
    TemplateContext? templateContext, {
    String? itemAlias,
    String? indexAlias,
  }) {
    final valueProp =
        element.properties.firstWhereOrNull((prop) => prop.name == 'value');
    if (valueProp != null) {
      return _describeValue(
        valueProp.value,
        metadata,
        valueProp,
        templateContext,
      );
    }
    final elementChildren = element.children.whereType<ElementNode>().toList();
    if (_isListProperty(metadata)) {
      final analyzedChildren = elementChildren
          .map(
            (child) => _analyzeElement(
              child,
              templateContext: templateContext,
            ),
          )
          .toList();
      return ElementListPropertyValue(
        List<AnalyzedElement>.unmodifiable(analyzedChildren),
      );
    }
    if (elementChildren.isNotEmpty) {
      final analyzedChild = _analyzeElement(
        elementChildren.first,
        templateContext: templateContext,
      );
      return _wrapElementForProperty(
        metadata,
        analyzedChild,
        templateContext,
        itemAlias: itemAlias,
        indexAlias: indexAlias,
      );
    }
    final textNode = element.children.whereType<TextNode>().firstOrNull;
    if (textNode != null) {
      final synthetic = PropertyNode(
        name: metadata.name,
        value: LiteralValue(textNode.text),
        location: textNode.location,
      );
      return _describeValue(
        synthetic.value,
        metadata,
        synthetic,
        templateContext,
      );
    }
    throw BindingAnalysisException(
      'Property element ${element.ownerName}.${element.name} must specify a value.',
      location: element.location,
    );
  }

  bool _isAttachedAttribute(PropertyNode property, ElementNode node) {
    if (!property.isAttached) {
      return false;
    }
    final ownerMatches = property.ownerName == node.name;
    final namespaceMatches = property.ownerNamespaceUri == null ||
        property.ownerNamespaceUri == node.namespaceUri;
    return !(ownerMatches && namespaceMatches);
  }

  AttachedPropertyAssignment _analyzeAttachedAttribute(
    PropertyNode property,
    ElementNode node,
    TemplateContext? templateContext,
  ) {
    final namespaceUri = _ownerNamespaceOrFallback(
      property.ownerNamespaceUri,
      node,
    );
    final owner = _requireAttachedOwner(
      namespaceUri,
      property.ownerName ?? '',
      property.location,
    );
    final metadata = owner.attachedProperties[property.name];
    if (metadata == null) {
      throw BindingAnalysisException(
        'Widget ${owner.tagName} has no attached property "${property.name}".',
        location: property.location,
      );
    }
    final analyzedValue =
        _describeValue(property.value, metadata, property, templateContext);
    return AttachedPropertyAssignment(
      owner: owner,
      ownerNamespaceUri: namespaceUri,
      metadata: metadata,
      value: analyzedValue,
      location: property.location,
    );
  }

  bool _isAttachedPropertyElement(
    PropertyElementNode element,
    ElementNode node,
  ) {
    final ownerMatches = element.ownerName == node.name;
    final namespaceMatches = element.namespaceUri.isEmpty ||
        element.namespaceUri == node.namespaceUri;
    return !(ownerMatches && namespaceMatches);
  }

  AttachedPropertyAssignment _analyzeAttachedPropertyElement(
    PropertyElementNode element,
    TemplateContext? templateContext,
    ElementNode node,
  ) {
    final namespaceUri = element.namespaceUri.isNotEmpty
        ? element.namespaceUri
        : node.namespaceUri;
    final owner = _requireAttachedOwner(
      namespaceUri,
      element.ownerName,
      element.location,
    );
    final metadata = owner.attachedProperties[element.name];
    if (metadata == null) {
      throw BindingAnalysisException(
        'Widget ${owner.tagName} has no attached property "${element.name}".',
        location: element.location,
      );
    }
    final itemAlias = _literalPropertyAttribute(element, 'as');
    final indexAlias = _literalPropertyAttribute(element, 'index');
    final value = _valueFromPropertyElement(
      element,
      metadata,
      templateContext,
      itemAlias: itemAlias,
      indexAlias: indexAlias,
    );
    return AttachedPropertyAssignment(
      owner: owner,
      ownerNamespaceUri: namespaceUri,
      metadata: metadata,
      value: value,
      location: element.location,
    );
  }

  void _trackAttachedAssignment(
    AttachedPropertyAssignment assignment,
    Set<String> assignedAttached,
  ) {
    final key = _attachedPropertyKey(
      assignment.ownerNamespaceUri,
      assignment.owner.tagName,
      assignment.metadata.name,
    );
    if (!assignedAttached.add(key)) {
      throw BindingAnalysisException(
        'Attached property ${assignment.owner.tagName}.${assignment.metadata.name} is assigned multiple times.',
        location: assignment.location,
      );
    }
  }

  String _attachedPropertyKey(
    String namespaceUri,
    String owner,
    String propertyName,
  ) {
    return '$namespaceUri::$owner::$propertyName';
  }

  WidgetMetadata _requireAttachedOwner(
    String namespaceUri,
    String ownerName,
    XamlLocation location,
  ) {
    final owner = registry.lookup(namespaceUri, ownerName);
    if (owner != null) {
      return owner;
    }
    final qualified =
        namespaceUri.isEmpty ? ownerName : '$namespaceUri::$ownerName';
    throw BindingAnalysisException(
      'Unknown attached property owner "$qualified".',
      location: location,
    );
  }

  String _ownerNamespaceOrFallback(
    String? namespaceUri,
    ElementNode node,
  ) {
    if (namespaceUri != null && namespaceUri.isNotEmpty) {
      return namespaceUri;
    }
    return node.namespaceUri;
  }

  PropertyValueDescription _wrapElementForProperty(
    PropertyMetadata metadata,
    AnalyzedElement element,
    TemplateContext? templateContext, {
    String? itemAlias,
    String? indexAlias,
  }) {
    final signature = _templateSignatureForType(metadata.type);
    if (signature != null) {
      return TemplatePropertyValue(
        template: element,
        itemAlias: itemAlias,
        indexAlias: indexAlias,
        signature: signature,
      );
    }
    return ElementPropertyValue(element);
  }

  String? _literalPropertyAttribute(
    PropertyElementNode node,
    String name,
  ) {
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

  PropertyMetadata? _inferChildProperty(
    WidgetMetadata widget,
    List<ElementNode> children,
    ElementNode node,
    Set<String> assignedProperties,
  ) {
    if (children.isEmpty) {
      return null;
    }
    final candidates =
        widget.properties.values.where(_isChildPropertyCandidate).toList();
    if (candidates.isEmpty) {
      throw BindingAnalysisException(
        'Widget ${widget.tagName} does not support child elements.',
        location: children.first.location,
      );
    }
    final listCandidates =
        candidates.where(_isListProperty).toList(growable: false);
    final singleCandidates = candidates
        .where((prop) => !_isListProperty(prop))
        .toList(growable: false);

    PropertyMetadata? chosen;
    if (children.length > 1) {
      chosen = _selectChildProperty(
        listCandidates,
        preferList: true,
      );
    } else {
      chosen = _selectChildProperty(singleCandidates);
      chosen ??= _selectChildProperty(
        listCandidates,
        preferList: true,
      );
    }

    if (chosen == null) {
      throw BindingAnalysisException(
        'Widget ${widget.tagName} has multiple child-slot properties. Use property elements to target them explicitly.',
        location: children.first.location,
      );
    }
    if (!assignedProperties.add(chosen.name)) {
      throw BindingAnalysisException(
        'Property ${chosen.name} is already assigned on ${widget.tagName}.',
        location: node.location,
      );
    }
    if (!_isListProperty(chosen) && children.length > 1) {
      throw BindingAnalysisException(
        'Property ${chosen.name} on ${widget.tagName} accepts only one child element.',
        location: children[1].location,
      );
    }
    return chosen;
  }

  PropertyMetadata? _selectChildProperty(
    List<PropertyMetadata> candidates, {
    bool preferList = false,
  }) {
    if (candidates.isEmpty) {
      return null;
    }
    final preferredNames = preferList ? const ['children'] : const ['child'];
    for (final name in preferredNames) {
      final match = candidates.firstWhereOrNull((prop) => prop.name == name);
      if (match != null) {
        return match;
      }
    }
    if (candidates.length == 1) {
      return candidates.first;
    }
    return null;
  }

  bool _isChildPropertyCandidate(PropertyMetadata metadata) {
    if (metadata.isChildProperty) {
      return true;
    }
    return metadata.name == 'child' || metadata.name == 'children';
  }

  bool _isListProperty(PropertyMetadata metadata) {
    if (metadata.isList) {
      return true;
    }
    final normalized = _normalizeType(metadata.type);
    return normalized.startsWith('List<') || normalized.startsWith('Iterable<');
  }

  TemplateSignature? _templateSignatureForType(String type) {
    if (type.isEmpty) {
      return null;
    }
    final normalized = _normalizeType(type);
    if (normalized.startsWith('WidgetBuilder')) {
      return const TemplateSignature(
        requiresContext: true,
        requiresItem: false,
        requiresIndex: false,
        contextType: 'BuildContext',
      );
    }
    if (normalized.startsWith('RuntimeWidgetBuilder')) {
      return const TemplateSignature(
        requiresContext: true,
        requiresItem: false,
        requiresIndex: false,
        contextType: 'RuntimeBuildContext',
      );
    }
    if (normalized.startsWith('XamlTemplateBuilder')) {
      final itemType = _parseGenericType(normalized) ?? 'dynamic';
      return TemplateSignature(
        requiresContext: true,
        requiresItem: true,
        requiresIndex: true,
        contextType: 'BuildContext',
        itemType: itemType,
        indexType: 'int',
      );
    }
    if (normalized.startsWith('XamlDataTemplate')) {
      final itemType = _parseGenericType(normalized) ?? 'dynamic';
      return TemplateSignature(
        requiresContext: true,
        requiresItem: true,
        requiresIndex: true,
        contextType: 'BuildContext',
        itemType: itemType,
        indexType: 'int',
        wrapperClass: 'XamlDataTemplate<$itemType>',
        isConstWrapper: true,
      );
    }
    if (normalized.contains('Widget Function(') &&
        normalized.contains('BuildContext')) {
      return const TemplateSignature(
        requiresContext: true,
        requiresItem: false,
        requiresIndex: false,
        contextType: 'BuildContext',
      );
    }
    return null;
  }

  String _normalizeType(String type) {
    return type.replaceAll('?', '').trim();
  }

  String? _parseGenericType(String type) {
    final start = type.indexOf('<');
    if (start == -1) {
      return null;
    }
    final end = type.lastIndexOf('>');
    if (end == -1 || end <= start + 1) {
      return null;
    }
    return type.substring(start + 1, end).trim();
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

  List<ResourceAssignment> _parseResources(
    ElementNode resourcesNode,
    TemplateContext? templateContext,
  ) {
    final assignments = <ResourceAssignment>[];
    for (final entry in resourcesNode.children.whereType<ElementNode>()) {
      if (!entry.isDirective || entry.name != 'Resource') {
        throw BindingAnalysisException(
          'x:Resources only supports <x:Resource> entries.',
          location: entry.location,
        );
      }
      final key =
          _directiveLiteral(entry, 'Key') ?? _literalAttribute(entry, 'key');
      if (key == null || key.isEmpty) {
        throw BindingAnalysisException(
          'x:Resource entries require a key.',
          location: entry.location,
        );
      }
      final declaredType = _literalAttribute(entry, 'type');
      final resourceItemAlias = _literalAttribute(entry, 'as');
      final resourceIndexAlias = _literalAttribute(entry, 'index');
      final valueProp =
          entry.properties.firstWhereOrNull((prop) => prop.name == 'value');
      final metadata = const PropertyMetadata(
        name: 'value',
        type: 'Object?',
        supportsBinding: true,
      );
      PropertyValueDescription? value;
      if (valueProp != null) {
        value = _describeValue(
          valueProp.value,
          metadata,
          valueProp,
          templateContext,
        );
      } else {
        final elementChild =
            entry.children.whereType<ElementNode>().firstOrNull;
        if (elementChild != null) {
          value = ElementPropertyValue(
            _analyzeElement(elementChild, templateContext: templateContext),
          );
        }
      }
      if (value == null) {
        throw BindingAnalysisException(
          'x:Resource "$key" must provide a value.',
          location: entry.location,
        );
      }
      if (value is ElementPropertyValue &&
          declaredType != null &&
          declaredType.isNotEmpty) {
        final signature = _templateSignatureForType(declaredType);
        if (signature != null) {
          value = TemplatePropertyValue(
            template: value.element,
            itemAlias: resourceItemAlias,
            indexAlias: resourceIndexAlias,
            signature: signature,
          );
        }
      }
      final mode = _literalAttribute(entry, 'mode');
      final isDynamic = mode != null && mode.toLowerCase() == 'dynamic';
      assignments.add(
        ResourceAssignment(
          key: key,
          value: value,
          isDynamic: isDynamic,
          location: entry.location,
        ),
      );
    }
    return assignments;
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

  String? _directiveLiteral(ElementNode node, String name) {
    return node.directives
        .where((directive) => directive.name == name)
        .map((directive) => directive.value)
        .whereType<LiteralValue>()
        .map((literal) => literal.text)
        .firstOrNull;
  }

  DirectiveTypeReference? _parseTypeReference(String? raw) {
    if (raw == null) {
      return null;
    }
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      return null;
    }
    final separatorIndex = trimmed.indexOf('#');
    if (separatorIndex == -1) {
      return DirectiveTypeReference(typeName: trimmed, importUri: null);
    }
    final importUri = trimmed.substring(0, separatorIndex).trim();
    final typeName = trimmed.substring(separatorIndex + 1).trim();
    if (typeName.isEmpty) {
      return null;
    }
    return DirectiveTypeReference(
      typeName: typeName,
      importUri: importUri.isEmpty ? null : importUri,
    );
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
    for (final stateNode
        in visualStatesNode.children.whereType<ElementNode>()) {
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
    final binding = triggerValue?.binding ?? _requireBinding(node, 'binding');
    final equalsValue =
        triggerValue?.equals ?? _findPropertyNode(node, 'equals')?.value;
    final equalsExpression = equalsValue == null
        ? null
        : _expressionFromValue(equalsValue, 'Object?', 'equals');
    final negateAttr = _boolAttribute(node, 'negate');

    return VisualStateTriggerDescription(
      stateName: state,
      binding: binding,
      valueType:
          triggerValue?.valueType ?? _literalAttribute(node, 'type') ?? 'bool',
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

  void _collectBindingUsage(
    AnalyzedElement element,
    List<BindingUsage> bindings,
  ) {
    for (final property in element.properties) {
      _collectBindingsFromValue(property.value, property.location, bindings);
    }
    for (final child in element.children) {
      _collectBindingUsage(child, bindings);
    }
    for (final resource in element.resources) {
      _collectBindingsFromValue(resource.value, resource.location, bindings);
    }
    final visualState = element.visualState;
    if (visualState != null) {
      final stateBinding = visualState.stateBinding;
      if (stateBinding != null) {
        bindings.add(
          BindingUsage(
            binding: stateBinding.binding,
            propertyType: stateBinding.valueType,
            location: element.node.location,
            resultKind: BindingResultKind.listenable,
            listenableValueType:
                _listenableValueType(stateBinding.valueType) ??
                    stateBinding.valueType,
          ),
        );
      }
      for (final trigger in visualState.triggers) {
        bindings.add(
          BindingUsage(
            binding: trigger.binding,
            propertyType: trigger.valueType,
            location: element.node.location,
            resultKind: BindingResultKind.listenable,
            listenableValueType: trigger.valueType,
          ),
        );
      }
    }
  }

  void _collectBindingsFromValue(
    PropertyValueDescription value,
    XamlLocation location,
    List<BindingUsage> bindings,
  ) {
    if (value is BindingPropertyValue) {
      final result = _bindingResultForValue(value);
      bindings.add(
        BindingUsage(
          binding: value.binding,
          propertyType: value.propertyType,
          location: location,
          resultKind: result.kind,
          listenableValueType: result.listenableValueType,
        ),
      );
      return;
    }
    if (value is ElementPropertyValue) {
      _collectBindingUsage(value.element, bindings);
      return;
    }
    if (value is ElementListPropertyValue) {
      for (final element in value.elements) {
        _collectBindingUsage(element, bindings);
      }
      return;
    }
    if (value is TemplatePropertyValue) {
      _collectBindingUsage(value.template, bindings);
      return;
    }
    if (value is VisualStatePropertyValue) {
      final fallback = value.fallback;
      if (fallback != null) {
        _collectBindingsFromValue(fallback, location, bindings);
      }
      return;
    }
    if (value is TemplateBindingValue) {
      return;
    }
  }

  _BindingResultDescriptor _bindingResultForValue(
    BindingPropertyValue value,
  ) {
    final listenableType = _listenableValueType(value.propertyType);
    if (listenableType != null) {
      return _BindingResultDescriptor(
        kind: BindingResultKind.listenable,
        listenableValueType: listenableType,
      );
    }
    if (_isCommandType(value.propertyType)) {
      return const _BindingResultDescriptor(kind: BindingResultKind.command);
    }
    return const _BindingResultDescriptor(kind: BindingResultKind.value);
  }

  String? _listenableValueType(String propertyType) {
    final normalized = _stripNullability(propertyType);
    const prefix = 'ValueListenable<';
    if (normalized.startsWith(prefix) && normalized.endsWith('>')) {
      final inner =
          normalized.substring(prefix.length, normalized.length - 1).trim();
      return inner.isEmpty ? 'dynamic' : inner;
    }
    if (normalized == 'ValueListenable') {
      return 'dynamic';
    }
    return null;
  }

  bool _isCommandType(String propertyType) {
    final normalized = _stripNullability(propertyType);
    return normalized == 'Command' || normalized == 'Command Function';
  }

  String _stripNullability(String propertyType) {
    final trimmed = propertyType.trim();
    if (trimmed.endsWith('?')) {
      return trimmed.substring(0, trimmed.length - 1).trim();
    }
    return trimmed;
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

class BindingUsage {
  const BindingUsage({
    required this.binding,
    required this.propertyType,
    required this.location,
    required this.resultKind,
    this.listenableValueType,
  });

  final BindingExpression binding;
  final String propertyType;
  final XamlLocation location;
  final BindingResultKind resultKind;
  final String? listenableValueType;
}

enum BindingResultKind { value, listenable, command }

class _BindingResultDescriptor {
  const _BindingResultDescriptor({
    required this.kind,
    this.listenableValueType,
  });

  final BindingResultKind kind;
  final String? listenableValueType;
}
