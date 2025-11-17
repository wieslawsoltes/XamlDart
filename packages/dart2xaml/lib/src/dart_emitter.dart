/// Emits Dart code from analyzed XAML elements.
library;

import 'dart:collection';

import 'ast.dart';
import 'binding_analyzer.dart';
import 'registry.dart';
import 'source_map.dart';

/// Responsible for converting analyzed elements into Dart source.
class DartEmitter {
  DartEmitter({BindingCodeGenerator? bindingGenerator})
      : bindingGenerator = bindingGenerator ?? const BindingCodeGenerator();

  final BindingCodeGenerator bindingGenerator;
  int _visualStateDepth = 0;
  SourceMapBuilder? _activeSourceMapBuilder;

  DartEmissionResult emitWidget(
    AnalyzedDocument document, {
    String functionName = 'buildXamlWidget',
    Uri? sourceUri,
  }) {
    _activeSourceMapBuilder = SourceMapBuilder();
    final className = document.className;
    late final String code;
    if (className != null && className.trim().isNotEmpty) {
      final normalizedClass = _normalizeClassName(className);
      final vmType = document.dataType?.typeName ?? 'dynamic';
      code = _emitWidgetClass(
        normalizedClass,
        vmType,
        document.root,
      );
    } else {
      code = _emitWidgetFunction(
        document.root,
        functionName,
        document.dataType?.typeName ?? 'dynamic',
      );
    }
    final sourceMap = _activeSourceMapBuilder?.build(sourceUri: sourceUri);
    _activeSourceMapBuilder = null;
    return DartEmissionResult(
      code: code,
      sourceMap: sourceMap?.isNotEmpty == true ? sourceMap : null,
    );
  }

  String _emitWidgetFunction(
    AnalyzedElement element,
    String functionName,
    String vmType,
  ) {
    final writer = _CodeWriter();
    writer.writeln(
      'Widget $functionName(BuildContext context, $vmType vm) {',
    );
    writer.indent();
    writer.write('return ');
    _emitElement(element, writer, templateContext: null);
    writer.writeln(';');
    writer.outdent();
    writer.writeln('}');
    return writer.toString();
  }

  String _emitWidgetClass(
    String className,
    String vmType,
    AnalyzedElement element,
  ) {
    final writer = _CodeWriter();
    writer.writeln('class $className extends StatelessWidget {');
    writer.indent();
    writer.writeln('const $className({super.key, required this.vm});');
    writer.writeln('final $vmType vm;');
    writer.writeln();
    writer.writeln('@override');
    writer.writeln('Widget build(BuildContext context) {');
    writer.indent();
    writer.write('return ');
    _emitElement(element, writer, templateContext: null);
    writer.writeln(';');
    writer.outdent();
    writer.writeln('}');
    writer.outdent();
    writer.writeln('}');
    return writer.toString();
  }

  String _valueExpression(
    PropertyValueDescription value,
    TemplateEmissionContext? templateContext,
    VisualStateEmissionContext? visualStateContext,
  ) {
    final buffer = _CodeWriter();
    _emitValue(value, buffer, templateContext, visualStateContext);
    return buffer.toString();
  }

  void _emitElement(
    AnalyzedElement element,
    _CodeWriter writer, {
    TemplateEmissionContext? templateContext,
    VisualStateEmissionContext? visualStateContext,
    bool allowVisualStateWrapping = true,
    bool wrapWithResources = true,
  }) {
    if (wrapWithResources && element.resources.isNotEmpty) {
      _emitResourceScope(
        element,
        writer,
        templateContext: templateContext,
        visualStateContext: visualStateContext,
        allowVisualStateWrapping: allowVisualStateWrapping,
      );
      return;
    }
    if (allowVisualStateWrapping && element.visualState != null) {
      _emitVisualStateWrapper(
        element,
        writer,
        templateContext: templateContext,
      );
      return;
    }
    final elementName = element.name?.trim();
    final registerElement = elementName != null && elementName.isNotEmpty;
    final attachedGroups = element.attachedProperties.isEmpty
        ? const <_AttachedPropertyWrapperGroup>[]
        : _groupAttachedProperties(element.attachedProperties);
    for (final group in attachedGroups) {
      _emitAttachedWrapperStart(
        group,
        writer,
        templateContext,
        visualStateContext,
      );
    }
    if (registerElement) {
      writer.writeln('XamlNamedElement(');
      writer.indent();
      writer.writeln("name: '$elementName',");
      writer.write('child: ');
    }
    final isConstElement = _canBeConst(element);
    final buffer = StringBuffer();
    if (isConstElement) {
      buffer.write('const ');
    }
    buffer.write('${element.metadata.dartClass}');
    _recordElementSourceLocation(element, writer);
    writer.writeln('${buffer.toString()}(');
    writer.indent();

    final positionalProps = <AnalyzedProperty>[];
    final namedProps = <AnalyzedProperty>[];
    for (final prop in element.properties) {
      if (prop.metadata.positionalIndex != null) {
        positionalProps.add(prop);
      } else {
        namedProps.add(prop);
      }
    }
    positionalProps.sort(
      (a, b) =>
          a.metadata.positionalIndex!.compareTo(b.metadata.positionalIndex!),
    );
    final pendingCallbackInjections = _collectTwoWayBindingInjections(element);

    for (final prop in positionalProps) {
      _emitValue(
        prop.value,
        writer,
        templateContext,
        visualStateContext,
      );
      writer.writeln(',');
    }

    final normalizedName = elementName;
    if (normalizedName != null &&
        normalizedName.isNotEmpty &&
        !element.properties.any((prop) => prop.metadata.name == 'key')) {
      writer.write("key: ValueKey('$normalizedName'),");
      writer.writeln();
    }

    for (final prop in namedProps) {
      final injection = pendingCallbackInjections[prop.metadata.name];
      if (injection != null && injection.existingProperty == prop) {
        _emitTwoWayCallback(
          injection,
          writer,
          templateContext,
          visualStateContext,
        );
        pendingCallbackInjections.remove(prop.metadata.name);
        continue;
      }
      writer.write('${prop.metadata.name}: ');
      _emitValue(
        prop.value,
        writer,
        templateContext,
        visualStateContext,
      );
      writer.writeln(',');
    }

    for (final injection in pendingCallbackInjections.values.toList()) {
      _emitTwoWayCallback(
        injection,
        writer,
        templateContext,
        visualStateContext,
      );
    }

    if (element.children.isNotEmpty) {
      final childProperty = element.childProperty ??
          element.metadata.properties['child'] ??
          element.metadata.properties['children'];
      if (childProperty != null) {
        final normalizedType = childProperty.type.trim();
        final isListProperty = childProperty.isList ||
            normalizedType.startsWith('List<') ||
            normalizedType.startsWith('Iterable<');
        if (isListProperty) {
          writer.writeln('${childProperty.name}: [');
          writer.indent();
          for (final child in element.children) {
            _emitElement(
              child,
              writer,
              templateContext: templateContext,
              visualStateContext: visualStateContext,
            );
            writer.writeln(',');
          }
          writer.outdent();
          writer.writeln('],');
        } else if (element.children.length == 1) {
          writer.write('${childProperty.name}: ');
          _emitElement(
            element.children.first,
            writer,
            templateContext: templateContext,
            visualStateContext: visualStateContext,
          );
          writer.writeln(',');
        }
      }
    }

    writer.outdent();
    writer.write(')');
    if (registerElement) {
      writer.writeln(',');
      writer.outdent();
      writer.write(')');
    }
    for (final group in attachedGroups.reversed) {
      writer.writeln(',');
      writer.outdent();
      writer.write(')');
    }
  }

  void _emitResourceScope(
    AnalyzedElement element,
    _CodeWriter writer, {
    TemplateEmissionContext? templateContext,
    VisualStateEmissionContext? visualStateContext,
    bool allowVisualStateWrapping = true,
  }) {
    writer.writeln('ResourceScope(');
    writer.indent();
    writer.writeln('dictionary: (() {');
    writer.indent();
    writer.writeln('final dictionary = ResourceDictionary();');
    for (final resource in element.resources) {
      writer.write("dictionary.set('${resource.key}', ");
      _emitValue(
        resource.value,
        writer,
        templateContext,
        visualStateContext,
      );
      writer.writeln(');');
    }
    writer.writeln('return dictionary;');
    writer.outdent();
    writer.writeln('})(),');
    writer.write('child: ');
    _emitElement(
      element,
      writer,
      templateContext: templateContext,
      visualStateContext: visualStateContext,
      allowVisualStateWrapping: allowVisualStateWrapping,
      wrapWithResources: false,
    );
    writer.writeln(',');
    writer.outdent();
    writer.write(')');
  }

  void _recordElementSourceLocation(
    AnalyzedElement element,
    _CodeWriter writer,
  ) {
    final builder = _activeSourceMapBuilder;
    if (builder == null) {
      return;
    }
    final location = element.node.location;
    if (location.line < 0 || location.column < 0) {
      return;
    }
    final position = writer.nextWritePosition;
    builder.record(
      location: location,
      generatedLine: position.line,
      generatedColumn: position.column,
      nodeName: element.node.qualifiedName,
      dartClass: element.metadata.dartClass,
    );
  }

  List<_AttachedPropertyWrapperGroup> _groupAttachedProperties(
    List<AttachedPropertyAssignment> assignments,
  ) {
    final map = LinkedHashMap<String, _AttachedPropertyWrapperGroup>();
    final groups = <_AttachedPropertyWrapperGroup>[];
    for (final assignment in assignments) {
      final wrapperClass = assignment.metadata.attachedWrapperClass;
      if (wrapperClass == null || wrapperClass.isEmpty) {
        throw StateError(
          'Attached property ${assignment.owner.tagName}.${assignment.metadata.name} is missing a wrapper class.',
        );
      }
      final childParameter =
          assignment.metadata.attachedChildParameter ?? 'child';
      final key =
          '${assignment.ownerNamespaceUri}::${assignment.owner.tagName}::$wrapperClass';
      final existing = map[key];
      if (existing != null) {
        if (existing.childParameter != childParameter) {
          throw StateError(
            'Attached property ${assignment.owner.tagName}.${assignment.metadata.name} uses conflicting child parameters.',
          );
        }
        existing.assignments.add(assignment);
        continue;
      }
      final group = _AttachedPropertyWrapperGroup(
        wrapperClass: wrapperClass,
        childParameter: childParameter,
      )..assignments.add(assignment);
      map[key] = group;
      groups.add(group);
    }
    return groups;
  }

  void _emitAttachedWrapperStart(
    _AttachedPropertyWrapperGroup group,
    _CodeWriter writer,
    TemplateEmissionContext? templateContext,
    VisualStateEmissionContext? visualStateContext,
  ) {
    writer.writeln('${group.wrapperClass}(');
    writer.indent();
    for (final assignment in group.assignments) {
      final parameter =
          assignment.metadata.attachedValueParameter ?? assignment.metadata.name;
      writer.write('$parameter: ');
      _emitValue(
        assignment.value,
        writer,
        templateContext,
        visualStateContext,
      );
      writer.writeln(',');
    }
    writer.write('${group.childParameter}: ');
  }

  void _emitValue(
    PropertyValueDescription value,
    _CodeWriter writer,
    TemplateEmissionContext? templateContext,
    VisualStateEmissionContext? visualStateContext,
  ) {
    switch (value) {
      case VisualStatePropertyValue visualStateValue:
        final stateVar = visualStateContext?.stateVariable ?? 'stateValues';
        final accessor =
            "$stateVar.get<${visualStateValue.propertyType}>('${visualStateValue.propertyName}')";
        if (visualStateValue.fallback != null) {
          final fallback = _valueExpression(
            visualStateValue.fallback!,
            templateContext,
            visualStateContext,
          );
          writer.write('$accessor ?? $fallback');
        } else {
          writer.write(accessor);
        }
        break;
      case LiteralPropertyValue expressionValue:
        writer.write(expressionValue.expression);
      case BindingPropertyValue bindingValue:
        writer.write(
          bindingGenerator.bindingExpression(bindingValue),
        );
      case WirePropertyValue wireValue:
        writer.write(bindingGenerator.wireExpression(wireValue));
      case ResourcePropertyValue resourceValue:
        writer.write(bindingGenerator.resourceExpression(resourceValue));
      case ElementPropertyValue elementValue:
        _emitElement(
          elementValue.element,
          writer,
          templateContext: templateContext,
        );
      case ElementListPropertyValue listValue:
        writer.writeln('[');
        writer.indent();
        for (final element in listValue.elements) {
          _emitElement(
            element,
            writer,
            templateContext: templateContext,
            visualStateContext: visualStateContext,
          );
          writer.writeln(',');
        }
        writer.outdent();
        writer.write(']');
      case TemplatePropertyValue templateValue:
        final signature = templateValue.signature;
        final itemVar =
            signature.requiresItem ? (templateValue.itemAlias ?? 'item') : null;
        final indexVar = signature.requiresIndex
            ? (templateValue.indexAlias ?? 'index')
            : null;
        final childContext = TemplateEmissionContext(
          itemVar: itemVar,
          indexVar: indexVar,
        );
        if (signature.wrapperClass != null) {
          final prefix = signature.isConstWrapper ? 'const ' : '';
          writer.write('$prefix${signature.wrapperClass}(');
        }
        final parameters = <String>[];
        if (signature.requiresContext) {
          parameters.add('${signature.contextType} context');
        }
        if (signature.requiresItem && itemVar != null) {
          parameters.add('${signature.itemType} $itemVar');
        }
        if (signature.requiresIndex && indexVar != null) {
          parameters.add('${signature.indexType} $indexVar');
        }
        writer.write('(${parameters.join(', ')}) {');
        writer.indent();
        writer.write('return ');
        _emitElement(
          templateValue.template,
          writer,
          templateContext: childContext,
          visualStateContext: visualStateContext,
        );
        writer.writeln(';');
        writer.outdent();
        writer.write('}');
        if (signature.wrapperClass != null) {
          writer.write(')');
        }
      case TemplateBindingValue templateBinding:
        final alias = templateBinding.kind == TemplateBindingKind.item
            ? templateContext?.itemVar ?? 'item'
            : templateContext?.indexVar ?? 'index';
        if (templateBinding.propertyPath == null ||
            templateBinding.propertyPath!.isEmpty) {
          writer.write(alias);
        } else {
          writer.write('$alias.${templateBinding.propertyPath}');
        }
    }
  }

  void _emitVisualStateWrapper(
    AnalyzedElement element,
    _CodeWriter writer, {
    TemplateEmissionContext? templateContext,
  }) {
    final descriptor = element.visualState!;
    final stateVar = '_vs${_visualStateDepth++}';
    writer.writeln('VisualStateBuilder(');
    writer.indent();
    writer.writeln('states: [');
    writer.indent();
    for (final state in descriptor.states) {
      writer.writeln('VisualState(');
      writer.indent();
      writer.writeln("name: '${state.name}',");
      if (state.durationExpression != null) {
        writer.writeln('duration: ${state.durationExpression},');
      }
      if (state.curveExpression != null) {
        writer.writeln('curve: ${state.curveExpression},');
      }
      writer.writeln('properties: [');
      writer.indent();
      for (final setter in state.properties) {
        writer.writeln('VisualStateProperty(');
        writer.indent();
        writer.writeln("name: '${setter.propertyName}',");
        writer.writeln('value: ${setter.expression},');
        writer.outdent();
        writer.writeln('),');
      }
      writer.outdent();
      writer.writeln('],');
      writer.outdent();
      writer.writeln('),');
    }
    writer.outdent();
    writer.writeln('],');

    if (descriptor.triggers.isNotEmpty) {
      writer.writeln('triggers: [');
      writer.indent();
      for (final trigger in descriptor.triggers) {
        writer.writeln('VisualStateTrigger<${trigger.valueType}>(');
        writer.indent();
        writer.writeln("stateName: '${trigger.stateName}',");
        final bindingValue = BindingPropertyValue(
          binding: trigger.binding,
          propertyType: 'ValueListenable<${trigger.valueType}>',
        );
        writer.writeln(
          'listenable: ${bindingGenerator.bindingExpression(bindingValue)},',
        );
        if (trigger.equalsExpression != null) {
          writer.writeln('equals: ${trigger.equalsExpression},');
        }
        if (trigger.negate) {
          writer.writeln(
              'predicate: (value) => value is bool ? !value : value == null,');
        }
        writer.outdent();
        writer.writeln('),');
      }
      writer.outdent();
      writer.writeln('],');
    }

    if (descriptor.stateBinding != null) {
      final bindingValue = BindingPropertyValue(
        binding: descriptor.stateBinding!.binding,
        propertyType: descriptor.stateBinding!.valueType,
      );
      writer.writeln(
        'stateListenable: ${bindingGenerator.bindingExpression(bindingValue)},',
      );
    }
    if (descriptor.initialState != null) {
      writer.writeln("initialState: '${descriptor.initialState}',");
    }
    if (descriptor.defaultDurationExpression != null) {
      writer.writeln(
        'defaultDuration: ${descriptor.defaultDurationExpression},',
      );
    }
    if (descriptor.defaultCurveExpression != null) {
      writer.writeln('defaultCurve: ${descriptor.defaultCurveExpression},');
    }
    writer.writeln('builder: (context, $stateVar) {');
    writer.indent();
    writer.write('return ');
    _emitElement(
      element,
      writer,
      templateContext: templateContext,
      visualStateContext: VisualStateEmissionContext(stateVar),
      allowVisualStateWrapping: false,
    );
    writer.writeln(';');
    writer.outdent();
    writer.writeln('},');
    writer.outdent();
    writer.write(')');
  }

  Map<String, _TwoWayBindingInjection> _collectTwoWayBindingInjections(
    AnalyzedElement element,
  ) {
    final map = <String, _TwoWayBindingInjection>{};
    for (final prop in element.properties) {
      final value = prop.value;
      if (value is! BindingPropertyValue) {
        continue;
      }
      if (!_requiresBindingUpdate(value.binding.mode)) {
        continue;
      }
      if (_isCallbackProperty(prop.metadata)) {
        continue;
      }
      final callbackMetadata = _locateTwoWayCallback(
        element.metadata,
        prop.metadata,
      );
      if (callbackMetadata == null) {
        throw BindingAnalysisException(
          'Property ${prop.metadata.name} on ${element.metadata.tagName} '
          '${value.binding.mode == BindingMode.oneWayToSource ? 'cannot write back to the ViewModel' : 'does not expose an onChanged callback for two-way binding'}.',
          location: prop.location,
        );
      }
      final parameterType = _callbackParameterType(callbackMetadata.type);
      if (parameterType == null) {
        throw BindingAnalysisException(
          'Callback ${callbackMetadata.name} on ${element.metadata.tagName} '
          'must be ValueChanged<T> to support two-way binding for '
          '${prop.metadata.name}.',
          location: prop.location,
        );
      }
      if (map.containsKey(callbackMetadata.name)) {
        final existing = map[callbackMetadata.name]!;
        throw BindingAnalysisException(
          'Widget ${element.metadata.tagName} reuses ${callbackMetadata.name} '
          'for ${existing.sourceProperty.metadata.name} and '
          '${prop.metadata.name}; only one two-way binding can target a '
          'single callback.',
          location: prop.location,
        );
      }
      final existingCallback =
          _findPropertyByName(element.properties, callbackMetadata.name, prop);
      map[callbackMetadata.name] = _TwoWayBindingInjection(
        sourceProperty: prop,
        bindingValue: value,
        callbackProperty: callbackMetadata,
        parameterType: parameterType,
        existingProperty: existingCallback,
      );
    }
    return map;
  }

  void _emitTwoWayCallback(
    _TwoWayBindingInjection injection,
    _CodeWriter writer,
    TemplateEmissionContext? templateContext,
    VisualStateEmissionContext? visualStateContext,
  ) {
    final callbackName = injection.callbackProperty.name;
    final parameterType = injection.parameterType;
    final requestExpression =
        bindingGenerator.bindingRequestLiteral(injection.bindingValue);
    writer.writeln('$callbackName: ($parameterType value) {');
    writer.indent();
    writer.writeln(
      'xamlUpdateBinding(context, vm, $requestExpression, value);',
    );
    final existing = injection.existingProperty;
    if (existing != null) {
      final handlerExpression = _valueExpression(
        existing.value,
        templateContext,
        visualStateContext,
      );
      writer.writeln('final handler = $handlerExpression;');
      writer.writeln('handler?.call(value);');
    }
    writer.outdent();
    writer.writeln('},');
  }

  bool _isCallbackProperty(PropertyMetadata metadata) {
    final normalized = metadata.type.replaceAll('?', '').trim().toLowerCase();
    if (normalized.isEmpty) {
      return false;
    }
    if (normalized.startsWith('valuechanged')) {
      return true;
    }
    return normalized.contains('callback');
  }

  bool _requiresBindingUpdate(BindingMode mode) {
    return mode == BindingMode.twoWay || mode == BindingMode.oneWayToSource;
  }

  PropertyMetadata? _locateTwoWayCallback(
    WidgetMetadata widget,
    PropertyMetadata source,
  ) {
    final capitalized = _capitalize(source.name);
    final candidates = <String>{
      'on${capitalized}Changed',
      'on${capitalized}Updated',
      'on${capitalized}Update',
      'on${capitalized}',
      '${source.name}Changed',
      'onChanged',
    };
    for (final name in candidates) {
      final metadata = widget.properties[name];
      if (metadata != null) {
        return metadata;
      }
    }
    return null;
  }

  String _capitalize(String input) {
    if (input.isEmpty) {
      return input;
    }
    if (input.length == 1) {
      return input.toUpperCase();
    }
    return input[0].toUpperCase() + input.substring(1);
  }

  String? _callbackParameterType(String type) {
    var normalized = type.trim();
    if (normalized.endsWith('?')) {
      normalized = normalized.substring(0, normalized.length - 1).trim();
    }
    if (normalized.startsWith('ValueChanged<') && normalized.endsWith('>')) {
      final inner =
          normalized.substring('ValueChanged<'.length, normalized.length - 1);
      final trimmed = inner.trim();
      return trimmed.isEmpty ? 'dynamic' : trimmed;
    }
    if (normalized == 'ValueChanged') {
      return 'dynamic';
    }
    return null;
  }

  AnalyzedProperty? _findPropertyByName(
    List<AnalyzedProperty> properties,
    String name,
    AnalyzedProperty source,
  ) {
    for (final prop in properties) {
      if (identical(prop, source)) {
        continue;
      }
      if (prop.metadata.name == name) {
        return prop;
      }
    }
    return null;
  }

  bool _canBeConst(AnalyzedElement element) {
    if (!element.metadata.constFriendly) {
      return false;
    }
    if (element.children.isNotEmpty) {
      return false;
    }
    for (final prop in element.properties) {
      final value = prop.value;
      if (value is! LiteralPropertyValue || !value.isConst) {
        return false;
      }
    }
    return true;
  }

  String _normalizeClassName(String input) {
    final separators = RegExp(r'[./\\]');
    final rawParts = input.split(separators).where((part) => part.isNotEmpty);
    final buffer = StringBuffer();
    for (final part in rawParts) {
      final sanitized = part.replaceAll(RegExp(r'[^a-zA-Z0-9_]'), '');
      if (sanitized.isEmpty) {
        continue;
      }
      buffer
        ..write(sanitized[0].toUpperCase())
        ..write(sanitized.length > 1 ? sanitized.substring(1) : '');
    }
    var result = buffer.isEmpty ? 'GeneratedXamlWidget' : buffer.toString();
    if (!RegExp(r'^[A-Za-z_]').hasMatch(result)) {
      result = '_$result';
    }
    return result;
  }
}

/// Generates snippets for bindings/resources/wires.
class BindingCodeGenerator {
  const BindingCodeGenerator();

  String bindingExpression(BindingPropertyValue value) {
    final type = value.propertyType;
    return 'xamlBind<$type>(context, vm, ${bindingRequestLiteral(value)})';
  }

  String wireExpression(WirePropertyValue value) {
    final parameter = _wireParameter(value.arguments);
    final command = "xamlCommand(context, vm, ${_quote(value.methodName)})";
    if (parameter == null) {
      return '$command.asCallback()';
    }
    return '$command.asCallback($parameter)';
  }

  String resourceExpression(ResourcePropertyValue value) {
    final keyLiteral = _quote(value.key);
    final suffix = value.isDynamic ? ', dynamic: true' : '';
    return 'xamlResource(context, $keyLiteral$suffix)';
  }

  String bindingRequestLiteral(BindingPropertyValue value) {
    return _bindingRequest(value);
  }

  String _bindingRequest(BindingPropertyValue value) {
    final binding = value.binding;
    final buffer = StringBuffer('const BindingRequest(')
      ..write("path: ${_quote(binding.path)}");
    if (binding.mode != BindingMode.oneWay) {
      buffer.write(', mode: BindingMode.${binding.mode.name}');
    }
    if (binding.target != null && binding.target!.isNotEmpty) {
      buffer.write(', target: ${_quote(binding.target!)}');
    }
    if (binding.source != null) {
      buffer.write(', source: ${_bindingSourceLiteral(binding.source!)}');
    }
    if (binding.converter != null && binding.converter!.isNotEmpty) {
      buffer.write(', converter: ${_quote(binding.converter!)}');
    }
    if (binding.converterParameter != null &&
        binding.converterParameter!.isNotEmpty) {
      buffer.write(
        ', converterParameter: ${_quote(binding.converterParameter!)}',
      );
    }
    buffer.write(')');
    return buffer.toString();
  }

  String _quote(String input) => "'${input.replaceAll("'", r"\'")}'";

  String _bindingSourceLiteral(BindingSourceDescriptor source) {
    switch (source.type) {
      case BindingSourceType.viewModel:
        return 'BindingSourceDescriptor.viewModel()';
      case BindingSourceType.resource:
        return 'BindingSourceDescriptor.resource()';
      case BindingSourceType.element:
        final name = _quote(source.name ?? '');
        return 'BindingSourceDescriptor.element($name)';
      case BindingSourceType.template:
        final alias = _quote(source.name ?? '');
        return 'BindingSourceDescriptor.template($alias)';
    }
  }

  String? _wireParameter(List<String> arguments) {
    if (arguments.isEmpty) {
      return null;
    }
    if (arguments.length == 1) {
      return arguments.first;
    }
    final joined = arguments.join(', ');
    return '<Object?>[$joined]';
  }
}

class TemplateEmissionContext {
  const TemplateEmissionContext({
    this.itemVar,
    this.indexVar,
  });

  final String? itemVar;
  final String? indexVar;
}

class _CodeWriter {
  final _buffer = StringBuffer();
  int _indent = 0;
  bool _needIndent = true;
  int _line = 1;
  int _column = 1;

  void indent() => _indent++;

  void outdent() {
    if (_indent > 0) {
      _indent--;
    }
  }

  void write(String text) {
    _maybeWriteIndent();
    _writeRaw(text);
  }

  void writeln([String text = '']) {
    if (text.isEmpty) {
      _maybeWriteIndent();
      _writeRaw('\n');
      _needIndent = true;
      return;
    }
    _maybeWriteIndent();
    _writeRaw(text);
    _writeRaw('\n');
    _needIndent = true;
  }

  void _maybeWriteIndent() {
    if (_needIndent) {
      final indentText = '  ' * _indent;
      _writeRaw(indentText);
      _needIndent = false;
    }
  }

  void _writeRaw(String text) {
    _buffer.write(text);
    _advancePosition(text);
  }

  void _advancePosition(String text) {
    for (var i = 0; i < text.length; i++) {
      final char = text[i];
      if (char == '\n') {
        _line++;
        _column = 1;
      } else {
        _column++;
      }
    }
  }

  CodePosition get currentPosition => CodePosition(_line, _column);

  CodePosition get nextWritePosition {
    final upcomingColumn =
        _column + (_needIndent ? (_indent * 2) : 0);
    return CodePosition(_line, upcomingColumn);
  }

  @override
  String toString() => _buffer.toString();
}

class CodePosition {
  const CodePosition(this.line, this.column);

  final int line;
  final int column;
}

class VisualStateEmissionContext {
  const VisualStateEmissionContext(this.stateVariable);

  final String stateVariable;
}

class DartEmissionResult {
  const DartEmissionResult({
    required this.code,
    this.sourceMap,
  });

  final String code;
  final GeneratedSourceMap? sourceMap;
}

class _TwoWayBindingInjection {
  const _TwoWayBindingInjection({
    required this.sourceProperty,
    required this.bindingValue,
    required this.callbackProperty,
    required this.parameterType,
    this.existingProperty,
  });

  final AnalyzedProperty sourceProperty;
  final BindingPropertyValue bindingValue;
  final PropertyMetadata callbackProperty;
  final String parameterType;
  final AnalyzedProperty? existingProperty;
}

class _AttachedPropertyWrapperGroup {
  _AttachedPropertyWrapperGroup({
    required this.wrapperClass,
    required this.childParameter,
  });

  final String wrapperClass;
  final String childParameter;
  final List<AttachedPropertyAssignment> assignments = [];
}
