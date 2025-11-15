import 'package:flutter/foundation.dart';
import 'package:xaml_runtime/runtime.dart';

class CounterVM with ChangeNotifier implements BindingProvider {
  int _count = 0;
  int get count => _count;
  bool get hasCount => _count > 0;
  final List<String> _history = <String>[];
  List<String> get history => List.unmodifiable(_history);
  final ValueNotifier<bool> _hasCountNotifier = ValueNotifier<bool>(false);
  ValueListenable<bool> get hasCountTrigger => _hasCountNotifier;

  void increment() {
    _count++;
    _history.add('Count is $_count');
    _syncHasCountState();
    notifyListeners();
  }

  void decrement() {
    if (_count == 0) return;
    _count--;
    _history.add('Count is $_count');
    _syncHasCountState();
    notifyListeners();
  }

  void _syncHasCountState() {
    _hasCountNotifier.value = _count > 0;
  }

  @override
  T getBinding<T>(String path) {
    switch (path) {
      case 'count':
        return count.toString() as T;
      case 'hasCount':
        return hasCount as T;
      case 'hasCountTrigger':
        return hasCountTrigger as T;
      case 'history':
        return history as T;
    }
    throw ArgumentError('Unknown binding path: $path');
  }
}
