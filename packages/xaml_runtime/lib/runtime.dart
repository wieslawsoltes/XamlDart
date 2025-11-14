library xaml_runtime;

import 'package:flutter/widgets.dart';

abstract class BindingProvider {
  T getBinding<T>(String path);
}

abstract class BindingAdapter<TVm> {
  const BindingAdapter();

  /// Optional listenable to trigger rebuilds when [vm] changes.
  Listenable? listenable(TVm vm) => vm is Listenable ? vm : null;

  T? getValue<T>(TVm vm, String path);

  void setValue<T>(TVm vm, String path, T value) {}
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

typedef XamlTemplateBuilder<T> =
    Widget Function(BuildContext context, T item, int index);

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
