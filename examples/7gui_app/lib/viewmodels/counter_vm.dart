import 'package:flutter/foundation.dart';
import 'package:xaml_runtime/runtime.dart';

class CounterVM with ChangeNotifier {
  int _count = 0;
  int get count => _count;
  String get countLabel => _count.toString();
  bool get hasCount => _count > 0;
  final List<String> _history = <String>[];
  List<String> get history => List.unmodifiable(_history);
  bool get hasHistory => _history.isNotEmpty;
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

  void reset() {
    _count = 0;
    _history.clear();
    _syncHasCountState();
    notifyListeners();
  }

  void _syncHasCountState() {
    _hasCountNotifier.value = _count > 0;
  }

  @override
  void dispose() {
    _hasCountNotifier.dispose();
    super.dispose();
  }
}
