import 'dart:io';

import 'package:dart2xaml/dart2xaml.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:seven_gui_app/runtime/generated_runtime_widget_builders.dart';
import 'package:seven_gui_app/runtime/runtime_resources.dart';
import 'package:seven_gui_app/ui/counter.xaml.adapter.dart';
import 'package:seven_gui_app/viewmodels/counter_vm.dart';
import 'package:xaml_runtime/runtime.dart';
import 'package:xaml_runtime_loader/runtime_widget_factory.dart';
import 'package:xaml_runtime_loader/xaml_runtime_loader.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late RuntimeWidgetFactory<CounterVM> factory;
  late ViewModelAdapterRegistry adapterRegistry;
  late RuntimeXamlLoader loader;

  setUpAll(() async {
    final registryFile = File('assets/registry/flutter_core.json');
    final registryJson = await registryFile.readAsString();
    final widgetRegistry = WidgetRegistry.fromJson(
      registryJson,
      relativeTo: registryFile.uri,
    );
    final parser = RuntimeXamlParser(registry: widgetRegistry);

    adapterRegistry = ViewModelAdapterRegistry()
      ..register(
        CounterVMBindingAdapter.bindingHandshake,
        () => const CounterVMBindingAdapter(),
      );

    loader = RuntimeXamlLoader(
      parser: parser,
      adapterRegistry: adapterRegistry,
      assetResolver: (assetPath) {
        final file = File(assetPath);
        if (!file.existsSync()) {
          throw StateError('Missing asset $assetPath');
        }
        return Future.value(file.readAsStringSync());
      },
    );

    factory =
        RuntimeWidgetFactory<CounterVM>(generatedRuntimeWidgetBuilders);
  });

  test('loads runtime counter XAML document', () async {
    RuntimeXamlDocument document;
    try {
      document = await loader.loadFromAsset(
        'assets/xaml/runtime_counter.xaml',
        useCache: false,
      );
    } on Object catch (error, stackTrace) {
      final details =
          error is FormatException ? ' (${error.message})' : '';
      fail('Failed to load runtime_counter.xaml: $error$details\n$stackTrace');
    }
    expect(document.root.metadata.tagName, 'Page');
    expect(document.root.children.length, greaterThan(0));
  });

  testWidgets('renders runtime counter widget tree', (tester) async {
    final vm = CounterVM();
    addTearDown(vm.dispose);
    final document = await loader.loadFromAsset(
      'assets/xaml/runtime_counter.xaml',
      useCache: false,
    );
    final adapter = adapterRegistry.resolve<CounterVM>(
      dataType: CounterVMBindingAdapter.bindingHandshake.dataType,
      signature: CounterVMBindingAdapter.bindingHandshake.signature,
      viewModel: vm,
    );
    final resources = buildRuntimeResourceDictionary();

    await tester.pumpWidget(
      MaterialApp(
        home: ResourceScope(
          dictionary: resources,
          child: BindingScope<CounterVM>(
            vm: vm,
            adapter: adapter,
            child: Builder(
              builder: (context) => factory.build(
                document.root,
                context,
                vm,
                adapter,
              ),
            ),
          ),
        ),
      ),
    );

    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.text('Runtime counter'), findsOneWidget);
    expect(find.text('Recent history'), findsOneWidget);
    expect(find.byType(Card), findsNWidgets(2));

    vm.increment();
    await tester.pump();
    expect(tester.takeException(), isNull);

    vm.reset();
    await tester.pump();
    expect(tester.takeException(), isNull);
  });
}
