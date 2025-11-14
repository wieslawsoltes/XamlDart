library xaml_provider_adapter;

import 'package:xaml_runtime/runtime.dart';

class BindingProviderAdapter<TVm extends BindingProvider>
    extends BindingAdapter<TVm> {
  const BindingProviderAdapter();

  @override
  T? getValue<T>(TVm vm, String path) => vm.getBinding<T?>(path);
}
