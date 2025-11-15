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

abstract class BindingProvider {
  T getBinding<T>(String path);
}

abstract class BindingAdapter<TVm> {
  const BindingAdapter();

  /// Optional listenable to trigger rebuilds when [vm] changes.
  Listenable? listenable(TVm vm) => vm is Listenable ? vm : null;

  T? getValue<T>(TVm vm, String path);

  void setValue<T>(TVm vm, String path, T value) {}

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
  int _version = 0;

  @override
  void initState() {
    super.initState();
    _bindListener();
  }

  @override
  void didUpdateWidget(covariant BindingScope<TVm> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.vm != widget.vm) {
      _unbindListener();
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

  @override
  void dispose() {
    _unbindListener();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return _InheritedVm(
      vm: widget.vm,
      adapter: widget.adapter,
      version: _version,
      child: widget.child,
    );
  }
}

class _InheritedVm extends InheritedWidget {
  const _InheritedVm({
    required this.vm,
    required this.adapter,
    required this.version,
    required super.child,
  });

  final dynamic vm;
  final BindingAdapter<dynamic> adapter;
  final int version;

  static _InheritedVm? of(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<_InheritedVm>();
  }

  @override
  bool updateShouldNotify(_InheritedVm oldWidget) =>
      vm != oldWidget.vm || version != oldWidget.version;
}

class ResourceDictionary extends ChangeNotifier {
  final Map<String, Object?> _values = {};

  void set(String key, Object? value) {
    _values[key] = value;
    notifyListeners();
  }

  T? get<T>(String key) => _values[key] as T?;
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
  @override
  void initState() {
    super.initState();
    widget.dictionary.addListener(_handleChange);
  }

  @override
  void didUpdateWidget(ResourceScope oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.dictionary != widget.dictionary) {
      oldWidget.dictionary.removeListener(_handleChange);
      widget.dictionary.addListener(_handleChange);
    }
  }

  void _handleChange() {
    if (mounted) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    widget.dictionary.removeListener(_handleChange);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return _InheritedResources(
      dictionary: widget.dictionary,
      child: widget.child,
    );
  }
}

class _InheritedResources extends InheritedWidget {
  const _InheritedResources({required this.dictionary, required super.child});

  final ResourceDictionary dictionary;

  static ResourceDictionary? of(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<_InheritedResources>()
        ?.dictionary;
  }

  @override
  bool updateShouldNotify(_InheritedResources oldWidget) =>
      dictionary != oldWidget.dictionary;
}

typedef XamlTemplateBuilder<T> = Widget Function(
    BuildContext context, T item, int index);

class XamlIf extends StatelessWidget {
  const XamlIf({super.key, required this.test, this.child});

  final bool test;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    if (test) {
      return child ?? const SizedBox.shrink();
    }
    return const SizedBox.shrink();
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
  final dictionary = _InheritedResources.of(context);
  final value = dictionary?.get<T>(key);
  if (value != null) {
    return value;
  }
  throw UnimplementedError('Resource lookup not implemented: $key');
}

T xamlBind<T>(BuildContext context, dynamic vm, String path) {
  final inherited = _InheritedVm.of(context);
  final bindingVm = inherited?.vm ?? vm;
  final adapter = inherited?.adapter;
  if (bindingVm != null && adapter != null) {
    final value = adapter.getValue<T?>(bindingVm, path);
    if (value != null) {
      return value;
    }
  }
  if (bindingVm is BindingProvider) {
    return bindingVm.getBinding<T>(path);
  }
  throw UnimplementedError('Binding not implemented for path $path');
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
    return ResourceScope(
      dictionary: ResourceDictionary(),
      child: Scaffold(body: child),
    );
  }
}
