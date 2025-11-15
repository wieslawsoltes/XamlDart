import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:xaml_runtime/runtime.dart';

class TimerVM with ChangeNotifier implements BindingProvider {
  Timer? _timer;
  double _elapsedSeconds = 0;

  double get elapsedSeconds => _elapsedSeconds;
  bool get isRunning => _timer != null;

  String get elapsedLabel => '${_elapsedSeconds.toStringAsFixed(1)} s';

  void start() {
    if (_timer != null) return;
    _timer = Timer.periodic(const Duration(milliseconds: 100), (_) {
      _elapsedSeconds += 0.1;
      notifyListeners();
    });
    notifyListeners();
  }

  void stop() {
    _timer?.cancel();
    _timer = null;
    notifyListeners();
  }

  void reset() {
    stop();
    _elapsedSeconds = 0;
    notifyListeners();
  }

  @override
  void dispose() {
    stop();
    super.dispose();
  }

  @override
  T getBinding<T>(String path) {
    switch (path) {
      case 'elapsedLabel':
        return elapsedLabel as T;
      case 'isRunning':
        return isRunning as T;
    }
    throw ArgumentError('Unknown binding path: $path');
  }
}
