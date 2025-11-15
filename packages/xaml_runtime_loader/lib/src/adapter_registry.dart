library xaml_runtime_loader_adapter_registry;

import 'package:dart2xaml/dart2xaml.dart';

typedef ViewModelAdapterFactory<TVm> = ViewModelAdapter<TVm> Function(TVm vm);

class ViewModelAdapterRegistry {
  final Map<String, _AdapterEntry> _entries = {};

  void register<TVm>(
    BindingAdapterHandshake<TVm> handshake,
    ViewModelAdapterFactory<TVm> factory,
  ) {
    _entries[handshake.dataType] = _AdapterEntry(
      signature: handshake.signature,
      builder: (dynamic vm) {
        if (vm is! TVm) {
          throw ArgumentError(
            'ViewModel for ${handshake.dataType} does not match the adapter type.',
          );
        }
        final adapter = factory(vm);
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

  ViewModelAdapter<TVm> resolve<TVm>({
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
    final adapter = entry.builder(viewModel);
    return adapter as ViewModelAdapter<TVm>;
  }
}

class _AdapterEntry {
  _AdapterEntry({required this.signature, required this.builder});

  final String signature;
  final ViewModelAdapter<dynamic> Function(dynamic vm) builder;
}
