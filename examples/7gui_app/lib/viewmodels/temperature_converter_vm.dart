import 'package:flutter/foundation.dart';
import 'package:xaml_runtime/runtime.dart';

class TemperatureConverterVM with ChangeNotifier implements BindingProvider {
  double _celsius = 0;

  double get celsius => _celsius;
  double get fahrenheit => _celsius * 9 / 5 + 32;

  String get celsiusLabel => '${celsius.toStringAsFixed(1)} °C';
  String get fahrenheitLabel => '${fahrenheit.toStringAsFixed(1)} °F';

  void incrementCelsius() {
    _celsius += 1;
    notifyListeners();
  }

  void decrementCelsius() {
    _celsius -= 1;
    notifyListeners();
  }

  void incrementFahrenheit() {
    _celsius = _celsiusFromFahrenheit(fahrenheit + 1);
    notifyListeners();
  }

  void decrementFahrenheit() {
    _celsius = _celsiusFromFahrenheit(fahrenheit - 1);
    notifyListeners();
  }

  double _celsiusFromFahrenheit(double value) {
    return (value - 32) * 5 / 9;
  }

  @override
  T getBinding<T>(String path) {
    switch (path) {
      case 'celsiusLabel':
        return celsiusLabel as T;
      case 'fahrenheitLabel':
        return fahrenheitLabel as T;
    }
    throw ArgumentError('Unknown binding path: $path');
  }
}
