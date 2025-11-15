import 'package:dart2xaml/dart2xaml.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xaml_runtime_loader/xaml_runtime_loader.dart';

class FakeVm {}

class FakeAdapter extends ViewModelAdapter<FakeVm> {
  FakeAdapter(FakeVm vm) : super(vm);

  @override
  BindingAdapterHandshake<FakeVm>? get runtimeHandshake =>
      const BindingAdapterHandshake<FakeVm>(
        dataType: 'FakeVm',
        signature: 'abc123',
      );

  @override
  T getValue<T>(String path) => throw UnimplementedError();
}

void main() {
  test('registers and resolves matching handshake', () {
    final registry = ViewModelAdapterRegistry();
    const handshake = BindingAdapterHandshake<FakeVm>(
      dataType: 'FakeVm',
      signature: 'abc123',
    );

    registry.register(handshake, (vm) => FakeAdapter(vm));

    final adapter = registry.resolve<FakeVm>(
      dataType: 'FakeVm',
      signature: 'abc123',
      viewModel: FakeVm(),
    );

    expect(adapter.runtimeHandshake?.signature, 'abc123');
  });

  test('throws on signature mismatch', () {
    final registry = ViewModelAdapterRegistry();
    const handshake = BindingAdapterHandshake<FakeVm>(
      dataType: 'FakeVm',
      signature: 'abc123',
    );

    registry.register(handshake, (vm) => FakeAdapter(vm));

    expect(
      () => registry.resolve<FakeVm>(
        dataType: 'FakeVm',
        signature: 'different',
        viewModel: FakeVm(),
      ),
      throwsA(isA<StateError>()),
    );
  });
}
