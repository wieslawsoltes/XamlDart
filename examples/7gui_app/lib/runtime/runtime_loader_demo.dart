import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:seven_gui_app/runtime/generated_runtime_widget_builders.dart';
import 'package:seven_gui_app/viewmodels/counter_vm.dart';
import 'package:seven_gui_app/ui/counter.xaml.adapter.dart';
import 'package:dart2xaml/dart2xaml.dart';
import 'package:xaml_runtime/runtime.dart';
import 'package:xaml_runtime_loader/runtime_widget_factory.dart';
import 'package:xaml_runtime_loader/runtime_xaml_widget.dart';
import 'package:xaml_runtime_loader/xaml_runtime_loader.dart';
import 'runtime_resources.dart';

class RuntimeLoaderDemo extends StatefulWidget {
  const RuntimeLoaderDemo({super.key});

  @override
  State<RuntimeLoaderDemo> createState() => _RuntimeLoaderDemoState();
}

class _RuntimeLoaderDemoState extends State<RuntimeLoaderDemo> {
  late final RuntimeWidgetFactory<CounterVM> _factory =
      RuntimeWidgetFactory<CounterVM>(generatedRuntimeWidgetBuilders);
  late final CounterVM _vm = CounterVM();
  late final ViewModelAdapterRegistry _adapterRegistry =
      ViewModelAdapterRegistry()
        ..register(
          CounterVMBindingAdapter.bindingHandshake,
          () => const CounterVMBindingAdapter(),
        );
  late final ResourceDictionary _runtimeResources =
      buildRuntimeResourceDictionary();
  final GlobalKey<RuntimeXamlWidgetState<CounterVM>> _runtimeWidgetKey =
      GlobalKey();
  Future<_RuntimeDemoData>? _future;
  RuntimeXamlLoader? _loader;

  @override
  void initState() {
    super.initState();
    _future = _loadDocument();
  }

  Future<_RuntimeDemoData> _loadDocument({bool useCache = true}) async {
    final registryJson =
        await rootBundle.loadString('assets/registry/flutter_core.json');
    final widgetRegistry = WidgetRegistry.fromJson(registryJson);
    final parser = RuntimeXamlParser(registry: widgetRegistry);
    final loader = RuntimeXamlLoader(
      parser: parser,
      adapterRegistry: _adapterRegistry,
    );
    _loader = loader;
    final document = await loader.loadFromAsset(
      'assets/xaml/runtime_counter.xaml',
      useCache: useCache,
    );
    final adapter = _adapterRegistry.resolve<CounterVM>(
      dataType: CounterVMBindingAdapter.bindingHandshake.dataType,
      signature: CounterVMBindingAdapter.bindingHandshake.signature,
      viewModel: _vm,
    );
    return _RuntimeDemoData(
      document: document,
      adapter: adapter,
    );
  }

  @override
  void dispose() {
    _vm.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<_RuntimeDemoData>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return Center(child: Text('Loader error: ${snapshot.error}'));
        }
        final data = snapshot.data!;
        final root = data.document.root;
        final runtimeWidget = _loader == null
            ? const SizedBox.shrink()
            : SizedBox(
                width: double.infinity,
                height: 360,
                // FxPage builds a Scaffold; provide explicit bounds so it
                // behaves when embedded inside a scrollable card.
                child: ResourceScope(
                  dictionary: _runtimeResources,
                  child: RuntimeXamlWidget<CounterVM>(
                    key: _runtimeWidgetKey,
                    loader: _loader!,
                    factory: _factory,
                    adapterRegistry: _adapterRegistry,
                    handshake: CounterVMBindingAdapter.bindingHandshake,
                    assetPath: 'assets/xaml/runtime_counter.xaml',
                    vm: _vm,
                    placeholder: const SizedBox(
                      height: 160,
                      child: Center(child: CircularProgressIndicator()),
                    ),
                  ),
                ),
              );
        return SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Runtime loader preview',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              const Text(
                'The section below is rendered directly from '
                'assets/xaml/runtime_counter.xaml. Edit the file and tap '
                '“Reload XAML” to see the changes immediately in the running app.',
              ),
              const SizedBox(height: 16),
              Text('Asset: assets/xaml/runtime_counter.xaml'),
              Text('Root tag: ${root.metadata.tagName}'),
              Text('Child widgets: ${root.children.length}'),
              Text(
                'Adapter signature: ${data.adapter.runtimeHandshake?.signature ?? 'unknown'}',
              ),
              const SizedBox(height: 16),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: runtimeWidget,
                ),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: () {
                  setState(() {
                    _future = _loadDocument(useCache: false);
                  });
                  _runtimeWidgetKey.currentState?.reload(useCache: false);
                },
                icon: const Icon(Icons.refresh),
                label: const Text('Reload XAML (no cache)'),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _RuntimeDemoData {
  const _RuntimeDemoData({
    required this.document,
    required this.adapter,
  });

  final RuntimeXamlDocument document;
  final BindingAdapter<CounterVM> adapter;
}
