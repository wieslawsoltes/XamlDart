library xaml_runtime_loader_parser;

import 'package:collection/collection.dart';
import 'package:dart2xaml/dart2xaml.dart';
import 'package:flutter/material.dart';
import 'package:xml/xml.dart';
import 'package:xml/xml_events.dart';

import 'location_formatter.dart';

/// Parses XAML text at runtime using the shared widget registry metadata.
class RuntimeXamlParser {
  RuntimeXamlParser({required this.registry, PropertyValueCoercer? coercer})
      : coercer = coercer ?? PropertyValueCoercer();

  final WidgetRegistry registry;
  final PropertyValueCoercer coercer;
  _RuntimeLocationIndex? _locationIndex;

  RuntimeXamlDocument parse(String source, {Uri? uri}) {
    final document = XmlDocument.parse(source);
    final locations = _RuntimeLocationIndex(
      source: source,
      document: document,
      uri: uri,
    );
    final previous = _locationIndex;
    _locationIndex = locations;
    try {
      final root = _convertElement(document.rootElement, uri);
      final metadata = _extractDocumentMetadata(root);
      return RuntimeXamlDocument(
        root: root,
        className: metadata.className,
        dataType: metadata.dataType,
        adapterSignature: metadata.adapterSignature,
      );
    } finally {
      _locationIndex = previous;
    }
  }

  XamlLocation _elementLocation(XmlElement element) {
    return _locationIndex?.elementLocation(element) ?? XamlLocation.unknown;
  }

  XamlLocation _attributeLocation(XmlAttribute attribute) {
    return _locationIndex?.attributeLocation(attribute) ?? XamlLocation.unknown;
  }

  Never _fail(String message, [XamlLocation? location]) {
    throw ArgumentError('$message${describeXamlLocation(location)}');
  }

  _RuntimeDocumentMetadata _extractDocumentMetadata(
    RuntimeXamlElement root,
  ) {
    String? className;
    String? dataType;
    String? adapterSignature;
    for (final directive in root.directives) {
      switch (directive.name) {
        case 'Class':
          className = _normalizeDirectiveValue(directive.value);
          break;
        case 'DataType':
          dataType = _normalizeDataTypeDirective(directive.value);
          break;
        case 'AdapterSignature':
          adapterSignature = _normalizeDirectiveValue(directive.value);
          break;
      }
    }
    return _RuntimeDocumentMetadata(
      className: className,
      dataType: dataType,
      adapterSignature: adapterSignature,
    );
  }

  String? _normalizeDirectiveValue(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      return null;
    }
    return trimmed;
  }

  String? _normalizeDataTypeDirective(String raw) {
    final normalized = _normalizeDirectiveValue(raw);
    if (normalized == null) {
      return null;
    }
    final hashIndex = normalized.lastIndexOf('#');
    if (hashIndex != -1 && hashIndex < normalized.length - 1) {
      return normalized.substring(hashIndex + 1).trim();
    }
    return normalized;
  }

  RuntimeXamlElement _convertElement(XmlElement element, Uri? uri) {
    final namespace = element.name.namespaceUri ?? element.name.prefix ?? '';
    if (element.name.prefix == 'x') {
      _fail(
        'Directive elements such as <${element.name.local}> cannot be used as roots.',
        _elementLocation(element),
      );
    }
    final widgetMetadata = registry.lookup(namespace, element.name.local);
    if (widgetMetadata == null) {
      final qualifiedName =
          namespace.isEmpty ? element.name.local : '$namespace:${element.name.local}';
      _fail(
        'Unknown widget "$qualifiedName".',
        _elementLocation(element),
      );
    }

    final elementLocation = _elementLocation(element);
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
      final attributeLocation = _attributeLocation(attribute);
      if (prefix == 'x') {
        directives.add(
          RuntimeXamlDirective(
            name: name,
            value: attribute.value.trim(),
            location: attributeLocation,
          ),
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
        _fail(
          'Widget ${widgetMetadata.tagName} has no property "$name".',
          attributeLocation,
        );
      }
      final value = _describeValue(
        attribute.value.trim(),
        metadata,
        location: attributeLocation,
      );
      properties.add(
        RuntimeXamlProperty(
          metadata: metadata,
          value: value,
          location: attributeLocation,
        ),
      );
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
        final metadata = widgetMetadata.properties[propertyElement.propertyName];
        if (metadata == null) {
          _fail(
            'Widget ${widgetMetadata.tagName} has no property "${propertyElement.propertyName}".',
            _elementLocation(child),
          );
        }
        final propertyElementLocation = _elementLocation(child);
        final templateKind = _templateKindForType(metadata.type);
        if (templateKind != null) {
          final templateChild =
              child.children.whereType<XmlElement>().firstOrNull;
          if (templateChild == null) {
            _fail(
              'Template property ${widgetMetadata.tagName}.${metadata.name} requires a child element.',
              propertyElementLocation,
            );
          }
          final templateValue = RuntimeTemplateValue(
            template: _convertElement(templateChild, uri),
            itemAlias: _literalAttribute(child, 'as'),
            indexAlias: _literalAttribute(child, 'index'),
            kind: templateKind,
          );
          properties.add(
            RuntimeXamlProperty(
              metadata: metadata,
              value: templateValue,
              location: propertyElementLocation,
            ),
          );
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
      _fail(
        'x:Triggers requires an accompanying x:VisualStates declaration.',
        _elementLocation(triggersNode),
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
      location: elementLocation,
    );
  }


  RuntimeDirectiveElement _convertDirectiveElement(
    XmlElement element,
    Uri? uri,
  ) {
    final name = element.name.local;
    final location = _elementLocation(element);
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
      location: location,
    );
  }

  List<RuntimeResourceEntry> _parseResourcesDirective(
    XmlElement element,
    Uri? uri,
  ) {
    final entries = <RuntimeResourceEntry>[];
    for (final child in element.children.whereType<XmlElement>()) {
      if (child.name.prefix != 'x' || child.name.local != 'Resource') {
        _fail(
          'x:Resources only supports <x:Resource> entries.',
          _elementLocation(child),
        );
      }
      final keyAttribute =
          _attributeByQualifiedNames(child, const ['key', 'x:Key']);
      final rawKey = keyAttribute?.value;
      var normalizedKey = rawKey?.trim();
      final keyLocation = keyAttribute == null
          ? _elementLocation(child)
          : _attributeLocation(keyAttribute);
      if (normalizedKey == null || normalizedKey.isEmpty) {
        _fail('x:Resource entries require a key.', keyLocation);
      }
      final mode = child.getAttribute('mode');
      final isDynamic = mode != null && mode.trim().toLowerCase() == 'dynamic';
      final valueAttributeNode =
          _attributeByQualifiedNames(child, const ['value']);
      final valueAttribute = valueAttributeNode?.value;
      final entryLocation = _elementLocation(child);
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
          location: valueAttributeNode == null
              ? entryLocation
              : _attributeLocation(valueAttributeNode),
        );
      } else {
        final elementChild = child.children.whereType<XmlElement>().firstOrNull;
        if (elementChild != null) {
          elementValue = _convertElement(elementChild, uri);
        }
      }
      if (value == null && elementValue == null) {
        _fail(
          'x:Resource "$normalizedKey" must provide a value.',
          entryLocation,
        );
      }
      final entryKey = normalizedKey!;
      entries.add(
        RuntimeResourceEntry(
          key: entryKey,
          value: value,
          element: elementValue,
          isDynamic: isDynamic,
          location: entryLocation,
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
      _fail(
        'x:VisualStates requires at least one x:VisualState child.',
        _elementLocation(element),
      );
    }
    final initialState = element.getAttribute('initial')?.trim();
    final durationAttribute = element.getAttributeNode('defaultDuration');
    final durationAttr = durationAttribute?.value;
    RuntimePropertyValue? defaultDuration;
    if (durationAttr != null && durationAttr.trim().isNotEmpty) {
      defaultDuration = _describeDirectiveValue(
        durationAttr,
        const PropertyMetadata(name: 'defaultDuration', type: 'Duration'),
        location: durationAttribute == null
            ? _elementLocation(element)
            : _attributeLocation(durationAttribute),
      );
    }
    final curveAttribute = element.getAttributeNode('defaultCurve');
    final curveAttr = curveAttribute?.value;
    RuntimePropertyValue? defaultCurve;
    if (curveAttr != null && curveAttr.trim().isNotEmpty) {
      defaultCurve = _describeDirectiveValue(
        curveAttr,
        const PropertyMetadata(name: 'defaultCurve', type: 'Curve'),
        location: curveAttribute == null
            ? _elementLocation(element)
            : _attributeLocation(curveAttribute),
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
      _fail('x:VisualState requires a name attribute.', _elementLocation(element));
    }
    RuntimePropertyValue? duration;
    final durationAttribute = element.getAttributeNode('duration');
    final durationAttr = durationAttribute?.value;
    if (durationAttr != null && durationAttr.trim().isNotEmpty) {
      duration = _describeDirectiveValue(
        durationAttr,
        const PropertyMetadata(name: 'duration', type: 'Duration'),
        location: durationAttribute == null
            ? _elementLocation(element)
            : _attributeLocation(durationAttribute),
      );
    }
    RuntimePropertyValue? curve;
    final curveAttribute = element.getAttributeNode('curve');
    final curveAttr = curveAttribute?.value;
    if (curveAttr != null && curveAttr.trim().isNotEmpty) {
      curve = _describeDirectiveValue(
        curveAttr,
        const PropertyMetadata(name: 'curve', type: 'Curve'),
        location: curveAttribute == null
            ? _elementLocation(element)
            : _attributeLocation(curveAttribute),
      );
    }
    final setters = <RuntimeVisualStateSetter>[];
    for (final setter in element.children.whereType<XmlElement>()) {
      if (setter.name.prefix != 'x' || setter.name.local != 'Setter') {
        continue;
      }
      final propertyName = setter.getAttribute('property');
      if (propertyName == null || propertyName.trim().isEmpty) {
        _fail('x:Setter requires a property attribute.', _elementLocation(setter));
      }
      final metadata = widget.properties[propertyName];
      if (metadata == null) {
        _fail(
          'Widget ${widget.tagName} has no property "$propertyName" to animate.',
          _elementLocation(setter),
        );
      }
      if (metadata.isChildProperty) {
        _fail(
          'Visual states do not support child properties like "$propertyName" on ${widget.tagName}.',
          _elementLocation(setter),
        );
      }
      final valueAttribute = setter.getAttributeNode('value');
      final valueAttr = valueAttribute?.value;
      if (valueAttr == null || valueAttr.trim().isEmpty) {
        _fail('x:Setter for $propertyName requires a value.', _elementLocation(setter));
      }
      final setterValue = _describeDirectiveValue(
        valueAttr,
        metadata,
        location: valueAttribute == null
            ? _elementLocation(setter)
            : _attributeLocation(valueAttribute),
      );
      setters.add(
        RuntimeVisualStateSetter(
          propertyName: metadata.name,
          metadata: metadata,
          value: setterValue,
        ),
      );
    }
    if (setters.isEmpty) {
      _fail(
        'x:VisualState "${name.trim()}" must declare at least one x:Setter.',
        _elementLocation(element),
      );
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
    final conditionAttribute = element.getAttributeNode('condition');
    final conditionAttr = conditionAttribute?.value;
    _TriggerCondition? condition;
    if (conditionAttr != null && conditionAttr.trim().isNotEmpty) {
      condition = _parseTriggerCondition(
        conditionAttr,
        location: conditionAttribute == null
            ? _elementLocation(element)
            : _attributeLocation(conditionAttribute),
      );
    }
    final stateAttr = element.getAttribute('state');
    final stateName = (condition?.state ?? stateAttr)?.trim() ?? '';
    if (stateName.isEmpty) {
      _fail('x:Trigger requires a state name.', _elementLocation(element));
    }
    final bindingAttr = element.getAttribute('binding');
    final binding = condition?.binding ??
        (bindingAttr == null || bindingAttr.trim().isEmpty
            ? null
            : _parseBindingAttributeValue(bindingAttr));
    if (binding == null) {
      _fail('x:Trigger requires a binding expression.', _elementLocation(element));
    }
    final equalsAttribute = element.getAttributeNode('equals');
    final equalsAttr = condition?.equals ?? equalsAttribute?.value;
    final equalsLocation = condition?.location ??
        (equalsAttribute == null
            ? _elementLocation(element)
            : _attributeLocation(equalsAttribute));
    RuntimePropertyValue? equalsValue;
    if (equalsAttr != null && equalsAttr.trim().isNotEmpty) {
      equalsValue = _describeDirectiveValue(
        equalsAttr,
        const PropertyMetadata(name: 'equals', type: 'Object?'),
        location: equalsLocation,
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
    final attributeLocation = _attributeLocation(attribute);
    final ownerMetadata = registry.lookup(ownerNamespaceUri, ownerName);
    if (ownerMetadata == null) {
      _fail(
        'Unknown attached property owner "${_qualifiedOwnerName(ownerNamespaceUri, ownerName)}".',
        attributeLocation,
      );
    }
    final metadata = ownerMetadata.attachedProperties[propertyName];
    if (metadata == null) {
      _fail(
        'Widget ${ownerMetadata.tagName} has no attached property "$propertyName".',
        attributeLocation,
      );
    }
    final value = _describeValue(
      attribute.value.trim(),
      metadata,
      location: attributeLocation,
    );
    return RuntimeAttachedProperty(
      owner: ownerMetadata,
      ownerNamespaceUri: ownerNamespaceUri,
      metadata: metadata,
      value: value,
      location: attributeLocation,
    );
  }

  RuntimeAttachedProperty _parseAttachedPropertyElement(
    XmlElement element,
    _PropertyElementInfo info,
    Uri? uri,
  ) {
    final ownerMetadata = registry.lookup(info.ownerNamespaceUri, info.ownerName);
    if (ownerMetadata == null) {
      _fail(
        'Unknown attached property owner "${_qualifiedOwnerName(info.ownerNamespaceUri, info.ownerName)}".',
        _elementLocation(element),
      );
    }
    final metadata = ownerMetadata.attachedProperties[info.propertyName];
    if (metadata == null) {
      _fail(
        'Widget ${ownerMetadata.tagName} has no attached property "${info.propertyName}".',
        _elementLocation(element),
      );
    }
    final elementLocation = _elementLocation(element);
    if (_usesChildElements(metadata)) {
      final childElements = element.children.whereType<XmlElement>().toList();
      if (childElements.isEmpty) {
        _fail(
          'Attached property element <${element.name.local}> must declare child content.',
          elementLocation,
        );
      }
      return RuntimeAttachedProperty(
        owner: ownerMetadata,
        ownerNamespaceUri: info.ownerNamespaceUri,
        metadata: metadata,
        value: null,
        location: elementLocation,
        children: childElements
            .map((child) => _convertElement(child, uri))
            .toList(),
      );
    }
    final rawValue = _propertyElementValue(element);
    final value = _describeValue(
      rawValue,
      metadata,
      location: elementLocation,
    );
    return RuntimeAttachedProperty(
      owner: ownerMetadata,
      ownerNamespaceUri: info.ownerNamespaceUri,
      metadata: metadata,
      value: value,
      location: elementLocation,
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
      _fail(
        'Attached property element <${element.name.local}> must specify a value.',
        _elementLocation(element),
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
      _fail(
        'Attached property ${property.owner.tagName}.${property.metadata.name} is assigned multiple times.',
        property.location,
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

  XmlAttribute? _attributeByQualifiedNames(
    XmlElement element,
    List<String> names,
  ) {
    for (final name in names) {
      for (final attribute in element.attributes) {
        if (attribute.name.qualified == name) {
          return attribute;
        }
      }
    }
    return null;
  }

  RuntimePropertyValue _describeValue(
    String raw,
    PropertyMetadata metadata, {
    XamlLocation? location,
  }) {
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
    _fail('Unsupported value "$raw" for ${metadata.name}.', location);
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

  RuntimeTemplateKind? _templateKindForType(String type) {
    final normalized = _normalizeType(type);
    if (normalized.startsWith('XamlTemplateBuilder')) {
      return RuntimeTemplateKind.templateBuilder;
    }
    if (normalized.startsWith('XamlDataTemplate')) {
      return RuntimeTemplateKind.dataTemplate;
    }
    return null;
  }

  String _normalizeType(String type) => type.replaceAll('?', '').trim();

  RuntimePropertyValue _describeDirectiveValue(
    String raw,
    PropertyMetadata metadata, {
    XamlLocation? location,
  }) {
    return _describeValue(
      raw.trim(),
      metadata,
      location: location,
    );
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
    final attribute = element.getAttributeNode(name);
    final raw = attribute?.value;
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
    _fail(
      'Invalid boolean literal "$raw" for $name.',
      attribute == null ? _elementLocation(element) : _attributeLocation(attribute),
    );
  }

  String? _literalAttribute(XmlElement element, String name) {
    final raw = element.getAttribute(name);
    if (raw == null) {
      return null;
    }
    final trimmed = raw.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  _TriggerCondition _parseTriggerCondition(
    String raw, {
    XamlLocation? location,
  }) {
    final trimmed = raw.trim();
    if (!trimmed.startsWith('{') || !trimmed.endsWith('}')) {
      _fail('Invalid Trigger condition "$raw".', location);
    }
    final inner = trimmed.substring(1, trimmed.length - 1).trim();
    final spaceIndex = inner.indexOf(' ');
    final keyword =
        (spaceIndex == -1 ? inner : inner.substring(0, spaceIndex)).trim();
    if (keyword != 'Trigger') {
      _fail('Unsupported directive "$keyword" inside Trigger.', location);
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
      location: location,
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

class _RuntimeDocumentMetadata {
  const _RuntimeDocumentMetadata({
    this.className,
    this.dataType,
    this.adapterSignature,
  });

  final String? className;
  final String? dataType;
  final String? adapterSignature;
}

class RuntimeXamlDocument {
  const RuntimeXamlDocument({
    required this.root,
    this.className,
    this.dataType,
    this.adapterSignature,
  });

  final RuntimeXamlElement root;
  final String? className;
  final String? dataType;
  final String? adapterSignature;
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
    this.location = XamlLocation.unknown,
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
  final XamlLocation location;
}

class RuntimeXamlDirective {
  const RuntimeXamlDirective({
    required this.name,
    required this.value,
    this.location = XamlLocation.unknown,
  });

  final String name;
  final String value;
  final XamlLocation location;
}

class RuntimeDirectiveElement {
  const RuntimeDirectiveElement({
    required this.name,
    required this.properties,
    required this.directiveChildren,
    required this.elementChildren,
    this.location = XamlLocation.unknown,
  });

  final String name;
  final Map<String, String> properties;
  final List<RuntimeDirectiveElement> directiveChildren;
  final List<RuntimeXamlElement> elementChildren;
  final XamlLocation location;
}

class RuntimeXamlProperty {
  const RuntimeXamlProperty({
    required this.metadata,
    required this.value,
    this.location = XamlLocation.unknown,
  });

  final PropertyMetadata metadata;
  final RuntimePropertyValue value;
  final XamlLocation location;
}

class RuntimeAttachedProperty {
  const RuntimeAttachedProperty({
    required this.owner,
    required this.ownerNamespaceUri,
    required this.metadata,
    this.value,
    this.children = const [],
    this.location = XamlLocation.unknown,
  });

  final WidgetMetadata owner;
  final String ownerNamespaceUri;
  final PropertyMetadata metadata;
  final RuntimePropertyValue? value;
  final List<RuntimeXamlElement> children;
  final XamlLocation location;
}

class RuntimeResourceEntry {
  const RuntimeResourceEntry({
    required this.key,
    this.value,
    this.element,
    this.isDynamic = false,
    this.location = XamlLocation.unknown,
  })  : assert(value != null || element != null,
            'Resource entry must include a value or an element.');

  final String key;
  final RuntimePropertyValue? value;
  final RuntimeXamlElement? element;
  final bool isDynamic;
  final XamlLocation location;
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

class RuntimeTemplateValue extends RuntimePropertyValue {
  const RuntimeTemplateValue({
    required this.template,
    required this.kind,
    this.itemAlias,
    this.indexAlias,
  });

  final RuntimeXamlElement template;
  final RuntimeTemplateKind kind;
  final String? itemAlias;
  final String? indexAlias;
}

enum RuntimeTemplateKind { templateBuilder, dataTemplate }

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
    this.location,
  });

  final String? state;
  final BindingExpression? binding;
  final String? equals;
  final bool negate;
  final XamlLocation? location;
}

class _RuntimeLocationIndex {
  _RuntimeLocationIndex({
    required String source,
    required XmlDocument document,
    required Uri? uri,
  }) : _lineTracker = _RuntimeLineTracker(uri, source) {
    final snapshots = parseEvents(
      source,
      withLocation: true,
    ).whereType<XmlStartElementEvent>().map(
      (event) {
        return _ElementSnapshot(
          qualifiedName: event.name,
          start: event.start,
          end: event.stop,
          attributeSpans: _collectAttributeSpans(source, event.start, event.stop),
        );
      },
    ).toList(growable: false);
    _assign(document.rootElement, snapshots.iterator);
  }

  final _RuntimeLineTracker _lineTracker;
  final Map<XmlElement, XamlLocation> _elementLocations = {};
  final Map<XmlAttribute, XamlLocation> _attributeLocations = {};

  XamlLocation elementLocation(XmlElement element) {
    return _elementLocations[element] ?? XamlLocation.unknown;
  }

  XamlLocation attributeLocation(XmlAttribute attribute) {
    return _attributeLocations[attribute] ?? XamlLocation.unknown;
  }

  void _assign(XmlElement element, Iterator<_ElementSnapshot> iterator) {
    XamlLocation elementLocation = XamlLocation.unknown;
    List<_AttributeSpan> attributeSpans = const [];
    if (iterator.moveNext()) {
      final snapshot = iterator.current;
      elementLocation = _lineTracker.locationFor(snapshot.start, snapshot.end);
      attributeSpans = snapshot.attributeSpans;
      assert(
        snapshot.qualifiedName == element.name.qualified ||
            (snapshot.qualifiedName == element.name.local &&
                (element.name.prefix == null || element.name.prefix!.isEmpty)),
        'Mismatched element ordering while assigning locations.',
      );
    }
    _elementLocations[element] = elementLocation;
    final attributes = element.attributes;
    final limit =
        attributeSpans.length < attributes.length ? attributeSpans.length : attributes.length;
    for (var i = 0; i < limit; i++) {
      _attributeLocations[attributes[i]] =
          _lineTracker.locationFor(attributeSpans[i].start, attributeSpans[i].end);
    }
    for (final child in element.children.whereType<XmlElement>()) {
      _assign(child, iterator);
    }
  }

  static List<_AttributeSpan> _collectAttributeSpans(
    String buffer,
    int? start,
    int? stop,
  ) {
    if (start == null || stop == null || start < 0 || stop <= start) {
      return const [];
    }
    final tag = buffer.substring(start, stop);
    if (tag.isEmpty) {
      return const [];
    }
    final spans = <_AttributeSpan>[];
    var index = 0;
    if (tag[index] == '<') {
      index++;
      while (index < tag.length) {
        final code = tag.codeUnitAt(index);
        if (_isWhitespace(code) || tag[index] == '>' || tag[index] == '/') {
          break;
        }
        index++;
      }
    }
    while (index < tag.length) {
      index = _consumeWhitespace(tag, index);
      if (index >= tag.length) {
        break;
      }
      final current = tag[index];
      if (current == '>' || current == '/') {
        index++;
        continue;
      }
      final attributeStart = index;
      while (index < tag.length) {
        final code = tag.codeUnitAt(index);
        if (code == 0x3D || _isWhitespace(code) || tag[index] == '>' || tag[index] == '/') {
          break;
        }
        index++;
      }
      index = _consumeWhitespace(tag, index);
      if (index < tag.length && tag[index] == '=') {
        index++;
        index = _consumeWhitespace(tag, index);
        if (index < tag.length) {
          final quote = tag[index];
          if (quote == '"' || quote == '\'') {
            index++;
            while (index < tag.length && tag[index] != quote) {
              index++;
            }
            if (index < tag.length) {
              index++;
            }
          } else {
            while (index < tag.length) {
              final code = tag.codeUnitAt(index);
              if (_isWhitespace(code) || tag[index] == '>' || tag[index] == '/') {
                break;
              }
              index++;
            }
          }
        }
      }
      spans.add(_AttributeSpan(start: start + attributeStart, end: start + index));
    }
    return spans;
  }

  static int _consumeWhitespace(String buffer, int index) {
    while (index < buffer.length && _isWhitespace(buffer.codeUnitAt(index))) {
      index++;
    }
    return index;
  }

  static bool _isWhitespace(int codeUnit) =>
      codeUnit == 0x20 || codeUnit == 0x09 || codeUnit == 0x0A || codeUnit == 0x0D;
}

class _AttributeSpan {
  const _AttributeSpan({required this.start, required this.end});

  final int start;
  final int end;
}

class _ElementSnapshot {
  _ElementSnapshot({
    required this.qualifiedName,
    required this.start,
    required this.end,
    required this.attributeSpans,
  });

  final String qualifiedName;
  final int? start;
  final int? end;
  final List<_AttributeSpan> attributeSpans;
}

class _RuntimeLineTracker {
  _RuntimeLineTracker(this._uri, String source)
      : _lineOffsets = _computeOffsets(source);

  final Uri? _uri;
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

  XamlLocation locationFor(int? start, int? stop) {
    if (start == null || stop == null || start < 0 || stop < start) {
      return XamlLocation.unknown;
    }
    final position = _positionOf(start);
    return XamlLocation(
      uri: _uri,
      offset: start,
      line: position.line,
      column: position.column,
      length: stop - start,
    );
  }

  _LinePosition _positionOf(int offset) {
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
  const _LinePosition({required this.line, required this.column});

  final int line;
  final int column;
}
