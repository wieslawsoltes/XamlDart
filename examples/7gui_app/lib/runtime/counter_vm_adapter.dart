import 'package:dart2xaml/dart2xaml.dart';

import '../viewmodels/counter_vm.dart';

class CounterVmAdapter extends ViewModelAdapter<CounterVM> {
  CounterVmAdapter(CounterVM vm) : super(vm);

  static const BindingAdapterHandshake<CounterVM> bindingHandshake =
      BindingAdapterHandshake<CounterVM>(
    dataType: 'CounterVM',
    signature: 'counter-runtime-v1',
  );

  @override
  BindingAdapterHandshake<CounterVM>? get runtimeHandshake => bindingHandshake;

  @override
  T getValue<T>(String path) {
    switch (path) {
      case 'count':
        return vm.count.toString() as T;
      case 'hasCount':
        return vm.hasCount as T;
      case 'history':
        return vm.history as T;
    }
    throw BindingRuntimeException('Unknown binding path: $path');
  }

  @override
  VoidCallback command(String name) {
    switch (name) {
      case 'increment':
        return vm.increment;
      case 'decrement':
        return vm.decrement;
    }
    return super.command(name);
  }
}
