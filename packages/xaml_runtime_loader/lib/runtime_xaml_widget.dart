import 'package:flutter/material.dart';
import 'package:xaml_runtime/runtime.dart';

import 'runtime_widget_factory.dart';
import 'src/adapter_registry.dart';
import 'src/runtime_loader.dart';
import 'src/runtime_parser.dart';

class RuntimeXamlWidget<TVm extends Object> extends StatefulWidget {
  const RuntimeXamlWidget({
    super.key,
    required this.loader,
    required this.factory,
    required this.adapterRegistry,
    required this.handshake,
    required this.assetPath,
    required this.vm,
    this.useCache = true,
    this.placeholder,
    this.errorBuilder,
  });

  final RuntimeXamlLoader loader;
  final RuntimeWidgetFactory<TVm> factory;
  final ViewModelAdapterRegistry adapterRegistry;
  final BindingAdapterHandshake<TVm> handshake;
  final String assetPath;
  final TVm vm;
  final bool useCache;
  final Widget? placeholder;
  final Widget Function(BuildContext context, Object error)? errorBuilder;

  @override
  RuntimeXamlWidgetState<TVm> createState() => RuntimeXamlWidgetState<TVm>();
}

class RuntimeXamlWidgetState<TVm extends Object>
    extends State<RuntimeXamlWidget<TVm>> {
  Future<_RuntimeXamlSnapshot<TVm>>? _future;

  @override
  void initState() {
    super.initState();
    _future = _loadDocument();
  }

  @override
  void didUpdateWidget(covariant RuntimeXamlWidget<TVm> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.assetPath != widget.assetPath ||
        oldWidget.useCache != widget.useCache ||
        oldWidget.vm != widget.vm) {
      _future = _loadDocument();
    }
  }

  Future<_RuntimeXamlSnapshot<TVm>> _loadDocument(
      {bool? useCacheOverride}) async {
    final document = await widget.loader.loadFromAsset(
      widget.assetPath,
      useCache: useCacheOverride ?? widget.useCache,
    );
    final adapter = widget.adapterRegistry.resolve<TVm>(
      dataType: widget.handshake.dataType,
      signature: widget.handshake.signature,
      viewModel: widget.vm,
    );
    return _RuntimeXamlSnapshot(document: document, adapter: adapter);
  }

  void reload({bool useCache = true}) {
    setState(() {
      _future = _loadDocument(useCacheOverride: useCache);
    });
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<_RuntimeXamlSnapshot<TVm>>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return widget.placeholder ?? const SizedBox.shrink();
        }
        if (snapshot.hasError) {
          final builder = widget.errorBuilder;
          if (builder != null) {
            return builder(context, snapshot.error!);
          }
          return Text('Runtime XAML error: ${snapshot.error}');
        }
        final data = snapshot.data!;
        return BindingScope<TVm>(
          vm: widget.vm,
          adapter: data.adapter,
          child: Builder(
            builder: (scopeContext) {
              return widget.factory.build(
                data.document.root,
                scopeContext,
                widget.vm,
                data.adapter,
              );
            },
          ),
        );
      },
    );
  }
}

class _RuntimeXamlSnapshot<TVm extends Object> {
  const _RuntimeXamlSnapshot({
    required this.document,
    required this.adapter,
  });

  final RuntimeXamlDocument document;
  final BindingAdapter<TVm> adapter;
}
