library xaml_runtime;

import 'dart:async';
import 'dart:collection';

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/widgets.dart';

typedef CommandAction = FutureOr<void> Function(dynamic parameter);

class Command extends ChangeNotifier {
  factory Command(
    FutureOr<void> Function() execute, {
    ValueListenable<bool>? canExecute,
  }) {
    return Command.parameterized((_) => execute(), canExecute: canExecute);
  }

  Command.parameterized(this._action, {ValueListenable<bool>? canExecute})
      : _canExecute = canExecute {
    _canExecute?.addListener(_handleCanExecuteChanged);
  }

  final CommandAction _action;
  final ValueListenable<bool>? _canExecute;

  ValueListenable<bool> get canExecuteListenable =>
      _canExecute ?? _kAlwaysEnabledListenable;

  bool get canExecute => canExecuteListenable.value;

  FutureOr<void>? execute([dynamic parameter]) {
    if (!canExecute) {
      return null;
    }
    return _action(parameter);
  }

  VoidCallback? asCallback([dynamic parameter]) {
    if (!canExecute) {
      return null;
    }
    return () {
      final result = _action(parameter);
      if (result is Future<void>) {
        unawaited(result);
      }
    };
  }

  void _handleCanExecuteChanged() {
    notifyListeners();
  }

  @override
  void dispose() {
    _canExecute?.removeListener(_handleCanExecuteChanged);
    super.dispose();
  }
}

typedef CommandWidgetBuilder = Widget Function(
  BuildContext context,
  bool canExecute,
  VoidCallback? invoke,
);

class CommandBuilder extends StatelessWidget {
  const CommandBuilder({
    super.key,
    required this.command,
    required this.builder,
    this.parameter,
  });

  final Command command;
  final CommandWidgetBuilder builder;
  final dynamic parameter;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: command.canExecuteListenable,
      builder: (context, enabled, _) {
        final callback = enabled ? command.asCallback(parameter) : null;
        return builder(context, enabled, callback);
      },
    );
  }
}

const ValueListenable<bool> _kAlwaysEnabledListenable =
    _AlwaysEnabledValueListenable();

class _AlwaysEnabledValueListenable implements ValueListenable<bool> {
  const _AlwaysEnabledValueListenable();

  @override
  bool get value => true;

  @override
  void addListener(VoidCallback listener) {}

  @override
  void removeListener(VoidCallback listener) {}
}

typedef VisualStateWidgetBuilder = Widget Function(
    BuildContext context, VisualStateValues values);

class VisualStateProperty {
  const VisualStateProperty({
    required this.name,
    required this.value,
    this.tweenFactory,
  });

  final String name;
  final Object? value;
  final Animatable<dynamic> Function(Object? begin, Object? end)? tweenFactory;

  Animatable<dynamic> tweenFrom(Object? begin) {
    final start = begin ?? value;
    final end = value;
    if (end == null) {
      return ConstantTween<Object?>(null);
    }
    if (start == null || start.runtimeType != end.runtimeType) {
      return ConstantTween<Object?>(end);
    }
    return tweenFactory?.call(start, end) ?? _defaultTween(start, end);
  }
}

class VisualState {
  const VisualState({
    required this.name,
    this.properties = const [],
    this.duration,
    this.curve = Curves.linear,
  });

  final String name;
  final List<VisualStateProperty> properties;
  final Duration? duration;
  final Curve curve;
}

class VisualStateValues {
  VisualStateValues(Map<String, dynamic> values)
      : _values = UnmodifiableMapView(values);

  final Map<String, dynamic> _values;

  T? get<T>(String name) => _values[name] as T?;

  Object? operator [](String name) => _values[name];

  Map<String, dynamic> toMap() => _values;
}

abstract class VisualStateTriggerBase {
  const VisualStateTriggerBase({required this.stateName});

  final String stateName;

  void addListener(VoidCallback listener);

  void removeListener(VoidCallback listener);

  bool evaluate();
}

class VisualStateTrigger<T> extends VisualStateTriggerBase {
  const VisualStateTrigger({
    required super.stateName,
    required this.listenable,
    this.predicate,
    this.equals,
  });

  final ValueListenable<T> listenable;
  final bool Function(T value)? predicate;
  final T? equals;

  @override
  void addListener(VoidCallback listener) => listenable.addListener(listener);

  @override
  void removeListener(VoidCallback listener) =>
      listenable.removeListener(listener);

  @override
  bool evaluate() {
    final value = listenable.value;
    if (predicate != null) {
      return predicate!(value);
    }
    if (equals != null) {
      return value == equals;
    }
    if (value is bool) {
      return value;
    }
    return value != null;
  }
}

class VisualStateBuilder extends StatefulWidget {
  VisualStateBuilder({
    super.key,
    required this.states,
    required this.builder,
    this.stateListenable,
    this.triggers = const [],
    this.initialState,
    this.defaultDuration = const Duration(milliseconds: 200),
    this.defaultCurve = Curves.linear,
  }) : assert(
          states.isNotEmpty,
          'VisualStateBuilder requires at least one state.',
        );

  final List<VisualState> states;
  final VisualStateWidgetBuilder builder;
  final ValueListenable<String?>? stateListenable;
  final List<VisualStateTriggerBase> triggers;
  final String? initialState;
  final Duration defaultDuration;
  final Curve defaultCurve;

  @override
  State<VisualStateBuilder> createState() => _VisualStateBuilderState();
}

class _VisualStateBuilderState extends State<VisualStateBuilder>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  Animation<double>? _animation;
  Map<String, VisualState> _states = {};
  final Map<String, Animatable<dynamic>> _activeTweens = {};
  final Map<String, dynamic> _currentValues = {};
  late final VisualStateValues _valuesView = VisualStateValues(_currentValues);
  String? _currentState;
  bool _mountedInitialState = false;

  @override
  void initState() {
    super.initState();
    _states = {for (final state in widget.states) state.name: state};
    _controller =
        AnimationController(vsync: this, duration: widget.defaultDuration)
          ..addListener(_handleTick)
          ..addStatusListener(_handleStatus);
    _animation = CurvedAnimation(
      parent: _controller,
      curve: widget.defaultCurve,
    );
    _registerListeners();
    final initialName = _resolveDesiredStateName();
    final initialState = _states[initialName] ?? widget.states.first;
    _applyState(initialState, animate: false);
    _mountedInitialState = true;
  }

  @override
  void didUpdateWidget(covariant VisualStateBuilder oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!listEquals(oldWidget.states, widget.states)) {
      _states = {for (final state in widget.states) state.name: state};
      if (!_states.containsKey(_currentState)) {
        final fallback = _resolveDesiredStateName();
        final resolved = _states[fallback];
        if (resolved != null) {
          _applyState(resolved, animate: false);
        }
      }
    }
    if (oldWidget.stateListenable != widget.stateListenable) {
      oldWidget.stateListenable?.removeListener(_handleExternalStateChange);
      widget.stateListenable?.addListener(_handleExternalStateChange);
    }
    if (!identical(oldWidget.triggers, widget.triggers)) {
      for (final trigger in oldWidget.triggers) {
        trigger.removeListener(_handleExternalStateChange);
      }
      for (final trigger in widget.triggers) {
        trigger.addListener(_handleExternalStateChange);
      }
    }
  }

  @override
  void dispose() {
    widget.stateListenable?.removeListener(_handleExternalStateChange);
    for (final trigger in widget.triggers) {
      trigger.removeListener(_handleExternalStateChange);
    }
    _controller
      ..removeListener(_handleTick)
      ..removeStatusListener(_handleStatus)
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return widget.builder(context, _valuesView);
  }

  void _registerListeners() {
    widget.stateListenable?.addListener(_handleExternalStateChange);
    for (final trigger in widget.triggers) {
      trigger.addListener(_handleExternalStateChange);
    }
  }

  void _handleExternalStateChange() {
    final target = _resolveDesiredStateName();
    if (target == null || target == _currentState) {
      return;
    }
    final state = _states[target];
    if (state != null) {
      _applyState(state, animate: _mountedInitialState);
    }
  }

  void _applyState(VisualState state, {required bool animate}) {
    if (!animate || state.properties.isEmpty) {
      _setValues(state);
      setState(() {
        _currentState = state.name;
      });
      return;
    }
    _controller.duration = state.duration ?? widget.defaultDuration;
    _animation = CurvedAnimation(parent: _controller, curve: state.curve);
    _activeTweens
      ..clear()
      ..addEntries(
        state.properties.map(
          (prop) =>
              MapEntry(prop.name, prop.tweenFrom(_currentValues[prop.name])),
        ),
      );
    if (_activeTweens.isEmpty) {
      _setValues(state);
      setState(() {
        _currentState = state.name;
      });
      return;
    }
    _controller.forward(from: 0);
    setState(() {
      _currentState = state.name;
    });
  }

  void _setValues(VisualState state) {
    for (final prop in state.properties) {
      _currentValues[prop.name] = prop.value;
    }
  }

  void _handleTick() {
    if (_animation == null || _activeTweens.isEmpty) {
      return;
    }
    final animation = _animation!;
    setState(() {
      _activeTweens.forEach((name, tween) {
        _currentValues[name] = tween.evaluate(animation);
      });
    });
  }

  void _handleStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed ||
        status == AnimationStatus.dismissed) {
      final current = _currentState;
      if (current != null) {
        final state = _states[current];
        if (state != null) {
          _setValues(state);
        }
      }
      _activeTweens.clear();
    }
  }

  String? _resolveDesiredStateName() {
    final fromListenable = widget.stateListenable?.value;
    if (fromListenable != null && _states.containsKey(fromListenable)) {
      return fromListenable;
    }
    for (final trigger in widget.triggers) {
      if (trigger.evaluate() && _states.containsKey(trigger.stateName)) {
        return trigger.stateName;
      }
    }
    if (widget.initialState != null &&
        _states.containsKey(widget.initialState)) {
      return widget.initialState;
    }
    if (widget.states.isNotEmpty) {
      return widget.states.first.name;
    }
    return null;
  }
}

enum BindingMode { oneWay, twoWay, oneTime, oneWayToSource }

enum BindingSourceType { viewModel, resource, element, template }

class BindingSourceDescriptor {
  const BindingSourceDescriptor._({
    required this.type,
    this.name,
  });

  const BindingSourceDescriptor.viewModel()
      : this._(type: BindingSourceType.viewModel);

  const BindingSourceDescriptor.resource()
      : this._(type: BindingSourceType.resource);

  const BindingSourceDescriptor.element(String name)
      : this._(type: BindingSourceType.element, name: name);

  const BindingSourceDescriptor.template(String name)
      : this._(type: BindingSourceType.template, name: name);

  final BindingSourceType type;
  final String? name;
}

typedef BindingConverter<T> = T Function(
  BuildContext context,
  Object? value,
  Object? parameter,
);

class BindingRequest {
  const BindingRequest({
    required this.path,
    this.mode = BindingMode.oneWay,
    this.target,
    this.source,
    this.converter,
    this.converterParameter,
  });

  final String path;
  final BindingMode mode;
  final String? target;
  final BindingSourceDescriptor? source;
  final String? converter;
  final String? converterParameter;
}

class BindingAdapterHandshake<TVm> {
  const BindingAdapterHandshake({
    required this.dataType,
    required this.signature,
  });

  final String dataType;
  final String signature;
}

class BindingRuntimeException implements Exception {
  BindingRuntimeException(this.message);

  final String message;

  @override
  String toString() => 'BindingRuntimeException($message)';
}

abstract class BindingProvider {
  T getBinding<T>(String path);
}

abstract class BindingAdapter<TVm> {
  const BindingAdapter();

  /// Optional listenable to trigger rebuilds when [vm] changes.
  Listenable? listenable(TVm vm) => vm is Listenable ? vm : null;

  BindingAdapterHandshake<TVm>? get runtimeHandshake => null;

  ValueListenable<T>? bindingListenable<T>(TVm vm, String path) => null;

  T? getValue<T>(TVm vm, String path) {
    throw BindingRuntimeException('No getter for "$path".');
  }

  void setValue<T>(TVm vm, String path, T value) {}

  BindingConverter<T>? converter<T>(TVm vm, String name) => null;

  Command? command(TVm vm, String name) => null;
}

class BindingProviderAdapter<TVm extends BindingProvider>
    extends BindingAdapter<TVm> {
  const BindingProviderAdapter();

  @override
  T? getValue<T>(TVm vm, String path) => vm.getBinding<T>(path);
}

class BindingScope<TVm> extends StatefulWidget {
  const BindingScope({
    super.key,
    required this.vm,
    required this.adapter,
    required this.child,
  });

  final TVm vm;
  final BindingAdapter<TVm> adapter;
  final Widget child;

  @override
  State<BindingScope<TVm>> createState() => _BindingScopeState<TVm>();
}

class _BindingScopeState<TVm> extends State<BindingScope<TVm>> {
  Listenable? _listenable;
  final Map<String, _BindingSubscription> _bindingSubscriptions = {};
  final Map<String, BindingSourceEntry> _elementBindings = {};
  BindingSourceEntry? Function(String name)? _parentElementLookup;
  int _version = 0;

  @override
  void initState() {
    super.initState();
    _bindListener();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _parentElementLookup =
        _InheritedVm.of(context, listen: false)?.elementLookup;
  }

  @override
  void didUpdateWidget(covariant BindingScope<TVm> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.vm != widget.vm) {
      _unbindListener();
      _disposeBindingSubscriptions();
      _bindListener();
    }
  }

  void _bindListener() {
    _listenable = widget.adapter.listenable(widget.vm);
    _listenable?.addListener(_handleChange);
  }

  void _unbindListener() {
    _listenable?.removeListener(_handleChange);
    _listenable = null;
  }

  void _handleChange() {
    if (mounted) {
      setState(() {
        _version++;
      });
    }
  }

  void _handleBindingChange() {
    if (!mounted) {
      return;
    }
    setState(() {
      _version++;
    });
  }

  void _registerBinding(String path, ValueListenable<dynamic>? listenable) {
    final normalized = path.trim();
    final existing = _bindingSubscriptions[normalized];
    if (listenable == null) {
      existing?.dispose();
      _bindingSubscriptions.remove(normalized);
      return;
    }
    if (existing?.listenable == listenable) {
      return;
    }
    existing?.dispose();
    final subscription = _BindingSubscription(
      listenable: listenable,
      listener: _handleBindingChange,
    );
    _bindingSubscriptions[normalized] = subscription..listen();
  }

  void _disposeBindingSubscriptions() {
    for (final subscription in _bindingSubscriptions.values) {
      subscription.dispose();
    }
    _bindingSubscriptions.clear();
  }

  void _registerElementBinding(String name, BindingSourceEntry entry) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      return;
    }
    _elementBindings[trimmed] = entry;
  }

  void _unregisterElementBinding(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      return;
    }
    _elementBindings.remove(trimmed);
  }

  BindingSourceEntry? _elementBinding(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      return null;
    }
    return _elementBindings[trimmed] ?? _parentElementLookup?.call(trimmed);
  }

  @override
  void dispose() {
    _unbindListener();
    _disposeBindingSubscriptions();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return _InheritedVm(
      vm: widget.vm,
      adapter: widget.adapter,
      version: _version,
      registerBinding: _registerBinding,
      registerElement: _registerElementBinding,
      unregisterElement: _unregisterElementBinding,
      elementLookup: _elementBinding,
      child: widget.child,
    );
  }
}

class _BindingSubscription {
  _BindingSubscription({
    required this.listenable,
    required this.listener,
  });

  final ValueListenable<dynamic> listenable;
  final VoidCallback listener;

  void listen() => listenable.addListener(listener);

  void dispose() => listenable.removeListener(listener);
}

class _InheritedVm extends InheritedWidget {
  const _InheritedVm({
    required this.vm,
    required this.adapter,
    required this.version,
    required this.registerBinding,
    required this.registerElement,
    required this.unregisterElement,
    required this.elementLookup,
    required super.child,
  });

  final dynamic vm;
  final BindingAdapter<dynamic> adapter;
  final int version;
  final void Function(String path, ValueListenable<dynamic>? listenable)
      registerBinding;
  final void Function(String name, BindingSourceEntry entry) registerElement;
  final void Function(String name) unregisterElement;
  final BindingSourceEntry? Function(String name) elementLookup;

  static _InheritedVm? of(
    BuildContext context, {
    bool listen = true,
  }) {
    if (listen) {
      return context.dependOnInheritedWidgetOfExactType<_InheritedVm>();
    }
    return context.getInheritedWidgetOfExactType<_InheritedVm>();
  }

  @override
  bool updateShouldNotify(_InheritedVm oldWidget) =>
      vm != oldWidget.vm || version != oldWidget.version;
}

class BindingSourceEntry {
  const BindingSourceEntry({this.value, this.proxy});

  final Object? value;
  final _BindingSourceProxy? proxy;
}

abstract class _BindingSourceProxy {
  ValueListenable<Object?>? bindingListenable(String path);
  Object? getValue(String path);
}

class _AdapterBindingSourceProxy<TVm> implements _BindingSourceProxy {
  _AdapterBindingSourceProxy(this.adapter, this.vm);

  final BindingAdapter<TVm> adapter;
  final TVm vm;

  @override
  ValueListenable<Object?>? bindingListenable(String path) {
    return adapter.bindingListenable<Object?>(vm, path);
  }

  @override
  Object? getValue(String path) => adapter.getValue<Object?>(vm, path);
}

class TemplateScope extends StatelessWidget {
  const TemplateScope({super.key, required this.bindings, required this.child});

  final Map<String, BindingSourceEntry> bindings;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final parent = _InheritedTemplateScope.of(context, listen: false);
    return _InheritedTemplateScope(
      bindings: bindings,
      parent: parent,
      child: child,
    );
  }
}

class _InheritedTemplateScope extends InheritedWidget {
  const _InheritedTemplateScope({
    required this.bindings,
    required this.parent,
    required super.child,
  });

  final Map<String, BindingSourceEntry> bindings;
  final _InheritedTemplateScope? parent;

  static _InheritedTemplateScope? of(
    BuildContext context, {
    bool listen = true,
  }) {
    if (listen) {
      return context
          .dependOnInheritedWidgetOfExactType<_InheritedTemplateScope>();
    }
    return context.getInheritedWidgetOfExactType<_InheritedTemplateScope>();
  }

  BindingSourceEntry? resolve(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      return null;
    }
    return bindings[trimmed] ?? parent?.resolve(trimmed);
  }

  @override
  bool updateShouldNotify(_InheritedTemplateScope oldWidget) =>
      bindings != oldWidget.bindings || parent != oldWidget.parent;
}

void xamlRegisterElement<TVm>(
  BuildContext context,
  String name, {
  TVm? vm,
  BindingAdapter<TVm>? adapter,
  Object? value,
}) {
  final inherited = _InheritedVm.of(context, listen: false);
  if (inherited == null) {
    throw BindingRuntimeException(
      'BindingScope required to register element "$name".',
    );
  }
  final trimmed = name.trim();
  if (trimmed.isEmpty) {
    throw BindingRuntimeException('Element name must not be empty.');
  }
  _BindingSourceProxy? proxy;
  Object? storedValue = value ?? vm;
  if (vm != null && adapter != null) {
    proxy = _AdapterBindingSourceProxy<TVm>(adapter, vm);
    storedValue ??= vm;
  }
  inherited.registerElement(
    trimmed,
    BindingSourceEntry(value: storedValue, proxy: proxy),
  );
}

void xamlUnregisterElement(BuildContext context, String name) {
  final inherited = _InheritedVm.of(context, listen: false);
  if (inherited == null) {
    return;
  }
  final trimmed = name.trim();
  if (trimmed.isEmpty) {
    return;
  }
  inherited.unregisterElement(trimmed);
}

/// Wraps widgets tagged with `x:Name` to automatically register and unregister
/// them with the nearest [BindingScope] so `{bind source=element ...}` works.
class XamlNamedElement extends StatefulWidget {
  const XamlNamedElement({
    super.key,
    required this.name,
    required this.child,
    this.value,
  });

  final String name;
  final Widget child;
  final Object? value;

  @override
  State<XamlNamedElement> createState() => _XamlNamedElementState();
}

class _XamlNamedElementState extends State<XamlNamedElement> {
  _InheritedVm? _scope;
  bool _isRegistered = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final newScope = _InheritedVm.of(context, listen: false);
    if (!identical(newScope, _scope)) {
      _unregister();
      _scope = newScope;
      if (_scope == null) {
        throw BindingRuntimeException(
          'BindingScope required to register element "${widget.name}".',
        );
      }
    }
    if (!_isRegistered) {
      _register();
    }
  }

  @override
  void didUpdateWidget(covariant XamlNamedElement oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.name != widget.name) {
      _unregister(oldWidget.name);
    }
    _register();
  }

  @override
  void dispose() {
    _unregister();
    super.dispose();
  }

  void _register() {
    final scope = _scope;
    if (scope == null) {
      throw BindingRuntimeException(
        'BindingScope required to register element "${widget.name}".',
      );
    }
    final trimmed = widget.name.trim();
    if (trimmed.isEmpty) {
      throw BindingRuntimeException('Element name must not be empty.');
    }
    scope.registerElement(
      trimmed,
      BindingSourceEntry(
        value: widget.value ?? widget.child,
      ),
    );
    _isRegistered = true;
  }

  void _unregister([String? rawName]) {
    final scope = _scope;
    if (scope == null) {
      _isRegistered = false;
      return;
    }
    final trimmed = (rawName ?? widget.name).trim();
    if (trimmed.isEmpty) {
      _isRegistered = false;
      return;
    }
    scope.unregisterElement(trimmed);
    _isRegistered = false;
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Allows custom resource containers (such as ThemeExtensions) to resolve
/// nested keys without reflection.
abstract class ResourceValueProvider {
  Object? resolveResource(String key);
}

class ResourceDictionary extends ChangeNotifier {
  final Map<String, Object?> _values = {};
  ResourceDictionary? _parent;
  VoidCallback? _parentListener;

  void attachParent(ResourceDictionary? parent) {
    if (identical(_parent, parent)) {
      return;
    }
    _detachParent();
    _parent = parent;
    if (_parent != null) {
      _parentListener = () => notifyListeners();
      _parent!.addListener(_parentListener!);
    }
    notifyListeners();
  }

  void _detachParent() {
    if (_parent != null && _parentListener != null) {
      _parent!.removeListener(_parentListener!);
    }
    _parent = null;
    _parentListener = null;
  }

  @override
  void dispose() {
    _detachParent();
    super.dispose();
  }

  void set(String key, Object? value) {
    _values[key] = value;
    notifyListeners();
  }

  T? get<T>(String key) {
    if (_values.containsKey(key)) {
      return _values[key] as T?;
    }
    return _parent?.get<T>(key);
  }
}

class ResourceScope extends StatefulWidget {
  const ResourceScope({
    super.key,
    required this.dictionary,
    required this.child,
  });

  final ResourceDictionary dictionary;
  final Widget child;

  @override
  State<ResourceScope> createState() => _ResourceScopeState();
}

class _ResourceScopeState extends State<ResourceScope> {
  int _version = 0;

  @override
  void initState() {
    super.initState();
    widget.dictionary.addListener(_handleChange);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _updateParentDictionary();
  }

  @override
  void didUpdateWidget(ResourceScope oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.dictionary != widget.dictionary) {
      oldWidget.dictionary
        ..removeListener(_handleChange)
        ..attachParent(null);
      widget.dictionary.addListener(_handleChange);
      _updateParentDictionary();
    }
  }

  void _updateParentDictionary() {
    final parent = _InheritedResources.of(context);
    widget.dictionary.attachParent(parent);
  }

  void _handleChange() {
    if (!mounted) {
      return;
    }
    setState(() {
      _version++;
    });
  }

  @override
  void dispose() {
    widget.dictionary
      ..removeListener(_handleChange)
      ..attachParent(null);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return _InheritedResources(
      dictionary: widget.dictionary,
      version: _version,
      child: widget.child,
    );
  }
}

class _InheritedResources extends InheritedWidget {
  const _InheritedResources({
    required this.dictionary,
    required this.version,
    required super.child,
  });

  final ResourceDictionary dictionary;
  final int version;

  static ResourceDictionary? of(
    BuildContext context, {
    bool listen = true,
  }) {
    final inherited = listen
        ? context.dependOnInheritedWidgetOfExactType<_InheritedResources>()
        : context.getInheritedWidgetOfExactType<_InheritedResources>();
    return inherited?.dictionary;
  }

  @override
  bool updateShouldNotify(_InheritedResources oldWidget) =>
      dictionary != oldWidget.dictionary || version != oldWidget.version;
}

typedef XamlTemplateBuilder<T> = Widget Function(
    BuildContext context, T item, int index);

class XamlIf extends StatelessWidget {
  const XamlIf({super.key, required this.test, this.child, this.elseChild});

  final bool test;
  final Widget? child;
  final Widget? elseChild;

  @override
  Widget build(BuildContext context) {
    if (test) {
      return child ?? const SizedBox.shrink();
    }
    return elseChild ?? const SizedBox.shrink();
  }
}

class XamlDataTemplate<T> {
  const XamlDataTemplate(this.builder);

  final XamlTemplateBuilder<T> builder;

  Widget build(BuildContext context, T item, int index) {
    return builder(context, item, index);
  }
}

class XamlFor<T> extends StatefulWidget {
  const XamlFor({
    super.key,
    required this.items,
    required this.builder,
    this.axis = Axis.vertical,
    this.cacheItems = false,
    this.cacheKey,
  });

  final Iterable<T> items;
  final XamlTemplateBuilder<T> builder;
  final Axis axis;
  final bool cacheItems;
  final Object? Function(T item, int index)? cacheKey;

  @override
  State<XamlFor<T>> createState() => _XamlForState<T>();
}

class _XamlForState<T> extends State<XamlFor<T>> {
  final Map<Object?, Widget> _cache = {};

  @override
  void didUpdateWidget(covariant XamlFor<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.cacheItems || oldWidget.builder != widget.builder) {
      _cache.clear();
    }
  }

  @override
  Widget build(BuildContext context) {
    final children = <Widget>[];
    var index = 0;
    for (final item in widget.items) {
      final key = widget.cacheKey?.call(item, index) ?? index;
      Widget child;
      if (widget.cacheItems && _cache.containsKey(key)) {
        child = _cache[key]!;
      } else {
        child = widget.builder(context, item, index);
        if (widget.cacheItems) {
          _cache[key] = child;
        }
      }
      children.add(child);
      index++;
    }
    if (widget.axis == Axis.horizontal) {
      return Row(children: children);
    }
    return Column(children: children);
  }
}

class XamlItemsControl<T> extends StatelessWidget {
  const XamlItemsControl({
    super.key,
    required this.items,
    required this.itemTemplate,
    this.scrollable = false,
    this.axis = Axis.vertical,
  });

  final Iterable<T> items;
  final XamlDataTemplate<T> itemTemplate;
  final bool scrollable;
  final Axis axis;

  @override
  Widget build(BuildContext context) {
    final length = items.length;
    if (scrollable) {
      return ListView.builder(
        scrollDirection: axis,
        itemCount: length,
        itemBuilder: (context, index) =>
            itemTemplate.build(context, items.elementAt(index), index),
      );
    }
    final generated = List.generate(
      length,
      (index) => itemTemplate.build(context, items.elementAt(index), index),
    );
    if (axis == Axis.horizontal) {
      return Row(children: generated);
    }
    return Column(children: generated);
  }
}

T xamlResource<T>(BuildContext context, String key, {bool dynamic = false}) {
  final normalizedKey = key.trim();
  if (normalizedKey.isEmpty) {
    throw BindingRuntimeException('Resource key must not be empty.');
  }
  final dictionary = _InheritedResources.of(context, listen: dynamic);
  final value = dictionary?.get<T>(normalizedKey);
  if (value != null) {
    return value;
  }
  final themeValue = _resolveThemeResource<T>(context, normalizedKey);
  if (themeValue != null) {
    return themeValue;
  }
  throw BindingRuntimeException('Resource "$normalizedKey" not found.');
}

T? _resolveThemeResource<T>(BuildContext context, String key) {
  final theme = Theme.of(context);
  final segments = key.split('.');
  final resolved = _resolveThemeSegments(theme, segments);
  if (resolved is T) {
    return resolved;
  }
  return null;
}

Object? _resolveThemeSegments(ThemeData theme, List<String> segments) {
  if (segments.isEmpty) {
    return theme;
  }
  Object? current;
  var index = 0;
  final first = segments.first.trim();

  current = _resolveThemeRoot(theme, first);
  if (current != null) {
    index = 1;
  } else {
    current = _themeDataProperty(theme, first);
    if (current != null) {
      index = 1;
    } else {
      current = _themeExtensionByName(theme.extensions?.values, first);
      if (current != null) {
        index = 1;
      }
    }
  }

  if (current == null) {
    return null;
  }

  for (; index < segments.length; index++) {
    final segment = segments[index].trim();
    if (segment.isEmpty) {
      continue;
    }
    if (current is ThemeExtension<dynamic>) {
      final remainder = segments.sublist(index).join('.');
      if (current is ResourceValueProvider) {
        final provider = current as ResourceValueProvider;
        return provider.resolveResource(remainder);
      }
      return null;
    }
    current = _readThemeProperty(current, segment);
    if (current == null) {
      return null;
    }
  }

  return current;
}

Object? _resolveThemeRoot(ThemeData theme, String segment) {
  if (_equalsIgnoreCase(segment, 'theme') ||
      _equalsIgnoreCase(segment, 'themedata')) {
    return theme;
  }
  if (_equalsIgnoreCase(segment, 'colorscheme')) {
    return theme.colorScheme;
  }
  if (_equalsIgnoreCase(segment, 'texttheme')) {
    return theme.textTheme;
  }
  if (_equalsIgnoreCase(segment, 'icontheme')) {
    return theme.iconTheme;
  }
  if (_equalsIgnoreCase(segment, 'extensions')) {
    return theme.extensions;
  }
  return null;
}

Object? _readThemeProperty(Object? source, String segment) {
  if (source is ThemeData) {
    return _themeDataProperty(source, segment);
  }
  if (source is ColorScheme) {
    return _colorSchemeProperty(source, segment);
  }
  if (source is TextTheme) {
    return _textThemeProperty(source, segment);
  }
  if (source is Map<Object, ThemeExtension<dynamic>>) {
    return _themeExtensionByName(source.values, segment);
  }
  if (source is ResourceValueProvider) {
    return source.resolveResource(segment);
  }
  return null;
}

Object? _themeDataProperty(ThemeData theme, String name) {
  final normalized = name.toLowerCase();
  switch (normalized) {
    case 'colorscheme':
      return theme.colorScheme;
    case 'texttheme':
      return theme.textTheme;
    case 'primarycolor':
      return theme.primaryColor;
    case 'primarycolordark':
      return theme.primaryColorDark;
    case 'primarycolorlight':
      return theme.primaryColorLight;
    case 'canvascolor':
      return theme.canvasColor;
    case 'cardcolor':
      return theme.cardColor;
    case 'focuscolor':
      return theme.focusColor;
    case 'hovercolor':
      return theme.hoverColor;
    case 'shadowcolor':
      return theme.shadowColor;
    case 'splashcolor':
      return theme.splashColor;
    case 'highlightcolor':
      return theme.highlightColor;
    case 'hintcolor':
      return theme.hintColor;
    case 'disabledcolor':
      return theme.disabledColor;
    case 'dividercolor':
      return theme.dividerColor;
    case 'indicatorcolor':
      return theme.indicatorColor;
    case 'backgroundcolor':
      return theme.colorScheme.background;
    case 'scaffoldbackgroundcolor':
      return theme.scaffoldBackgroundColor;
    case 'dialogbackgroundcolor':
      return theme.dialogBackgroundColor;
    case 'appbartheme':
      return theme.appBarTheme;
    case 'buttontheme':
      return theme.buttonTheme;
    case 'floatingactionbuttontheme':
      return theme.floatingActionButtonTheme;
    case 'elevatedbuttontheme':
      return theme.elevatedButtonTheme;
    case 'textbuttontheme':
      return theme.textButtonTheme;
    case 'outlinedbuttontheme':
      return theme.outlinedButtonTheme;
    case 'switchtheme':
      return theme.switchTheme;
    case 'checkboxtheme':
      return theme.checkboxTheme;
    case 'radiobuttontheme':
    case 'radiotheme':
      return theme.radioTheme;
    case 'iconbuttontheme':
      return theme.iconButtonTheme;
    case 'icontheme':
      return theme.iconTheme;
    case 'listtiletheme':
      return theme.listTileTheme;
    case 'tabbartheme':
      return theme.tabBarTheme;
    case 'snackbartheme':
      return theme.snackBarTheme;
    case 'tooltiptheme':
      return theme.tooltipTheme;
    case 'chiptheme':
      return theme.chipTheme;
    case 'typography':
      return theme.typography;
    case 'visualdensity':
      return theme.visualDensity;
    case 'brightness':
      return theme.brightness;
    case 'usematerial3':
      return theme.useMaterial3;
    case 'extensions':
      return theme.extensions;
  }
  return null;
}

Object? _colorSchemeProperty(ColorScheme scheme, String name) {
  final normalized = name.toLowerCase();
  switch (normalized) {
    case 'primary':
      return scheme.primary;
    case 'onprimary':
      return scheme.onPrimary;
    case 'primarycontainer':
      return scheme.primaryContainer;
    case 'onprimarycontainer':
      return scheme.onPrimaryContainer;
    case 'secondary':
      return scheme.secondary;
    case 'onsecondary':
      return scheme.onSecondary;
    case 'secondarycontainer':
      return scheme.secondaryContainer;
    case 'onsecondarycontainer':
      return scheme.onSecondaryContainer;
    case 'tertiary':
      return scheme.tertiary;
    case 'ontertiary':
      return scheme.onTertiary;
    case 'tertiarycontainer':
      return scheme.tertiaryContainer;
    case 'ontertiarycontainer':
      return scheme.onTertiaryContainer;
    case 'background':
      return scheme.background;
    case 'onbackground':
      return scheme.onBackground;
    case 'surface':
      return scheme.surface;
    case 'onsurface':
      return scheme.onSurface;
    case 'surfacevariant':
      return scheme.surfaceVariant;
    case 'onsurfacevariant':
      return scheme.onSurfaceVariant;
    case 'outline':
      return scheme.outline;
    case 'outlinevariant':
      return scheme.outlineVariant;
    case 'shadow':
      return scheme.shadow;
    case 'scrim':
      return scheme.scrim;
    case 'inverseprimary':
      return scheme.inversePrimary;
    case 'inversesurface':
      return scheme.inverseSurface;
    case 'oninversesurface':
      return scheme.onInverseSurface;
    case 'error':
      return scheme.error;
    case 'onerror':
      return scheme.onError;
    case 'errorcontainer':
      return scheme.errorContainer;
    case 'onerrorcontainer':
      return scheme.onErrorContainer;
  }
  return null;
}

Object? _textThemeProperty(TextTheme theme, String name) {
  final normalized = name.toLowerCase();
  switch (normalized) {
    case 'bodylarge':
      return theme.bodyLarge;
    case 'bodymedium':
      return theme.bodyMedium;
    case 'bodysmall':
      return theme.bodySmall;
    case 'displaylarge':
      return theme.displayLarge;
    case 'displaymedium':
      return theme.displayMedium;
    case 'displaysmall':
      return theme.displaySmall;
    case 'headlinelarge':
      return theme.headlineLarge;
    case 'headlinemedium':
      return theme.headlineMedium;
    case 'headlinesmall':
      return theme.headlineSmall;
    case 'titlelarge':
      return theme.titleLarge;
    case 'titlemedium':
      return theme.titleMedium;
    case 'titlesmall':
      return theme.titleSmall;
    case 'labellarge':
      return theme.labelLarge;
    case 'labelmedium':
      return theme.labelMedium;
    case 'labelsmall':
      return theme.labelSmall;
    case 'headline1':
      return theme.displayLarge;
    case 'headline2':
      return theme.displayMedium;
    case 'headline3':
      return theme.displaySmall;
    case 'headline4':
      return theme.headlineMedium;
    case 'headline5':
      return theme.headlineSmall;
    case 'headline6':
      return theme.titleLarge;
    case 'subtitle1':
      return theme.titleMedium;
    case 'subtitle2':
      return theme.titleSmall;
    case 'bodytext1':
      return theme.bodyLarge;
    case 'bodytext2':
      return theme.bodyMedium;
    case 'caption':
      return theme.bodySmall;
    case 'button':
      return theme.labelLarge;
    case 'overline':
      return theme.labelSmall;
  }
  return null;
}

ThemeExtension<dynamic>? _themeExtensionByName(
  Iterable<ThemeExtension<dynamic>>? extensions,
  String name,
) {
  if (extensions == null) {
    return null;
  }
  final target = _normalizeTypeName(name);
  for (final extension in extensions) {
    final runtimeName = _normalizeTypeName(extension.runtimeType.toString());
    if (_equalsIgnoreCase(runtimeName, target)) {
      return extension;
    }
  }
  return null;
}

bool _equalsIgnoreCase(String a, String b) {
  return a.toLowerCase() == b.toLowerCase();
}

String _normalizeTypeName(String input) {
  final trimmed = input.trim();
  final genericsIndex = trimmed.indexOf('<');
  final base =
      genericsIndex == -1 ? trimmed : trimmed.substring(0, genericsIndex);
  return base.replaceAll('?', '');
}

T xamlBind<T>(
  BuildContext context,
  dynamic vm,
  BindingRequest request,
) {
  final inherited = _InheritedVm.of(context);
  final bindingVm = inherited?.vm ?? vm;
  final adapter = inherited?.adapter;
  final source = _bindingSourceFrom(request.source);
  Object? value;
  ValueListenable<Object?>? bindingListenable;

  switch (source.type) {
    case BindingSourceType.resource:
      value = xamlResource<Object?>(
        context,
        request.path,
        dynamic: request.mode == BindingMode.twoWay ||
            request.mode == BindingMode.oneWayToSource,
      );
      break;
    case BindingSourceType.viewModel:
      if (bindingVm != null && adapter != null) {
        bindingListenable =
            adapter.bindingListenable<Object?>(bindingVm, request.path);
        if (bindingListenable != null) {
          inherited?.registerBinding(request.path, bindingListenable);
          if (bindingListenable is T) {
            value = bindingListenable;
          } else {
            value = bindingListenable.value;
          }
        } else {
          value = adapter.getValue<Object?>(bindingVm, request.path);
        }
      }
      if (value == null && bindingVm is BindingProvider) {
        value = bindingVm.getBinding<Object?>(request.path);
      }
      break;
    case BindingSourceType.template:
      final alias = source.identifier;
      if (alias == null || alias.isEmpty) {
        throw BindingRuntimeException(
          'Template binding requires an alias name.',
        );
      }
      final result = _resolveTemplateBinding(context, alias, request.path);
      bindingListenable = result.listenable;
      value = result.value;
      if (bindingListenable != null) {
        final key = _composeBindingKey('template', alias, request.path);
        inherited?.registerBinding(key, bindingListenable);
      }
      break;
    case BindingSourceType.element:
      final name = source.identifier;
      if (name == null || name.isEmpty) {
        throw BindingRuntimeException(
          'Element binding requires a target name.',
        );
      }
      final result = _resolveElementBinding(context, name, request.path);
      bindingListenable = result.listenable;
      value = result.value;
      if (bindingListenable != null) {
        final key = _composeBindingKey('element', name, request.path);
        inherited?.registerBinding(key, bindingListenable);
      }
      break;
  }
  if (value == null) {
    throw BindingRuntimeException(
      'Binding not implemented for path ${request.path}.',
    );
  }

  return _applyBindingConverter<T>(
    context,
    bindingVm,
    adapter,
    request,
    value,
  );
}

void xamlUpdateBinding(
  BuildContext context,
  dynamic vm,
  BindingRequest request,
  Object? value,
) {
  final source = _bindingSourceFrom(request.source);
  if (source.type != BindingSourceType.viewModel) {
    final description = request.source?.name ?? source.type.name;
    throw BindingRuntimeException(
      'Cannot update binding for non-ViewModel source $description.',
    );
  }
  final inherited = _InheritedVm.of(context, listen: false);
  final bindingVm = inherited?.vm ?? vm;
  final adapter = inherited?.adapter;
  if (bindingVm == null || adapter == null) {
    throw BindingRuntimeException(
      'BindingScope required to update path ${request.path}.',
    );
  }
  adapter.setValue<Object?>(bindingVm, request.path, value);
}

class _BindingSource {
  const _BindingSource._(this.type, {this.identifier});

  const _BindingSource.viewModel() : this._(BindingSourceType.viewModel);

  const _BindingSource.resource() : this._(BindingSourceType.resource);

  const _BindingSource.element(String name)
      : this._(BindingSourceType.element, identifier: name);

  const _BindingSource.template(String alias)
      : this._(BindingSourceType.template, identifier: alias);

  final BindingSourceType type;
  final String? identifier;
}

_BindingSource _bindingSourceFrom(BindingSourceDescriptor? source) {
  if (source == null) {
    return const _BindingSource.viewModel();
  }
  switch (source.type) {
    case BindingSourceType.viewModel:
      return const _BindingSource.viewModel();
    case BindingSourceType.resource:
      return const _BindingSource.resource();
    case BindingSourceType.element:
      final name = source.name?.trim();
      if (name == null || name.isEmpty) {
        return const _BindingSource.viewModel();
      }
      return _BindingSource.element(name);
    case BindingSourceType.template:
      final alias = source.name?.trim();
      if (alias == null || alias.isEmpty) {
        return const _BindingSource.viewModel();
      }
      return _BindingSource.template(alias);
  }
}

class _ResolvedBindingValue {
  const _ResolvedBindingValue({required this.value, this.listenable});

  final Object? value;
  final ValueListenable<Object?>? listenable;
}

_ResolvedBindingValue _resolveTemplateBinding(
  BuildContext context,
  String alias,
  String path,
) {
  final scope = _InheritedTemplateScope.of(context);
  final entry = scope?.resolve(alias);
  if (entry == null) {
    throw BindingRuntimeException(
      'Template binding "$alias" not found for path "$path".',
    );
  }
  return _evaluateSourceEntry(entry, path);
}

_ResolvedBindingValue _resolveElementBinding(
  BuildContext context,
  String name,
  String path,
) {
  final inherited = _InheritedVm.of(context);
  final entry = inherited?.elementLookup(name);
  if (entry == null) {
    throw BindingRuntimeException(
      'Element "$name" not found for path "$path".',
    );
  }
  return _evaluateSourceEntry(entry, path);
}

String _composeBindingKey(String scope, String identifier, String path) {
  final normalizedPath = path.trim();
  return '$scope::$identifier::$normalizedPath';
}

_ResolvedBindingValue _evaluateSourceEntry(
  BindingSourceEntry entry,
  String path,
) {
  if (entry.proxy != null) {
    final listenable = entry.proxy!.bindingListenable(path);
    if (listenable != null) {
      return _ResolvedBindingValue(
        value: listenable.value,
        listenable: listenable,
      );
    }
    final proxied = entry.proxy!.getValue(path);
    return _ResolvedBindingValue(value: proxied);
  }
  final value = entry.value;
  if (value is BindingProvider) {
    return _ResolvedBindingValue(value: value.getBinding<Object?>(path));
  }
  if (path.isEmpty || path == '.') {
    return _ResolvedBindingValue(value: value);
  }
  final resolved = _walkDynamicPath(value, path);
  return _ResolvedBindingValue(value: resolved);
}

Object? _walkDynamicPath(Object? source, String path) {
  var current = source;
  final segments = path.split('.');
  for (final rawSegment in segments) {
    final segment = rawSegment.trim();
    if (segment.isEmpty) {
      continue;
    }
    if (current == null) {
      return null;
    }
    if (segment == 'value' && current is ValueListenable) {
      current = current.value;
      continue;
    }
    if (current is Map<Object?, Object?>) {
      current = current[segment];
      continue;
    }
    final index = int.tryParse(segment);
    if (index != null && current is List<Object?>) {
      if (index < 0 || index >= current.length) {
        return null;
      }
      current = current[index];
      continue;
    }
    throw BindingRuntimeException(
      'Cannot resolve segment "$segment" on path "$path". '
      'Provide a BindingAdapter or BindingProvider for the binding source.',
    );
  }
  return current;
}

T _applyBindingConverter<T>(
  BuildContext context,
  dynamic vm,
  BindingAdapter<dynamic>? adapter,
  BindingRequest request,
  Object? value,
) {
  final converterName = request.converter;
  if (converterName == null || converterName.isEmpty) {
    return value as T;
  }
  BindingConverter<T>? converter;
  if (adapter != null && vm != null) {
    converter = adapter.converter<T>(vm, converterName);
  }
  converter ??= _resourceConverter<T>(context, converterName);
  if (converter == null) {
    throw BindingRuntimeException('Converter "$converterName" not found.');
  }
  return converter(context, value, request.converterParameter);
}

BindingConverter<T>? _resourceConverter<T>(
  BuildContext context,
  String key,
) {
  final dictionary = _InheritedResources.of(context);
  return dictionary?.get<BindingConverter<T>>(key);
}

Command xamlCommand(BuildContext context, dynamic vm, String path) {
  final inherited = _InheritedVm.of(context);
  final bindingVm = inherited?.vm ?? vm;
  final adapter = inherited?.adapter;
  if (bindingVm != null && adapter != null) {
    final command = adapter.command(bindingVm, path);
    if (command != null) {
      return command;
    }
    final value = adapter.getValue<Command?>(bindingVm, path);
    if (value != null) {
      return value;
    }
  }
  if (bindingVm is BindingProvider) {
    return bindingVm.getBinding<Command>(path);
  }
  throw UnimplementedError('Command not implemented for path $path');
}

typedef RoutedEventHandler = bool Function(RoutedEvent event);

class RoutedEvent extends Notification {
  RoutedEvent(this.name, {this.payload});

  final String name;
  final Object? payload;
  bool handled = false;
}

class RoutedEventListener extends StatelessWidget {
  const RoutedEventListener({
    super.key,
    this.eventName,
    required this.onEvent,
    required this.child,
  });

  final String? eventName;
  final RoutedEventHandler onEvent;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return NotificationListener<RoutedEvent>(
      onNotification: (event) {
        if (eventName != null && event.name != eventName) {
          return false;
        }
        final handled = onEvent(event);
        if (handled) {
          event.handled = true;
        }
        return handled;
      },
      child: child,
    );
  }
}

void raiseRoutedEvent(BuildContext context, String name, {Object? payload}) {
  RoutedEvent(name, payload: payload).dispatch(context);
}

Animatable<dynamic> _defaultTween(Object begin, Object end) {
  if (begin is double && end is double) {
    return Tween<double>(begin: begin, end: end);
  }
  if (begin is int && end is int) {
    return IntTween(begin: begin, end: end);
  }
  if (begin is Color && end is Color) {
    return ColorTween(begin: begin, end: end);
  }
  if (begin is Offset && end is Offset) {
    return _LerpAnimatable<Offset>(begin, end, Offset.lerp);
  }
  if (begin is Size && end is Size) {
    return _LerpAnimatable<Size>(begin, end, Size.lerp);
  }
  if (begin is Rect && end is Rect) {
    return RectTween(begin: begin, end: end);
  }
  if (begin is EdgeInsets && end is EdgeInsets) {
    return _LerpAnimatable<EdgeInsets>(begin, end, EdgeInsets.lerp);
  }
  if (begin is EdgeInsetsGeometry && end is EdgeInsetsGeometry) {
    return _LerpAnimatable<EdgeInsetsGeometry>(
      begin,
      end,
      EdgeInsetsGeometry.lerp,
    );
  }
  if (begin is BorderRadius && end is BorderRadius) {
    return BorderRadiusTween(begin: begin, end: end);
  }
  if (begin is BorderSide && end is BorderSide) {
    return _LerpAnimatable<BorderSide>(
      begin,
      end,
      (a, b, t) => BorderSide.lerp(a!, b!, t),
    );
  }
  if (begin is Border && end is Border) {
    return _LerpAnimatable<Border>(
      begin,
      end,
      (a, b, t) => Border.lerp(a, b, t),
    );
  }
  if (begin is AlignmentGeometry && end is AlignmentGeometry) {
    return AlignmentGeometryTween(begin: begin, end: end);
  }
  if (begin is Alignment && end is Alignment) {
    return AlignmentTween(begin: begin, end: end);
  }
  return ConstantTween<Object?>(end);
}

class _LerpAnimatable<T> extends Animatable<T> {
  _LerpAnimatable(this.begin, this.end, this.lerp);

  final T begin;
  final T end;
  final T? Function(T? a, T? b, double t) lerp;

  @override
  T transform(double t) => (lerp(begin, end, t) ?? end);
}

class FxPage extends StatelessWidget {
  const FxPage({super.key, this.child});

  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final scaffold = Scaffold(body: child);
    final existingResources = _InheritedResources.of(context, listen: false);
    if (existingResources != null) {
      return scaffold;
    }
    return ResourceScope(
      dictionary: ResourceDictionary(),
      child: scaffold,
    );
  }
}
