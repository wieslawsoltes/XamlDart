import 'package:flutter/foundation.dart';
import 'package:xaml_runtime/runtime.dart';

class CounterVM with ChangeNotifier {
  int _count = 0;
  int get count => _count;
  String get countLabel => _count.toString();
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
}
