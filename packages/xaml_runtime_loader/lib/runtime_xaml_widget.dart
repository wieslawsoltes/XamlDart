import 'package:flutter/foundation.dart';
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
    required this.assetPath,
    required this.vm,
    this.useCache = true,
    this.placeholder,
    this.errorBuilder,
    this.handshake,
  });

  final RuntimeXamlLoader loader;
  final RuntimeWidgetFactory<TVm> factory;
  final ViewModelAdapterRegistry adapterRegistry;
  final String assetPath;
  final TVm vm;
  final bool useCache;
  final Widget? placeholder;
  final Widget Function(BuildContext context, Object error)? errorBuilder;
  final BindingAdapterHandshake<TVm>? handshake;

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
        oldWidget.vm != widget.vm ||
        !_handshakeEquals(oldWidget.handshake, widget.handshake)) {
      _future = _loadDocument();
    }
  }

  bool _handshakeEquals(
    BindingAdapterHandshake<TVm>? a,
    BindingAdapterHandshake<TVm>? b,
  ) {
    if (identical(a, b)) {
      return true;
    }
    if (a == null || b == null) {
      return a == b;
    }
    return a.dataType == b.dataType && a.signature == b.signature;
  }

  Future<_RuntimeXamlSnapshot<TVm>> _loadDocument(
      {bool? useCacheOverride}) async {
    final document = await widget.loader.loadFromAsset(
      widget.assetPath,
      useCache: useCacheOverride ?? widget.useCache,
    );
    final adapter = _resolveAdapter(document);
    return _RuntimeXamlSnapshot(document: document, adapter: adapter);
  }

  BindingAdapter<TVm> _resolveAdapter(RuntimeXamlDocument document) {
    final documentDataType = document.dataType?.trim();
    final documentSignature = document.adapterSignature?.trim();
    final providedHandshake = widget.handshake;

    if (documentDataType == null && providedHandshake == null) {
      throw StateError(
        'Runtime XAML "${widget.assetPath}" is missing x:DataType and no '
        'handshake override was supplied. Add x:DataType or provide a '
        'BindingAdapterHandshake.',
      );
    }

    if (documentDataType != null &&
        providedHandshake != null &&
        documentDataType != providedHandshake.dataType) {
      throw StateError(
        'Runtime XAML "${widget.assetPath}" declares x:DataType '
        '"$documentDataType" but the provided handshake targets '
        '"${providedHandshake.dataType}".',
      );
    }

    final dataType = documentDataType ?? providedHandshake!.dataType;
    final signature = documentSignature ?? providedHandshake?.signature;

    if (signature == null) {
      throw StateError(
        'Runtime XAML "$dataType" is missing x:AdapterSignature and no '
        'handshake override was supplied for ${widget.assetPath}.',
      );
    }

    if (documentSignature != null &&
        providedHandshake != null &&
        documentSignature != providedHandshake.signature) {
      // Surface mismatches to aid debugging while still attempting to
      // honor the runtime document metadata.
      debugPrint(
        'RuntimeXamlWidget detected adapter signature mismatch for '
        '"${widget.assetPath}". XAML requests "$documentSignature" '
        'but the provided handshake is "${providedHandshake.signature}".',
      );
    }

    return widget.adapterRegistry.resolve<TVm>(
      dataType: dataType,
      signature: signature,
      viewModel: widget.vm,
    );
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
