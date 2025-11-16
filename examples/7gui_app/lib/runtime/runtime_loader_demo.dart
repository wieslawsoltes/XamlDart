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
  late final ResourceDictionary _runtimeResources = ResourceDictionary()
    ..set(
      'CounterTextStyle',
      const TextStyle(fontSize: 32, fontWeight: FontWeight.bold),
    );
  final GlobalKey<RuntimeXamlWidgetState<CounterVM>> _runtimeWidgetKey =
      GlobalKey();
  Future<_RuntimeDemoData>? _future;
  RuntimeXamlLoader? _loader;

  @override
  void initState() {
    super.initState();
    _future = _loadDocument();
  }

  Future<_RuntimeDemoData> _loadDocument() async {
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
    );
    final adapter = _adapterRegistry.resolve<CounterVM>(
      dataType: CounterVMBindingAdapter.bindingHandshake.dataType,
      signature: CounterVMBindingAdapter.bindingHandshake.signature,
      viewModel: _vm,
    );
    final countValue = adapter.getValue<String>(_vm, 'countLabel')!;
    return _RuntimeDemoData(
      document: document,
      adapter: adapter,
      count: countValue,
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
            : ResourceScope(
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
                'Rendering the loaded tree is not wired yet. '
                'This page only showcases parsing + adapter validation.',
              ),
              const SizedBox(height: 16),
              Text('Asset: assets/xaml/runtime_counter.xaml'),
              Text('Root tag: ${root.metadata.tagName}'),
              Text('Child widgets: ${root.children.length}'),
              Text(
                'Adapter signature: ${data.adapter.runtimeHandshake?.signature ?? 'unknown'}',
              ),
              Text('Current count via adapter: ${data.count}'),
              const SizedBox(height: 16),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: runtimeWidget,
                ),
              ),
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: () {
                  setState(() {
                    _vm.increment();
                    _future = _loadDocument();
                    _runtimeWidgetKey.currentState?.reload();
                  });
                },
                child: const Text('Increment VM & reload'),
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
    required this.count,
  });

  final RuntimeXamlDocument document;
  final BindingAdapter<CounterVM> adapter;
  final String count;
}
