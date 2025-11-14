/// Minimal runtime abstractions for generated adapters/bindings.
library;

typedef VoidCallback = void Function();

abstract class Listenable {
  void addListener(VoidCallback listener);
  void removeListener(VoidCallback listener);
}

abstract class ValueListenable<T> extends Listenable {
  T get value;
}

class BindingRuntimeException implements Exception {
  BindingRuntimeException(this.message);

  final String message;

  @override
  String toString() => 'BindingRuntimeException($message)';
}

abstract class ViewModelAdapter<TVm> {
  const ViewModelAdapter(this.vm);

  final TVm vm;

  ValueListenable<T> listenable<T>(String path) {
    throw BindingRuntimeException('No listenable for "$path".');
  }

  T getValue<T>(String path) {
    throw BindingRuntimeException('No getter for "$path".');
  }

  void setValue<T>(String path, T value) {
    throw BindingRuntimeException('No setter for "$path".');
  }

  VoidCallback command(String name) {
    throw BindingRuntimeException('No command "$name".');
  }
}
