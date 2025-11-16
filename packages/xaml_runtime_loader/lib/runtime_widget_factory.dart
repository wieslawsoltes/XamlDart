import 'dart:collection';

import 'package:collection/collection.dart';
import 'package:dart2xaml/dart2xaml.dart' as compiler;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:xaml_runtime/runtime.dart';

import 'src/runtime_parser.dart';
import 'src/location_formatter.dart';

typedef RuntimeWidgetBuilder = Widget Function(RuntimeBuildContext context);

typedef RuntimeAttachedPropertyBuilder<TVm extends Object>
    = Widget Function(
  _RuntimeBuildContext<TVm> context,
  Widget child,
  List<RuntimeResolvedAttachedProperty> properties,
);

class RuntimeResolvedAttachedProperty {
  const RuntimeResolvedAttachedProperty({
    required this.property,
    this.value,
    this.children = const [],
  });

  final RuntimeAttachedProperty property;
  final Object? value;
  final List<Widget> children;
}

String _messageWithLocation(String message, compiler.XamlLocation? location) {
  return '$message${describeXamlLocation(location)}';
}

class RuntimeWidgetFactory<TVm extends Object> {
  const RuntimeWidgetFactory(
    this.builders, {
    this.attachedPropertyBuilders = const {},
  });

  final Map<String, RuntimeWidgetBuilder> builders;
  final Map<String, RuntimeAttachedPropertyBuilder<TVm>>
      attachedPropertyBuilders;

  Widget build(
    RuntimeXamlElement element,
    BuildContext buildContext,
    TVm vm,
    BindingAdapter<TVm> adapter, {
    _TemplateScope? scope,
    Map<String, Object?>? inheritedResources,
  }) {
    final key = compiler.WidgetRegistry.qualifiedName(
      element.namespace,
      element.metadata.tagName,
    );
    final builder = builders[key];
    if (builder == null) {
      return const SizedBox.shrink();
    }
    final context = _RuntimeBuildContext<TVm>(
      element: element,
      vm: vm,
      adapter: adapter,
      factory: this,
      scope: scope,
      buildContext: buildContext,
      localResources: inheritedResources,
    );
    final resourceState = _prepareResources(context);
    var widget = _buildWithVisualStates(resourceState.context, builder);
    if (resourceState.dictionary != null) {
      widget = ResourceScope(
        dictionary: resourceState.dictionary!,
        child: widget,
      );
    }
    widget = _wrapAttachedProperties(resourceState.context, widget);
    return _wrapWithElementRegistration(resourceState.context, widget);
  }

  Widget _buildWithVisualStates(
    _RuntimeBuildContext<TVm> context,
    RuntimeWidgetBuilder builder,
  ) {
    final manager = context.element.visualState;
    if (manager == null || manager.states.isEmpty) {
      return builder(context);
    }
    final resolvedDefaultDuration = manager.defaultDuration == null
        ? null
        : resolveValue<Duration>(manager.defaultDuration!, context);
    final resolvedDefaultCurve = manager.defaultCurve == null
        ? null
        : resolveValue<Curve>(manager.defaultCurve!, context);
    final initialOverrides = _initialVisualOverrides(context, manager);
    return VisualStateBuilder(
      states: _buildVisualStates(context, manager),
      triggers: _buildVisualStateTriggers(context, manager),
      stateListenable: _resolveStateListenable(context, manager),
      initialState: manager.initialState,
      defaultDuration:
          resolvedDefaultDuration ?? const Duration(milliseconds: 200),
      defaultCurve: resolvedDefaultCurve ?? Curves.linear,
      builder: (innerContext, values) {
        final overrides = values.toMap();
        Map<String, dynamic>? merged;
        if (overrides.isEmpty) {
          merged = initialOverrides;
        } else if (initialOverrides == null) {
          merged = overrides;
        } else {
          merged = {...initialOverrides, ...overrides};
        }
        final scopedContext =
            merged == null ? context : context.withVisualStateOverrides(merged);
        return builder(scopedContext);
      },
    );
  }

  List<VisualState> _buildVisualStates(
    _RuntimeBuildContext<TVm> context,
    RuntimeVisualStateManager manager,
  ) {
    final states = <VisualState>[];
    for (final state in manager.states) {
      final properties = <VisualStateProperty>[];
      for (final setter in state.setters) {
        final resolved = resolveValue<Object?>(setter.value, context);
        properties.add(
          VisualStateProperty(
            name: setter.propertyName,
            value: resolved,
          ),
        );
      }
      final duration = state.duration == null
          ? null
          : resolveValue<Duration>(state.duration!, context);
      final curve = state.curve == null
          ? null
          : resolveValue<Curve>(state.curve!, context);
      states.add(
        VisualState(
          name: state.name,
          duration: duration,
          curve: curve ?? Curves.linear,
          properties: properties,
        ),
      );
    }
    return states;
  }

  List<VisualStateTriggerBase> _buildVisualStateTriggers(
    _RuntimeBuildContext<TVm> context,
    RuntimeVisualStateManager manager,
  ) {
    final triggers = <VisualStateTriggerBase>[];
    for (final trigger in manager.triggers) {
      final request = _bindingRequestFromExpression(trigger.binding);
      final listenable = _resolveTriggerListenable(context, request);
      if (listenable == null) {
        continue;
      }
      final equalsValue = trigger.equals == null
          ? null
          : resolveValue<Object?>(trigger.equals!, context);
      triggers.add(
        VisualStateTrigger<dynamic>(
          stateName: trigger.stateName,
          listenable: listenable,
          equals: equalsValue,
          predicate: trigger.negate
              ? (value) => value is bool ? !value : value == null
              : null,
        ),
      );
    }
    return triggers;
  }

  ValueListenable<dynamic>? _resolveTriggerListenable(
    _RuntimeBuildContext<TVm> context,
    BindingRequest request,
  ) {
    final source = request.source;
    if (source != null && source.type != BindingSourceType.viewModel) {
      return null;
    }
    return context.adapter.bindingListenable<Object?>(
      context.vm,
      request.path,
    );
  }

  Map<String, dynamic>? _initialVisualOverrides(
    _RuntimeBuildContext<TVm> context,
    RuntimeVisualStateManager manager,
  ) {
    final initialName = manager.initialState ?? manager.states.first.name;
    final state = manager.states
        .firstWhereOrNull((runtimeState) => runtimeState.name == initialName);
    if (state == null) {
      return null;
    }
    final overrides = <String, dynamic>{};
    for (final setter in state.setters) {
      overrides[setter.propertyName] =
          resolveValue<Object?>(setter.value, context);
    }
    return overrides.isEmpty ? null : overrides;
  }

  ValueListenable<String?>? _resolveStateListenable(
    _RuntimeBuildContext<TVm> context,
    RuntimeVisualStateManager manager,
  ) {
    final binding = manager.stateBinding;
    if (binding == null) {
      return null;
    }
    final request = _bindingRequestFromExpression(binding);
    return xamlBind<ValueListenable<String?>>(
      context.buildContext,
      context.vm,
      request,
    );
  }

  Object? _resolveResourceEntry(
    _RuntimeBuildContext<TVm> context,
    RuntimeResourceEntry entry,
  ) {
    if (entry.value != null) {
      return resolveValue<Object?>(entry.value!, context);
    }
    if (entry.element != null) {
      return build(
        entry.element!,
        context.buildContext,
        context.vm,
        context.adapter,
        scope: context.scope,
        inheritedResources: context.localResources,
      );
    }
    return null;
  }

  _ResourceBuildState<TVm> _prepareResources(
    _RuntimeBuildContext<TVm> context,
  ) {
    final entries = context.element.resources;
    if (entries.isEmpty) {
      return _ResourceBuildState(context: context);
    }
    final values = <String, Object?>{};
    for (final entry in entries) {
      final evaluationContext = context.withLocalResources(values);
      values[entry.key] = _resolveResourceEntry(evaluationContext, entry);
    }
    final dictionary = ResourceDictionary();
    values.forEach(dictionary.set);
    final scopedContext = context.withLocalResources(values);
    return _ResourceBuildState(
      context: scopedContext,
      dictionary: dictionary,
    );
  }

  List<Widget> _buildDirectiveWidgets(
    _RuntimeBuildContext<TVm> context,
  ) {
    final directives = context.element.directiveChildren;
    if (directives.isEmpty) {
      return const [];
    }
    final widgets = <Widget>[];
    for (var i = 0; i < directives.length; i++) {
      final directive = directives[i];
      switch (directive.name) {
        case 'If':
          final request = _parseDirectiveBinding(directive.properties['test']);
          final testValue = request != null
              ? xamlBind<bool?>(
                    context.buildContext,
                    context.vm,
                    request,
                  ) ??
                  false
              : false;
          final directiveChild = _buildDirectiveChild(
            context,
            directive.elementChildren.firstOrNull,
          );
          Widget? elseChild;
          if (i + 1 < directives.length && directives[i + 1].name == 'Else') {
            elseChild = _buildDirectiveChild(
              context,
              directives[i + 1].elementChildren.firstOrNull,
            );
            i++;
          }
          widgets.add(
            XamlIf(
              test: testValue,
              child: directiveChild ?? const SizedBox.shrink(),
              elseChild: elseChild,
            ),
          );
          break;
        case 'Else':
          throw ArgumentError(
            _messageWithLocation(
              'x:Else must follow an x:If directive.',
              directive.location,
            ),
          );
        case 'For':
          final itemsRequest =
              _parseDirectiveBinding(directive.properties['items']);
          final items = itemsRequest != null
              ? xamlBind<Iterable<dynamic>?>(
                    context.buildContext,
                    context.vm,
                    itemsRequest,
                  ) ??
                  const []
              : const <dynamic>[];
          final alias = directive.properties['as'] ?? 'item';
          final childElement = directive.elementChildren.isEmpty
              ? null
              : directive.elementChildren.first;
          widgets.add(
            XamlFor<dynamic>(
              items: items,
              builder: (innerContext, item, index) {
                if (childElement == null) {
                  return const SizedBox.shrink();
                }
                final templateScope = _TemplateScope(
                  itemAlias: alias,
                  item: item,
                  indexAlias: 'index',
                  index: index,
                );
                return build(
                  childElement,
                  context.buildContext,
                  context.vm,
                  context.adapter,
                  scope: templateScope,
                );
              },
            ),
          );
          break;
        default:
          break;
      }
    }
    return widgets;
  }

  Widget _wrapAttachedProperties(
    _RuntimeBuildContext<TVm> context,
    Widget child,
  ) {
    final properties = context.element.attachedProperties;
    if (properties.isEmpty) {
      return child;
    }
    final groups = LinkedHashMap<String, List<RuntimeAttachedProperty>>();
    final order = <String>[];
    for (final property in properties) {
      final wrapperClass = property.metadata.attachedWrapperClass;
      if (wrapperClass == null || wrapperClass.isEmpty) {
        throw ArgumentError(
          _messageWithLocation(
            'Attached property ${property.owner.tagName}.${property.metadata.name} is missing a wrapper class.',
            property.location,
          ),
        );
      }
      final existing = groups.putIfAbsent(wrapperClass, () {
        order.add(wrapperClass);
        return <RuntimeAttachedProperty>[];
      });
      existing.add(property);
    }
    var wrapped = child;
    for (final wrapperClass in order.reversed) {
      final builder = attachedPropertyBuilders[wrapperClass];
      if (builder == null) {
        final sourceProperty = groups[wrapperClass]!.first;
        throw StateError(
          _messageWithLocation(
            'No attached property builder registered for wrapper "$wrapperClass".',
            sourceProperty.location,
          ),
        );
      }
      final resolved = <RuntimeResolvedAttachedProperty>[];
      for (final property in groups[wrapperClass]!) {
        final value = property.value == null
            ? null
            : resolveValue<Object?>(property.value!, context);
        final builtChildren = property.children.isEmpty
            ? const <Widget>[]
            : property.children
                .map(
                  (childElement) => build(
                    childElement,
                    context.buildContext,
                    context.vm,
                    context.adapter,
                    scope: context.scope,
                    inheritedResources: context.localResources,
                  ),
                )
                .toList(growable: false);
        resolved.add(
          RuntimeResolvedAttachedProperty(
            property: property,
            value: value,
            children: builtChildren,
          ),
        );
      }
      wrapped = builder(context, wrapped, resolved);
    }
    return wrapped;
  }

  Widget _wrapWithElementRegistration(
    _RuntimeBuildContext<TVm> context,
    Widget child,
  ) {
    final directive = context.element.directives.firstWhereOrNull(
      (entry) => entry.name == 'Name',
    );
    final name = directive?.value.trim();
    if (name == null || name.isEmpty) {
      return child;
    }
    return XamlNamedElement(
      name: name,
      child: child,
    );
  }

  Widget? _buildDirectiveChild(
    _RuntimeBuildContext<TVm> context,
    RuntimeXamlElement? element,
  ) {
    if (element == null) {
      return null;
    }
    return build(
      element,
      context.buildContext,
      context.vm,
      context.adapter,
      scope: context.scope,
      inheritedResources: context.localResources,
    );
  }

  T? resolveValue<T>(
    RuntimePropertyValue value,
    _RuntimeBuildContext<TVm> context,
  ) {
    if (value is RuntimeBindingValue) {
      final scoped = context.scope?.resolveBinding<T>(value.binding.path);
      if (scoped != null) {
        return scoped;
      }
      return xamlBind<T?>(
        context.buildContext,
        context.vm,
        _bindingRequestFromExpression(value.binding),
      ) as T?;
    }
    if (value is RuntimeResourceValue) {
      if (context.hasLocalResource(value.key)) {
        return context.localResourceValue(value.key) as T?;
      }
      return xamlResource<T>(
        context.buildContext,
        value.key,
        dynamic: value.isDynamic,
      );
    }
    if (value is RuntimeWireValue) {
      final command = xamlCommand(
        context.buildContext,
        context.vm,
        value.methodName,
      );
      final parameter =
          value.arguments.isEmpty ? null : List<Object?>.from(value.arguments);
      return command.asCallback(parameter) as T?;
    }
    if (value is RuntimeLiteralValue) {
      return value.value as T?;
    }
    if (value is RuntimeTemplateValue) {
      final builder = _createTemplateBuilder(value, context);
      switch (value.kind) {
        case RuntimeTemplateKind.templateBuilder:
          return builder as T?;
        case RuntimeTemplateKind.dataTemplate:
          return XamlDataTemplate<dynamic>(builder) as T?;
      }
    }
    return null;
  }

  XamlTemplateBuilder<dynamic> _createTemplateBuilder(
    RuntimeTemplateValue value,
    _RuntimeBuildContext<TVm> context,
  ) {
    final effectiveItemAlias =
        value.itemAlias == null || value.itemAlias!.isEmpty
            ? 'item'
            : value.itemAlias!;
    final effectiveIndexAlias =
        value.indexAlias == null || value.indexAlias!.isEmpty
            ? 'index'
            : value.indexAlias!;
    return (buildContext, item, index) {
      final templateScope = _TemplateScope(
        itemAlias: effectiveItemAlias,
        item: item,
        indexAlias: effectiveIndexAlias,
        index: index,
      );
      return build(
        value.template,
        buildContext,
        context.vm,
        context.adapter,
        scope: templateScope,
        inheritedResources: context.localResources,
      );
    };
  }
}

abstract class RuntimeBuildContext {
  Widget? child(String propertyName);

  Widget requireChild(String propertyName);

  List<Widget> children(String propertyName);

  T? value<T>(String propertyName);

  T requireValue<T>(String propertyName);
}

class _ResourceBuildState<TVm extends Object> {
  _ResourceBuildState({
    required this.context,
    this.dictionary,
  });

  final _RuntimeBuildContext<TVm> context;
  final ResourceDictionary? dictionary;
}

class _RuntimeBuildContext<TVm extends Object> implements RuntimeBuildContext {
  _RuntimeBuildContext({
    required this.element,
    required this.vm,
    required this.adapter,
    required this.factory,
    required this.buildContext,
    this.scope,
    Map<String, dynamic>? visualStateOverrides,
    Map<String, Object?>? localResources,
  })  : _visualStateOverrides = visualStateOverrides,
        _localResources = localResources;

  final RuntimeXamlElement element;
  final TVm vm;
  final BindingAdapter<TVm> adapter;
  final RuntimeWidgetFactory<TVm> factory;
  final BuildContext buildContext;
  final _TemplateScope? scope;
  final Map<String, dynamic>? _visualStateOverrides;
  final Map<String, Object?>? _localResources;

  _RuntimeBuildContext<TVm> withVisualStateOverrides(
    Map<String, dynamic> overrides,
  ) {
    return _RuntimeBuildContext<TVm>(
      element: element,
      vm: vm,
      adapter: adapter,
      factory: factory,
      buildContext: buildContext,
      scope: scope,
      visualStateOverrides: overrides,
      localResources: _localResources,
    );
  }

  _RuntimeBuildContext<TVm> withLocalResources(
    Map<String, Object?> resources,
  ) {
    return _RuntimeBuildContext<TVm>(
      element: element,
      vm: vm,
      adapter: adapter,
      factory: factory,
      buildContext: buildContext,
      scope: scope,
      visualStateOverrides: _visualStateOverrides,
      localResources: resources,
    );
  }

  Map<String, Object?>? get localResources => _localResources;

  bool hasLocalResource(String key) =>
      _localResources != null && _localResources!.containsKey(key);

  Object? localResourceValue(String key) => _localResources![key];

  @override
  Widget? child(String propertyName) {
    final elements = _childElements(propertyName);
    if (elements.isEmpty) {
      if (_shouldInjectDirectiveChild(propertyName)) {
        final directiveWidgets = factory._buildDirectiveWidgets(this);
        if (directiveWidgets.isEmpty) {
          return null;
        }
        if (directiveWidgets.length > 1) {
          throw StateError(
            _messageWithLocation(
              'Default child property "$propertyName" cannot host multiple directive widgets on ${element.metadata.tagName}.',
              element.location,
            ),
          );
        }
        return directiveWidgets.first;
      }
    } else {
      return factory.build(
        elements.first,
        buildContext,
        vm,
        adapter,
        scope: scope,
        inheritedResources: _localResources,
      );
    }
    return null;
  }

  @override
  Widget requireChild(String propertyName) {
    final builtChild = child(propertyName);
    if (builtChild == null) {
      throw StateError(
        _messageWithLocation(
          'Child property "$propertyName" missing on ${element.metadata.tagName}.',
          element.location,
        ),
      );
    }
    return builtChild;
  }

  @override
  List<Widget> children(String propertyName) {
    final elements = _childElements(propertyName);
    final builtChildren = elements
        .map(
          (child) => factory.build(
            child,
            buildContext,
            vm,
            adapter,
            scope: scope,
            inheritedResources: _localResources,
          ),
        )
        .toList();
    if (_shouldInjectDirectiveList(propertyName)) {
      builtChildren.addAll(factory._buildDirectiveWidgets(this));
    }
    return builtChildren;
  }

  @override
  T? value<T>(String propertyName) {
    if (_visualStateOverrides != null &&
        _visualStateOverrides!.containsKey(propertyName)) {
      return _visualStateOverrides![propertyName] as T?;
    }
    final prop = _property(propertyName);
    if (prop == null) {
      return null;
    }
    return factory.resolveValue<T>(prop.value, this);
  }

  @override
  T requireValue<T>(String propertyName) {
    final result = value<T>(propertyName);
    if (result == null) {
      throw StateError(
        _messageWithLocation(
          'Property "$propertyName" missing on ${element.metadata.tagName}.',
          element.location,
        ),
      );
    }
    return result;
  }

  RuntimeXamlProperty? _property(String name) =>
      element.properties.firstWhereOrNull(
        (prop) => prop.metadata.name == name,
      );

  List<RuntimeXamlElement> _childElements(String propertyName) {
    final explicit = element.children
        .where((child) => child.propertyName == propertyName)
        .map((child) => child.element)
        .toList();
    if (explicit.isNotEmpty) {
      return explicit;
    }
    final propertyMetadata = element.metadata.properties[propertyName];
    if (propertyMetadata == null) {
      return const [];
    }
    final defaultChildren = element.children
        .where((child) => child.propertyName == null)
        .map((child) => child.element)
        .toList();
    if (propertyMetadata.isList) {
      return _isDefaultListProperty(propertyName) ? defaultChildren : const [];
    }
    if (propertyMetadata.isChildProperty) {
      if (_isDefaultChildProperty(propertyName) && defaultChildren.isNotEmpty) {
        return [defaultChildren.first];
      }
    }
    return const [];
  }

  bool _isDefaultListProperty(String propertyName) {
    final listProps = element.metadata.properties.values
        .where((prop) => prop.isList)
        .toList();
    if (listProps.length == 1) {
      return listProps.first.name == propertyName;
    }
    return false;
  }

  bool _isDefaultChildProperty(String propertyName) {
    final childProps = element.metadata.properties.values
        .where((prop) => prop.isChildProperty && !prop.isList)
        .toList();
    if (childProps.length == 1) {
      return childProps.first.name == propertyName;
    }
    return false;
  }

  bool _shouldInjectDirectiveList(String propertyName) {
    if (element.directiveChildren.isEmpty) {
      return false;
    }
    return _isDefaultListProperty(propertyName);
  }

  bool _shouldInjectDirectiveChild(String propertyName) {
    if (element.directiveChildren.isEmpty) {
      return false;
    }
    return _isDefaultChildProperty(propertyName);
  }
}

class _TemplateScope {
  const _TemplateScope({
    required this.itemAlias,
    required this.item,
    required this.indexAlias,
    required this.index,
  });

  final String itemAlias;
  final Object? item;
  final String indexAlias;
  final int index;

  T? resolveBinding<T>(String path) {
    if (path == itemAlias) {
      return item as T?;
    }
    if (path == indexAlias) {
      return index as T?;
    }
    return null;
  }
}

BindingRequest? _parseDirectiveBinding(String? raw) {
  if (raw == null) {
    return null;
  }
  final trimmed = raw.trim();
  if (!trimmed.startsWith('{') || !trimmed.endsWith('}')) {
    return null;
  }
  final inner = trimmed.substring(1, trimmed.length - 1).trim();
  final spaceIndex = inner.indexOf(' ');
  final keyword =
      (spaceIndex == -1 ? inner : inner.substring(0, spaceIndex)).trim();
  if (keyword.toLowerCase() != 'bind') {
    return null;
  }
  final argsString =
      spaceIndex == -1 ? '' : inner.substring(spaceIndex + 1).trim();
  final args = compiler.parseMarkupExtensionArgs(argsString);
  final modeValue = args['mode'];
  final sourceValue = args['source'];
  return BindingRequest(
    path: args['path'] ?? '',
    target: args['target'],
    converter: args['converter'],
    converterParameter: args['converterParameter'],
    mode: BindingMode.values.firstWhereOrNull(
          (mode) => mode.name.toLowerCase() == (modeValue ?? '').toLowerCase(),
        ) ??
        BindingMode.oneWay,
    source: _parseBindingSourceDescriptor(sourceValue),
  );
}

BindingRequest _bindingRequestFromExpression(
  compiler.BindingExpression expression,
) {
  return BindingRequest(
    path: expression.path,
    mode: _convertBindingMode(expression.mode),
    target: expression.target,
    converter: expression.converter,
    converterParameter: expression.converterParameter,
    source: _convertBindingSource(expression.source),
  );
}

BindingMode _convertBindingMode(compiler.BindingMode mode) {
  switch (mode) {
    case compiler.BindingMode.oneWay:
      return BindingMode.oneWay;
    case compiler.BindingMode.twoWay:
      return BindingMode.twoWay;
    case compiler.BindingMode.oneTime:
      return BindingMode.oneTime;
    case compiler.BindingMode.oneWayToSource:
      return BindingMode.oneWayToSource;
  }
}

BindingSourceDescriptor? _convertBindingSource(
  compiler.BindingSourceDescriptor? source,
) {
  if (source == null) {
    return null;
  }
  switch (source.type) {
    case compiler.BindingSourceType.viewModel:
      return const BindingSourceDescriptor.viewModel();
    case compiler.BindingSourceType.resource:
      return const BindingSourceDescriptor.resource();
    case compiler.BindingSourceType.element:
      final name = source.name;
      if (name == null || name.isEmpty) {
        return const BindingSourceDescriptor.viewModel();
      }
      return BindingSourceDescriptor.element(name);
    case compiler.BindingSourceType.template:
      final name = source.name;
      if (name == null || name.isEmpty) {
        return const BindingSourceDescriptor.viewModel();
      }
      return BindingSourceDescriptor.template(name);
  }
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
  final separatorIndex = normalized.indexOf('=') != -1
      ? normalized.indexOf('=')
      : normalized.indexOf(':');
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
