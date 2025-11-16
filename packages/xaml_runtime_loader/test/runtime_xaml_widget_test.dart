import 'package:dart2xaml/dart2xaml.dart' show WidgetRegistry;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xaml_runtime/runtime.dart';
import 'package:xaml_runtime_loader/runtime_widget_factory.dart';
import 'package:xaml_runtime_loader/runtime_xaml_widget.dart';
import 'package:xaml_runtime_loader/xaml_runtime_loader.dart';

void main() {
  const registryJson =
      '{"namespaces":[{"prefix":"","uri":"urn:flutter","package":"package:flutter/widgets.dart"}],"widgets":[{"tag":"SpyWidget","class":"SpyWidget","import":"package:test/spy.dart","properties":{"data":{"name":"data","type":"String"}}}]}';

  testWidgets('RuntimeXamlWidget renders loader output', (tester) async {
    final registry = WidgetRegistry.fromJson(registryJson);
    final parser = RuntimeXamlParser(registry: registry);
    final adapterRegistry = ViewModelAdapterRegistry()
      ..register(
        _handshake,
        () => const _FakeAdapter(),
      );
    final loader = RuntimeXamlLoader(
      parser: parser,
      adapterRegistry: adapterRegistry,
      assetResolver: (_) async => '<SpyWidget xmlns="urn:flutter" />',
    );
    final factory = RuntimeWidgetFactory<_FakeVm>({
      WidgetRegistry.qualifiedName('urn:flutter', 'SpyWidget'):
          (_) => const _SpyWidgetMarker(),
    });

    await tester.pumpWidget(
      MaterialApp(
        home: RuntimeXamlWidget<_FakeVm>(
          loader: loader,
          factory: factory,
          adapterRegistry: adapterRegistry,
          handshake: _handshake,
          assetPath: 'spy.xaml',
          vm: _FakeVm(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(_SpyWidgetMarker), findsOneWidget);
  });

  testWidgets('RuntimeXamlWidget surfaces loader errors', (tester) async {
    final registry = WidgetRegistry.fromJson(registryJson);
    final parser = RuntimeXamlParser(registry: registry);
    final adapterRegistry = ViewModelAdapterRegistry()
      ..register(_handshake, () => const _FakeAdapter());
    final loader = RuntimeXamlLoader(
      parser: parser,
      adapterRegistry: adapterRegistry,
      assetResolver: (_) async => throw StateError('asset missing'),
    );
    final factory = RuntimeWidgetFactory<_FakeVm>({
      WidgetRegistry.qualifiedName('urn:flutter', 'SpyWidget'):
          (_) => const _SpyWidgetMarker(),
    });

    await tester.pumpWidget(
      MaterialApp(
        home: RuntimeXamlWidget<_FakeVm>(
          loader: loader,
          factory: factory,
          adapterRegistry: adapterRegistry,
          handshake: _handshake,
          assetPath: 'spy_missing.xaml',
          vm: _FakeVm(),
          errorBuilder: (context, error) => Text('Error: $error'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('Error:'), findsOneWidget);
  });

  testWidgets('RuntimeXamlWidget rebuilds when adapter listenable fires',
      (tester) async {
    final registry = WidgetRegistry.fromJson(registryJson);
    final parser = RuntimeXamlParser(registry: registry);
    final adapterRegistry = ViewModelAdapterRegistry()
      ..register(
        _reactiveHandshake,
        () => const _ReactiveAdapter(),
      );
    final loader = RuntimeXamlLoader(
      parser: parser,
      adapterRegistry: adapterRegistry,
      assetResolver: (_) async =>
          '<SpyWidget xmlns="urn:flutter" data="{bind path=label}" />',
    );
    final factory = RuntimeWidgetFactory<_ReactiveVm>({
      WidgetRegistry.qualifiedName('urn:flutter', 'SpyWidget'):
          _buildReactiveSpy,
    });
    final vm = _ReactiveVm();

    await tester.pumpWidget(
      MaterialApp(
        home: RuntimeXamlWidget<_ReactiveVm>(
          loader: loader,
          factory: factory,
          adapterRegistry: adapterRegistry,
          handshake: _reactiveHandshake,
          assetPath: 'reactive.xaml',
          vm: vm,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('initial'), findsOneWidget);

    vm.label.value = 'updated';
    await tester.pump();

    expect(find.text('updated'), findsOneWidget);
  });
}

const _handshake = BindingAdapterHandshake<_FakeVm>(
  dataType: '_FakeVm',
  signature: 'test',
);

const _reactiveHandshake = BindingAdapterHandshake<_ReactiveVm>(
  dataType: '_ReactiveVm',
  signature: 'reactive',
);

class _FakeVm {}

class _FakeAdapter extends BindingAdapter<_FakeVm> {
  const _FakeAdapter();

  @override
  BindingAdapterHandshake<_FakeVm>? get runtimeHandshake => _handshake;
}

class _SpyWidgetMarker extends StatelessWidget {
  const _SpyWidgetMarker();

  @override
  Widget build(BuildContext context) {
    return const SizedBox(width: 10, height: 10);
  }
}

class _ReactiveVm {
  _ReactiveVm() : label = ValueNotifier<String>('initial');

  final ValueNotifier<String> label;
}

class _ReactiveAdapter extends BindingAdapter<_ReactiveVm> {
  const _ReactiveAdapter();

  @override
  BindingAdapterHandshake<_ReactiveVm>? get runtimeHandshake =>
      _reactiveHandshake;

  @override
  Listenable? listenable(_ReactiveVm vm) => vm.label;

  @override
  T? getValue<T>(_ReactiveVm vm, String path) {
    if (path == 'label') {
      return vm.label.value as T?;
    }
    return null;
  }
}

Widget _buildReactiveSpy(RuntimeBuildContext context) {
  final value = context.requireValue<String>('data');
  return Text(value);
}
