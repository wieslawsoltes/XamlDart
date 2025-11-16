library xaml_runtime_loader_adapter_registry;

import 'package:xaml_runtime/runtime.dart';

typedef ViewModelAdapterFactory<TVm> = BindingAdapter<TVm> Function();

class ViewModelAdapterRegistry {
  final Map<String, _AdapterEntry> _entries = {};

  void register<TVm>(
    BindingAdapterHandshake<TVm> handshake,
    ViewModelAdapterFactory<TVm> factory,
  ) {
    _entries[handshake.dataType] = _AdapterEntry(
      signature: handshake.signature,
      typeCheck: (dynamic vm) {
        if (vm is! TVm) {
          throw ArgumentError(
            'ViewModel for ${handshake.dataType} does not match the adapter type.',
          );
        }
      },
      builder: () {
        final adapter = factory();
        final adapterHandshake = adapter.runtimeHandshake;
        if (adapterHandshake == null ||
            adapterHandshake.signature != handshake.signature) {
          throw StateError(
            'Adapter handshake mismatch for ${handshake.dataType}.',
          );
        }
        return adapter;
      },
    );
  }

  BindingAdapter<TVm> resolve<TVm>({
    required String dataType,
    required String signature,
    required TVm viewModel,
  }) {
    final entry = _entries[dataType];
    if (entry == null) {
      throw ArgumentError('No adapter registered for $dataType.');
    }
    if (entry.signature != signature) {
      throw StateError('Adapter signature mismatch for $dataType.');
    }
    entry.typeCheck(viewModel);
    final adapter = entry.builder();
    return adapter as BindingAdapter<TVm>;
  }
}

class _AdapterEntry {
  _AdapterEntry({
    required this.signature,
    required this.typeCheck,
    required this.builder,
  });

  final String signature;
  final void Function(dynamic vm) typeCheck;
  final BindingAdapter<dynamic> Function() builder;
}
