library xaml_runtime;

import 'package:flutter/widgets.dart';

abstract class BindingProvider {
  T getBinding<T>(String path);
}

abstract class ViewModelAdapter<T> {
  const ViewModelAdapter(this.vm);
  final T vm;
}

T xamlResource<T>(BuildContext context, String key, {bool dynamic = false}) {
  throw UnimplementedError('Resource lookup not implemented: $key');
}

T xamlBind<T>(BuildContext context, dynamic vm, String path) {
  if (vm is BindingProvider) {
    return vm.getBinding<T>(path);
  }
  throw UnimplementedError('Binding not implemented for path $path');
}
