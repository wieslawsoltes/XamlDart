import 'package:dart2xaml/dart2xaml.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xaml_runtime_loader/runtime_widget_factory.dart';
import 'package:xaml_runtime_loader/runtime_xaml_widget.dart';
import 'package:xaml_runtime_loader/xaml_runtime_loader.dart';

void main() {
  const registryJson =
      '{"widgets":[{"tag":"SpyWidget","class":"SpyWidget","import":"package:test/spy.dart","properties":{}}]}';

  testWidgets('RuntimeXamlWidget renders loader output', (tester) async {
    final registry = WidgetRegistry.fromJson(registryJson);
    final parser = RuntimeXamlParser(registry: registry);
    final adapterRegistry = ViewModelAdapterRegistry()
      ..register(
        _handshake,
        (vm) => _FakeAdapter(vm),
      );
    final loader = RuntimeXamlLoader(
      parser: parser,
      adapterRegistry: adapterRegistry,
      assetResolver: (_) async => '<SpyWidget xmlns="urn:flutter" />',
    );
    final factory = RuntimeWidgetFactory<_FakeVm>({
      'SpyWidget': (_) => const _SpyWidgetMarker(),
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
      ..register(_handshake, (vm) => _FakeAdapter(vm));
    final loader = RuntimeXamlLoader(
      parser: parser,
      adapterRegistry: adapterRegistry,
      assetResolver: (_) async => throw StateError('asset missing'),
    );
    final factory = RuntimeWidgetFactory<_FakeVm>({
      'SpyWidget': (_) => const _SpyWidgetMarker(),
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
}

const _handshake = BindingAdapterHandshake<_FakeVm>(
  dataType: '_FakeVm',
  signature: 'test',
);

class _FakeVm {}

class _FakeAdapter extends ViewModelAdapter<_FakeVm> {
  _FakeAdapter(_FakeVm vm) : super(vm);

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
