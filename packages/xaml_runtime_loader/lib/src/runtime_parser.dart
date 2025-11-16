library xaml_runtime_loader_parser;

import 'package:collection/collection.dart';
import 'package:dart2xaml/dart2xaml.dart';
import 'package:flutter/material.dart';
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
    final widgetMetadata = registry.lookup(namespace, element.name.local);
    if (widgetMetadata == null) {
      final qualifiedName =
          namespace.isEmpty ? element.name.local : '$namespace:${element.name.local}';
      throw ArgumentError('Unknown widget "$qualifiedName".');
    }

    final properties = <RuntimeXamlProperty>[];
    final attachedProperties = <RuntimeAttachedProperty>[];
    final assignedAttached = <String>{};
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
      final dotIndex = name.indexOf('.');
      if (dotIndex != -1) {
        final ownerName = name.substring(0, dotIndex);
        final propertyName = name.substring(dotIndex + 1);
        final ownerNamespaceUri =
            attribute.name.namespaceUri ?? namespace;
        final isAttachedOwner = ownerName != widgetMetadata.tagName ||
            ownerNamespaceUri != namespace;
        if (isAttachedOwner) {
          final attached = _parseAttachedAttribute(
            attribute,
            ownerName,
            ownerNamespaceUri,
            propertyName,
          );
          _trackAttached(attached, assignedAttached);
          attachedProperties.add(attached);
          continue;
        }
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

    final resources = <RuntimeResourceEntry>[];
    RuntimeVisualStateManager? visualStateManager;
    XmlElement? triggersNode;
    final children = <RuntimeXamlChild>[];
    for (final child in element.children.whereType<XmlElement>()) {
      if (child.name.prefix == 'x') {
        switch (child.name.local) {
          case 'Resources':
            resources.addAll(_parseResourcesDirective(child, uri));
            continue;
          case 'VisualStates':
            visualStateManager = _parseVisualStatesDirective(
              child,
              widgetMetadata,
            );
            continue;
          case 'Triggers':
            triggersNode = child;
            continue;
          default:
            directiveChildren.add(_convertDirectiveElement(child, uri));
            continue;
        }
      }
      final propertyElement = _parsePropertyElement(
        child,
        widgetMetadata.tagName,
        namespace,
      );
      if (propertyElement != null) {
        if (propertyElement.isAttached) {
          final attached = _parseAttachedPropertyElement(
            child,
            propertyElement,
            uri,
          );
          _trackAttached(attached, assignedAttached);
          attachedProperties.add(attached);
          continue;
        }
        final propertyChildren = child.children.whereType<XmlElement>();
        for (final propertyChild in propertyChildren) {
          children.add(
            RuntimeXamlChild(
              propertyName: propertyElement.propertyName,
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

    if (visualStateManager != null) {
      final triggers = _parseVisualStateTriggers(triggersNode);
      visualStateManager = RuntimeVisualStateManager(
        states: visualStateManager.states,
        triggers: triggers,
        initialState: visualStateManager.initialState,
        defaultDuration: visualStateManager.defaultDuration,
        defaultCurve: visualStateManager.defaultCurve,
        stateBinding: visualStateManager.stateBinding,
      );
    } else if (triggersNode != null) {
      throw ArgumentError(
        'x:Triggers requires an accompanying x:VisualStates declaration.',
      );
    }

    return RuntimeXamlElement(
      metadata: widgetMetadata,
      namespace: namespace,
      directives: directives,
      directiveChildren: directiveChildren,
      properties: properties,
      attachedProperties: attachedProperties,
      children: children,
      resources: resources,
      visualState: visualStateManager,
    );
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

  List<RuntimeResourceEntry> _parseResourcesDirective(
    XmlElement element,
    Uri? uri,
  ) {
    final entries = <RuntimeResourceEntry>[];
    for (final child in element.children.whereType<XmlElement>()) {
      if (child.name.prefix != 'x' || child.name.local != 'Resource') {
        throw ArgumentError(
          'x:Resources only supports <x:Resource> entries.',
        );
      }
      final key = child.getAttribute('key') ?? child.getAttribute('x:Key');
      if (key == null || key.trim().isEmpty) {
        throw ArgumentError('x:Resource entries require a key.');
      }
      final mode = child.getAttribute('mode');
      final isDynamic = mode != null && mode.trim().toLowerCase() == 'dynamic';
      final valueAttribute = child.getAttribute('value');
      RuntimePropertyValue? value;
      RuntimeXamlElement? elementValue;
      if (valueAttribute != null && valueAttribute.trim().isNotEmpty) {
        value = _describeDirectiveValue(
          valueAttribute,
          const PropertyMetadata(
            name: 'value',
            type: 'Object?',
            supportsBinding: true,
          ),
        );
      } else {
        final elementChild = child.children.whereType<XmlElement>().firstOrNull;
        if (elementChild != null) {
          elementValue = _convertElement(elementChild, uri);
        }
      }
      if (value == null && elementValue == null) {
        throw ArgumentError('x:Resource "${key.trim()}" must provide a value.');
      }
      entries.add(
        RuntimeResourceEntry(
          key: key.trim(),
          value: value,
          element: elementValue,
          isDynamic: isDynamic,
        ),
      );
    }
    return entries;
  }

  RuntimeVisualStateManager _parseVisualStatesDirective(
    XmlElement element,
    WidgetMetadata widget,
  ) {
    final states = <RuntimeVisualState>[];
    for (final stateElement in element.children.whereType<XmlElement>()) {
      if (stateElement.name.prefix != 'x' || stateElement.name.local != 'VisualState') {
        continue;
      }
      states.add(_parseVisualStateDefinition(stateElement, widget));
    }
    if (states.isEmpty) {
      throw ArgumentError('x:VisualStates requires at least one x:VisualState child.');
    }
    final initialState = element.getAttribute('initial')?.trim();
    final durationAttr = element.getAttribute('defaultDuration');
    RuntimePropertyValue? defaultDuration;
    if (durationAttr != null && durationAttr.trim().isNotEmpty) {
      defaultDuration = _describeDirectiveValue(
        durationAttr,
        const PropertyMetadata(name: 'defaultDuration', type: 'Duration'),
      );
    }
    final curveAttr = element.getAttribute('defaultCurve');
    RuntimePropertyValue? defaultCurve;
    if (curveAttr != null && curveAttr.trim().isNotEmpty) {
      defaultCurve = _describeDirectiveValue(
        curveAttr,
        const PropertyMetadata(name: 'defaultCurve', type: 'Curve'),
      );
    }
    final stateBinding = _parseBindingAttribute(element, 'state');
    return RuntimeVisualStateManager(
      states: states,
      triggers: const [],
      initialState: initialState == null || initialState.isEmpty ? null : initialState,
      defaultDuration: defaultDuration,
      defaultCurve: defaultCurve,
      stateBinding: stateBinding,
    );
  }

  RuntimeVisualState _parseVisualStateDefinition(
    XmlElement element,
    WidgetMetadata widget,
  ) {
    final name = element.getAttribute('name');
    if (name == null || name.trim().isEmpty) {
      throw ArgumentError('x:VisualState requires a name attribute.');
    }
    RuntimePropertyValue? duration;
    final durationAttr = element.getAttribute('duration');
    if (durationAttr != null && durationAttr.trim().isNotEmpty) {
      duration = _describeDirectiveValue(
        durationAttr,
        const PropertyMetadata(name: 'duration', type: 'Duration'),
      );
    }
    RuntimePropertyValue? curve;
    final curveAttr = element.getAttribute('curve');
    if (curveAttr != null && curveAttr.trim().isNotEmpty) {
      curve = _describeDirectiveValue(
        curveAttr,
        const PropertyMetadata(name: 'curve', type: 'Curve'),
      );
    }
    final setters = <RuntimeVisualStateSetter>[];
    for (final setter in element.children.whereType<XmlElement>()) {
      if (setter.name.prefix != 'x' || setter.name.local != 'Setter') {
        continue;
      }
      final propertyName = setter.getAttribute('property');
      if (propertyName == null || propertyName.trim().isEmpty) {
        throw ArgumentError('x:Setter requires a property attribute.');
      }
      final metadata = widget.properties[propertyName];
      if (metadata == null) {
        throw ArgumentError(
          'Widget ${widget.tagName} has no property "$propertyName" to animate.',
        );
      }
      if (metadata.isChildProperty) {
        throw ArgumentError(
          'Visual states do not support child properties like "$propertyName" on ${widget.tagName}.',
        );
      }
      final valueAttr = setter.getAttribute('value');
      if (valueAttr == null || valueAttr.trim().isEmpty) {
        throw ArgumentError('x:Setter for $propertyName requires a value.');
      }
      final setterValue = _describeDirectiveValue(valueAttr, metadata);
      setters.add(
        RuntimeVisualStateSetter(
          propertyName: metadata.name,
          metadata: metadata,
          value: setterValue,
        ),
      );
    }
    if (setters.isEmpty) {
      throw ArgumentError('x:VisualState "${name.trim()}" must declare at least one x:Setter.');
    }
    return RuntimeVisualState(
      name: name.trim(),
      setters: setters,
      duration: duration,
      curve: curve,
    );
  }

  List<RuntimeVisualStateTrigger> _parseVisualStateTriggers(
    XmlElement? element,
  ) {
    if (element == null) {
      return const [];
    }
    final triggers = <RuntimeVisualStateTrigger>[];
    for (final trigger in element.children.whereType<XmlElement>()) {
      if (trigger.name.prefix != 'x' || trigger.name.local != 'Trigger') {
        continue;
      }
      triggers.add(_parseVisualStateTrigger(trigger));
    }
    return triggers;
  }

  RuntimeVisualStateTrigger _parseVisualStateTrigger(XmlElement element) {
    final conditionAttr = element.getAttribute('condition');
    _TriggerCondition? condition;
    if (conditionAttr != null && conditionAttr.trim().isNotEmpty) {
      condition = _parseTriggerCondition(conditionAttr);
    }
    final stateAttr = element.getAttribute('state');
    final stateName = (condition?.state ?? stateAttr)?.trim() ?? '';
    if (stateName.isEmpty) {
      throw ArgumentError('x:Trigger requires a state name.');
    }
    final bindingAttr = element.getAttribute('binding');
    final binding = condition?.binding ??
        (bindingAttr == null || bindingAttr.trim().isEmpty
            ? null
            : _parseBindingAttributeValue(bindingAttr));
    if (binding == null) {
      throw ArgumentError('x:Trigger requires a binding expression.');
    }
    final equalsAttr = condition?.equals ?? element.getAttribute('equals');
    RuntimePropertyValue? equalsValue;
    if (equalsAttr != null && equalsAttr.trim().isNotEmpty) {
      equalsValue = _describeDirectiveValue(
        equalsAttr,
        const PropertyMetadata(name: 'equals', type: 'Object?'),
      );
    }
    final negateValue =
        condition?.negate ?? _parseBoolAttribute(element, 'negate') ?? false;
    return RuntimeVisualStateTrigger(
      stateName: stateName,
      binding: binding,
      equals: equalsValue,
      negate: negateValue,
    );
  }

  _PropertyElementInfo? _parsePropertyElement(
    XmlElement element,
    String ownerTag,
    String namespace,
  ) {
    final localName = element.name.local;
    final dotIndex = localName.indexOf('.');
    if (dotIndex == -1) {
      return null;
    }
    final ownerName = localName.substring(0, dotIndex);
    final propertyName = localName.substring(dotIndex + 1);
    if (propertyName.isEmpty) {
      return null;
    }
    final ownerNamespaceUri = element.name.namespaceUri ?? namespace;
    final isAttached = ownerName != ownerTag || ownerNamespaceUri != namespace;
    return _PropertyElementInfo(
      propertyName: propertyName,
      ownerName: ownerName,
      ownerNamespaceUri: ownerNamespaceUri,
      isAttached: isAttached,
    );
  }

  RuntimeAttachedProperty _parseAttachedAttribute(
    XmlAttribute attribute,
    String ownerName,
    String ownerNamespaceUri,
    String propertyName,
  ) {
    final ownerMetadata = registry.lookup(ownerNamespaceUri, ownerName);
    if (ownerMetadata == null) {
      throw ArgumentError(
        'Unknown attached property owner "${_qualifiedOwnerName(ownerNamespaceUri, ownerName)}".',
      );
    }
    final metadata = ownerMetadata.attachedProperties[propertyName];
    if (metadata == null) {
      throw ArgumentError(
        'Widget ${ownerMetadata.tagName} has no attached property "$propertyName".',
      );
    }
    final value = _describeValue(attribute.value.trim(), metadata);
    return RuntimeAttachedProperty(
      owner: ownerMetadata,
      ownerNamespaceUri: ownerNamespaceUri,
      metadata: metadata,
      value: value,
    );
  }

  RuntimeAttachedProperty _parseAttachedPropertyElement(
    XmlElement element,
    _PropertyElementInfo info,
    Uri? uri,
  ) {
    final ownerMetadata = registry.lookup(info.ownerNamespaceUri, info.ownerName);
    if (ownerMetadata == null) {
      throw ArgumentError(
        'Unknown attached property owner "${_qualifiedOwnerName(info.ownerNamespaceUri, info.ownerName)}".',
      );
    }
    final metadata = ownerMetadata.attachedProperties[info.propertyName];
    if (metadata == null) {
      throw ArgumentError(
        'Widget ${ownerMetadata.tagName} has no attached property "${info.propertyName}".',
      );
    }
    if (_usesChildElements(metadata)) {
      final childElements = element.children.whereType<XmlElement>().toList();
      if (childElements.isEmpty) {
        throw ArgumentError(
          'Attached property element <${element.name.local}> must declare child content.',
        );
      }
      return RuntimeAttachedProperty(
        owner: ownerMetadata,
        ownerNamespaceUri: info.ownerNamespaceUri,
        metadata: metadata,
        value: null,
        children: childElements
            .map((child) => _convertElement(child, uri))
            .toList(),
      );
    }
    final rawValue = _propertyElementValue(element);
    final value = _describeValue(rawValue, metadata);
    return RuntimeAttachedProperty(
      owner: ownerMetadata,
      ownerNamespaceUri: info.ownerNamespaceUri,
      metadata: metadata,
      value: value,
    );
  }

  String _propertyElementValue(XmlElement element) {
    final explicit = element.getAttribute('value');
    if (explicit != null && explicit.trim().isNotEmpty) {
      return explicit.trim();
    }
    final buffer = StringBuffer();
    for (final child in element.children) {
      if (child is XmlText) {
        buffer.write(child.text);
      } else if (child is XmlCDATA) {
        buffer.write(child.text);
      }
    }
    final text = buffer.toString().trim();
    if (text.isEmpty) {
      throw ArgumentError(
        'Attached property element <${element.name.local}> must specify a value.',
      );
    }
    return text;
  }

  bool _usesChildElements(PropertyMetadata metadata) {
    return metadata.isChildProperty || metadata.isList;
  }

  void _trackAttached(
    RuntimeAttachedProperty property,
    Set<String> assignedAttached,
  ) {
    final key = _attachedPropertyKey(
      property.ownerNamespaceUri,
      property.owner.tagName,
      property.metadata.name,
    );
    if (!assignedAttached.add(key)) {
      throw ArgumentError(
        'Attached property ${property.owner.tagName}.${property.metadata.name} is assigned multiple times.',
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

  String _qualifiedOwnerName(String namespaceUri, String ownerName) {
    if (namespaceUri.isEmpty) {
      return ownerName;
    }
    return '$namespaceUri::$ownerName';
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
      final resolved = _materializeLiteralValue(metadata, coerced);
      return RuntimeLiteralValue(
        value: resolved,
        expression: coerced.expression,
        isConst: coerced.isConst,
      );
    }
    if (parsedValue is AnimationValue) {
      return RuntimeLiteralValue(
        value: parsedValue.timeline,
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
      source: _parseBindingSourceDescriptor(args['source']),
      converter: args['converter'],
      converterParameter: args['converterParameter'],
      mode: BindingMode.values.firstWhereOrNull(
            (mode) =>
                mode.name.toLowerCase() == (modeValue ?? '').toLowerCase(),
          ) ??
          BindingMode.oneWay,
    );
  }

  BindingSourceDescriptor? _parseBindingSourceDescriptor(String? raw) {
    if (raw == null) {
      return null;
    }
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      return null;
    }
    final normalized = trimmed.toLowerCase();
    final separatorIndex =
        normalized.contains('=') ? normalized.indexOf('=') : normalized.indexOf(':');
    if (separatorIndex != -1) {
      final kind = normalized.substring(0, separatorIndex).trim();
      final name = trimmed.substring(separatorIndex + 1).trim();
      return _bindingSourceFromKind(kind, name);
    }
    return _bindingSourceFromKind(normalized, null);
  }

  BindingSourceDescriptor? _bindingSourceFromKind(String kind, String? name) {
    switch (kind) {
      case 'resource':
        return const BindingSourceDescriptor.resource();
      case 'viewmodel':
      case 'vm':
        return const BindingSourceDescriptor.viewModel();
      case 'element':
      case 'elementname':
        if (name == null || name.isEmpty) {
          return null;
        }
        return BindingSourceDescriptor.element(name);
      case 'template':
        if (name == null || name.isEmpty) {
          return null;
        }
        return BindingSourceDescriptor.template(name);
      default:
        return null;
    }
  }

  RuntimePropertyValue _describeDirectiveValue(
    String raw,
    PropertyMetadata metadata,
  ) {
    return _describeValue(raw.trim(), metadata);
  }

  BindingExpression? _parseBindingAttribute(
    XmlElement element,
    String name,
  ) {
    final raw = element.getAttribute(name);
    if (raw == null || raw.trim().isEmpty) {
      return null;
    }
    return _parseBindingAttributeValue(raw);
  }

  BindingExpression? _parseBindingAttributeValue(String raw) {
    final parsed = _parseValue(raw.trim());
    if (parsed is BindingValue) {
      return parsed.binding;
    }
    if (parsed is LiteralValue && parsed.text.isNotEmpty) {
      return BindingExpression(path: parsed.text);
    }
    return null;
  }

  bool? _parseBoolAttribute(XmlElement element, String name) {
    final raw = element.getAttribute(name);
    if (raw == null || raw.trim().isEmpty) {
      return null;
    }
    final lower = raw.trim().toLowerCase();
    if (lower == 'true') {
      return true;
    }
    if (lower == 'false') {
      return false;
    }
    throw ArgumentError('Invalid boolean literal "$raw" for $name.');
  }

  _TriggerCondition _parseTriggerCondition(String raw) {
    final trimmed = raw.trim();
    if (!trimmed.startsWith('{') || !trimmed.endsWith('}')) {
      throw ArgumentError('Invalid Trigger condition "$raw".');
    }
    final inner = trimmed.substring(1, trimmed.length - 1).trim();
    final spaceIndex = inner.indexOf(' ');
    final keyword =
        (spaceIndex == -1 ? inner : inner.substring(0, spaceIndex)).trim();
    if (keyword != 'Trigger') {
      throw ArgumentError('Unsupported directive "$keyword" inside Trigger.');
    }
    final argsString =
        spaceIndex == -1 ? '' : inner.substring(spaceIndex + 1).trim();
    final args = parseMarkupExtensionArgs(argsString);
    final bindingRaw = args['binding'];
    final binding = bindingRaw == null
        ? null
        : _parseBindingAttributeValue(bindingRaw);
    final equalsRaw = args['equals'];
    final state = args['state'];
    final negate = (args['negate'] ?? '').toLowerCase() == 'true';
    return _TriggerCondition(
      state: state,
      binding: binding,
      equals: equalsRaw,
      negate: negate,
    );
  }

  Object? _materializeLiteralValue(
    PropertyMetadata metadata,
    CoercionResult coerced,
  ) {
    final literal = coerced.literal;
    if (literal == null) {
      return null;
    }
    final typeName = _normalizeTypeName(metadata.type);
    switch (typeName) {
      case 'String':
        return literal is String ? literal : literal.toString();
      case 'int':
        if (literal is int) {
          return literal;
        }
        if (literal is double) {
          return literal.toInt();
        }
        break;
      case 'double':
        if (literal is double) {
          return literal;
        }
        if (literal is int) {
          return literal.toDouble();
        }
        break;
      case 'num':
        if (literal is num) {
          return literal;
        }
        break;
      case 'bool':
        if (literal is bool) {
          return literal;
        }
        break;
      case 'Color':
        if (literal is int) {
          return Color(literal);
        }
        break;
      case 'EdgeInsets':
      case 'EdgeInsetsGeometry':
        if (literal is EdgeInsetsLiteral) {
          return _edgeInsetsFromLiteral(literal);
        }
        break;
      case 'BorderRadius':
        if (literal is BorderRadiusLiteral) {
          return _borderRadiusFromLiteral(literal);
        }
        break;
      case 'Duration':
        if (literal is DurationLiteral) {
          return _durationFromLiteral(literal);
        }
        break;
      case 'Alignment':
      case 'AlignmentGeometry':
        if (literal is String) {
          return _alignmentFromKey(literal);
        }
        break;
      case 'MainAxisAlignment':
        if (literal is String) {
          return _mainAxisAlignmentFromKey(literal);
        }
        break;
      case 'CrossAxisAlignment':
        if (literal is String) {
          return _crossAxisAlignmentFromKey(literal);
        }
        break;
      case 'MainAxisSize':
        if (literal is String) {
          return _mainAxisSizeFromKey(literal);
        }
        break;
      case 'Axis':
        if (literal is String) {
          return _axisFromKey(literal);
        }
        break;
      case 'TextAlign':
        if (literal is String) {
          return _textAlignFromKey(literal);
        }
        break;
      case 'TextBaseline':
        if (literal is String) {
          return _textBaselineFromKey(literal);
        }
        break;
      case 'Curve':
        if (literal is String) {
          return _curveFromKey(literal);
        }
        break;
      case 'WrapAlignment':
        if (literal is String) {
          return _wrapAlignmentFromKey(literal);
        }
        break;
      case 'AutovalidateMode':
        if (literal is String) {
          return _autovalidateModeFromKey(literal);
        }
        break;
      case 'Clip':
        if (literal is String) {
          return _clipFromKey(literal);
        }
        break;
      case 'FlexFit':
        if (literal is String) {
          return _flexFitFromKey(literal);
        }
        break;
      case 'StackFit':
        if (literal is String) {
          return _stackFitFromKey(literal);
        }
        break;
      case 'FloatingActionButtonLocation':
        if (literal is String) {
          return _fabLocationFromKey(literal);
        }
        break;
      case 'TextInputType':
        if (literal is String) {
          return _textInputTypeFromKey(literal);
        }
        break;
    }
    return literal;
  }

  String _normalizeTypeName(String raw) {
    var trimmed = raw.trim();
    if (trimmed.endsWith('?')) {
      trimmed = trimmed.substring(0, trimmed.length - 1);
    }
    return trimmed;
  }

  EdgeInsets _edgeInsetsFromLiteral(EdgeInsetsLiteral literal) {
    switch (literal.kind) {
      case EdgeInsetsLiteralKind.all:
        return EdgeInsets.all(literal.value ?? 0);
      case EdgeInsetsLiteralKind.symmetric:
        return EdgeInsets.symmetric(
          horizontal: literal.horizontal ?? 0,
          vertical: literal.vertical ?? 0,
        );
      case EdgeInsetsLiteralKind.ltrb:
        return EdgeInsets.fromLTRB(
          literal.left ?? 0,
          literal.top ?? 0,
          literal.right ?? 0,
          literal.bottom ?? 0,
        );
    }
  }

  BorderRadius _borderRadiusFromLiteral(BorderRadiusLiteral literal) {
    switch (literal.kind) {
      case BorderRadiusLiteralKind.all:
        return BorderRadius.all(Radius.circular(literal.radius ?? 0));
      case BorderRadiusLiteralKind.only:
        return BorderRadius.only(
          topLeft: Radius.circular(literal.topLeft ?? 0),
          topRight: Radius.circular(literal.topRight ?? 0),
          bottomRight: Radius.circular(literal.bottomRight ?? 0),
          bottomLeft: Radius.circular(literal.bottomLeft ?? 0),
        );
    }
  }

  Duration _durationFromLiteral(DurationLiteral literal) {
    return Duration(
      hours: literal.hours,
      minutes: literal.minutes,
      seconds: literal.seconds,
      milliseconds: literal.milliseconds,
    );
  }

  Alignment? _alignmentFromKey(String key) {
    switch (key) {
      case 'center':
        return Alignment.center;
      case 'topleft':
        return Alignment.topLeft;
      case 'topright':
        return Alignment.topRight;
      case 'bottomleft':
        return Alignment.bottomLeft;
      case 'bottomright':
        return Alignment.bottomRight;
      case 'topcenter':
        return Alignment.topCenter;
      case 'bottomcenter':
        return Alignment.bottomCenter;
      case 'centerleft':
        return Alignment.centerLeft;
      case 'centerright':
        return Alignment.centerRight;
    }
    return null;
  }

  MainAxisAlignment? _mainAxisAlignmentFromKey(String key) {
    switch (key) {
      case 'start':
        return MainAxisAlignment.start;
      case 'end':
        return MainAxisAlignment.end;
      case 'center':
        return MainAxisAlignment.center;
      case 'spacebetween':
        return MainAxisAlignment.spaceBetween;
      case 'spacearound':
        return MainAxisAlignment.spaceAround;
      case 'spaceevenly':
        return MainAxisAlignment.spaceEvenly;
    }
    return null;
  }

  CrossAxisAlignment? _crossAxisAlignmentFromKey(String key) {
    switch (key) {
      case 'start':
        return CrossAxisAlignment.start;
      case 'end':
        return CrossAxisAlignment.end;
      case 'center':
        return CrossAxisAlignment.center;
      case 'stretch':
        return CrossAxisAlignment.stretch;
      case 'baseline':
        return CrossAxisAlignment.baseline;
    }
    return null;
  }

  MainAxisSize? _mainAxisSizeFromKey(String key) {
    switch (key) {
      case 'min':
        return MainAxisSize.min;
      case 'max':
        return MainAxisSize.max;
    }
    return null;
  }

  Axis? _axisFromKey(String key) {
    switch (key) {
      case 'horizontal':
        return Axis.horizontal;
      case 'vertical':
        return Axis.vertical;
    }
    return null;
  }

  TextAlign? _textAlignFromKey(String key) {
    switch (key) {
      case 'left':
        return TextAlign.left;
      case 'right':
        return TextAlign.right;
      case 'center':
        return TextAlign.center;
      case 'justify':
        return TextAlign.justify;
      case 'start':
        return TextAlign.start;
      case 'end':
        return TextAlign.end;
    }
    return null;
  }

  TextBaseline? _textBaselineFromKey(String key) {
    switch (key) {
      case 'alphabetic':
        return TextBaseline.alphabetic;
      case 'ideographic':
        return TextBaseline.ideographic;
    }
    return null;
  }

  Curve? _curveFromKey(String key) {
    switch (key.toLowerCase()) {
      case 'linear':
        return Curves.linear;
      case 'ease':
        return Curves.ease;
      case 'easein':
        return Curves.easeIn;
      case 'easeout':
        return Curves.easeOut;
      case 'easeinout':
        return Curves.easeInOut;
      case 'fastoutslowsin':
        return Curves.fastOutSlowIn;
      case 'decelerate':
        return Curves.decelerate;
      case 'bouncein':
        return Curves.bounceIn;
      case 'bounceout':
        return Curves.bounceOut;
      case 'bounceinout':
        return Curves.bounceInOut;
    }
    return null;
  }

  WrapAlignment? _wrapAlignmentFromKey(String key) {
    switch (key) {
      case 'start':
        return WrapAlignment.start;
      case 'end':
        return WrapAlignment.end;
      case 'center':
        return WrapAlignment.center;
      case 'spacebetween':
        return WrapAlignment.spaceBetween;
      case 'spacearound':
        return WrapAlignment.spaceAround;
      case 'spaceevenly':
        return WrapAlignment.spaceEvenly;
    }
    return null;
  }

  AutovalidateMode? _autovalidateModeFromKey(String key) {
    switch (key) {
      case 'disabled':
        return AutovalidateMode.disabled;
      case 'always':
        return AutovalidateMode.always;
      case 'onuserinteraction':
        return AutovalidateMode.onUserInteraction;
    }
    return null;
  }

  Clip? _clipFromKey(String key) {
    switch (key) {
      case 'none':
        return Clip.none;
      case 'hardedge':
        return Clip.hardEdge;
      case 'antialias':
        return Clip.antiAlias;
      case 'antialiaswithsavelayer':
        return Clip.antiAliasWithSaveLayer;
    }
    return null;
  }

  FlexFit? _flexFitFromKey(String key) {
    switch (key) {
      case 'tight':
        return FlexFit.tight;
      case 'loose':
        return FlexFit.loose;
    }
    return null;
  }

  StackFit? _stackFitFromKey(String key) {
    switch (key) {
      case 'loose':
        return StackFit.loose;
      case 'expand':
        return StackFit.expand;
      case 'passthrough':
        return StackFit.passthrough;
    }
    return null;
  }

  FloatingActionButtonLocation? _fabLocationFromKey(String key) {
    switch (key) {
      case 'starttop':
        return FloatingActionButtonLocation.startTop;
      case 'ministarttop':
        return FloatingActionButtonLocation.miniStartTop;
      case 'centertop':
        return FloatingActionButtonLocation.centerTop;
      case 'minicentertop':
        return FloatingActionButtonLocation.miniCenterTop;
      case 'endtop':
        return FloatingActionButtonLocation.endTop;
      case 'miniendtop':
        return FloatingActionButtonLocation.miniEndTop;
      case 'startfloat':
        return FloatingActionButtonLocation.startFloat;
      case 'ministartfloat':
        return FloatingActionButtonLocation.miniStartFloat;
      case 'centerfloat':
        return FloatingActionButtonLocation.centerFloat;
      case 'minicenterfloat':
        return FloatingActionButtonLocation.miniCenterFloat;
      case 'endfloat':
        return FloatingActionButtonLocation.endFloat;
      case 'miniendfloat':
        return FloatingActionButtonLocation.miniEndFloat;
      case 'startdocked':
        return FloatingActionButtonLocation.startDocked;
      case 'ministartdocked':
        return FloatingActionButtonLocation.miniStartDocked;
      case 'centerdocked':
        return FloatingActionButtonLocation.centerDocked;
      case 'minicenterdocked':
        return FloatingActionButtonLocation.miniCenterDocked;
      case 'enddocked':
        return FloatingActionButtonLocation.endDocked;
      case 'minienddocked':
        return FloatingActionButtonLocation.miniEndDocked;
      case 'endcontained':
        return FloatingActionButtonLocation.endContained;
    }
    return null;
  }

  TextInputType? _textInputTypeFromKey(String key) {
    switch (key) {
      case 'datetime':
        return TextInputType.datetime;
      case 'emailaddress':
        return TextInputType.emailAddress;
      case 'multiline':
        return TextInputType.multiline;
      case 'name':
        return TextInputType.name;
      case 'none':
        return TextInputType.none;
      case 'number':
        return TextInputType.number;
      case 'phone':
        return TextInputType.phone;
      case 'streetaddress':
        return TextInputType.streetAddress;
      case 'text':
        return TextInputType.text;
      case 'url':
        return TextInputType.url;
      case 'visiblepassword':
        return TextInputType.visiblePassword;
    }
    return null;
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
    required this.attachedProperties,
    required this.children,
    this.resources = const [],
    this.visualState,
  });

  final WidgetMetadata metadata;
  final String namespace;
  final List<RuntimeXamlDirective> directives;
  final List<RuntimeDirectiveElement> directiveChildren;
  final List<RuntimeXamlProperty> properties;
  final List<RuntimeAttachedProperty> attachedProperties;
  final List<RuntimeXamlChild> children;
  final List<RuntimeResourceEntry> resources;
  final RuntimeVisualStateManager? visualState;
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

class RuntimeAttachedProperty {
  const RuntimeAttachedProperty({
    required this.owner,
    required this.ownerNamespaceUri,
    required this.metadata,
    this.value,
    this.children = const [],
  });

  final WidgetMetadata owner;
  final String ownerNamespaceUri;
  final PropertyMetadata metadata;
  final RuntimePropertyValue? value;
  final List<RuntimeXamlElement> children;
}

class RuntimeResourceEntry {
  const RuntimeResourceEntry({
    required this.key,
    this.value,
    this.element,
    this.isDynamic = false,
  }) : assert(value != null || element != null,
            'Resource entry must include a value or an element.');

  final String key;
  final RuntimePropertyValue? value;
  final RuntimeXamlElement? element;
  final bool isDynamic;
}

class RuntimeVisualStateManager {
  const RuntimeVisualStateManager({
    required this.states,
    required this.triggers,
    this.initialState,
    this.defaultDuration,
    this.defaultCurve,
    this.stateBinding,
  });

  final List<RuntimeVisualState> states;
  final List<RuntimeVisualStateTrigger> triggers;
  final String? initialState;
  final RuntimePropertyValue? defaultDuration;
  final RuntimePropertyValue? defaultCurve;
  final BindingExpression? stateBinding;
}

class RuntimeVisualState {
  const RuntimeVisualState({
    required this.name,
    required this.setters,
    this.duration,
    this.curve,
  });

  final String name;
  final List<RuntimeVisualStateSetter> setters;
  final RuntimePropertyValue? duration;
  final RuntimePropertyValue? curve;
}

class RuntimeVisualStateSetter {
  const RuntimeVisualStateSetter({
    required this.propertyName,
    required this.metadata,
    required this.value,
  });

  final String propertyName;
  final PropertyMetadata metadata;
  final RuntimePropertyValue value;
}

class RuntimeVisualStateTrigger {
  const RuntimeVisualStateTrigger({
    required this.stateName,
    required this.binding,
    this.equals,
    this.negate = false,
  });

  final String stateName;
  final BindingExpression binding;
  final RuntimePropertyValue? equals;
  final bool negate;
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
  const RuntimeLiteralValue({
    required this.value,
    required this.expression,
    required this.isConst,
  });

  final Object? value;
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

class _PropertyElementInfo {
  const _PropertyElementInfo({
    required this.propertyName,
    required this.ownerName,
    required this.ownerNamespaceUri,
    required this.isAttached,
  });

  final String propertyName;
  final String ownerName;
  final String ownerNamespaceUri;
  final bool isAttached;
}

class _TriggerCondition {
  const _TriggerCondition({
    this.state,
    this.binding,
    this.equals,
    this.negate = false,
  });

  final String? state;
  final BindingExpression? binding;
  final String? equals;
  final bool negate;
}
