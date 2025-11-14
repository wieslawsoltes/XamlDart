import 'package:flutter/foundation.dart';
import 'package:xaml_runtime/runtime.dart';

class CounterVM with ChangeNotifier implements BindingProvider {
  int _count = 0;
  int get count => _count;

  void increment() {
    _count++;
    notifyListeners();
  }

  void decrement() {
    if (_count == 0) return;
    _count--;
    notifyListeners();
  }

  @override
  T getBinding<T>(String path) {
    switch (path) {
      case 'count':
        return count.toString() as T;
    }
    throw ArgumentError('Unknown binding path: $path');
  }
}
