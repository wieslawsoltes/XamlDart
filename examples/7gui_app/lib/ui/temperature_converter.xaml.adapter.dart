// GENERATED CODE - DO NOT MODIFY
// Source: package:seven_gui_app/ui/temperature_converter.xaml
// GENERATED CODE - VIEWMODEL ADAPTER
import 'dart:async';
import 'package:xaml_runtime/runtime.dart';
import 'package:seven_gui_app/viewmodels/temperature_converter_vm.dart';
import 'package:flutter/foundation.dart';

class TemperatureConverterVMBindingAdapter extends BindingAdapter<TemperatureConverterVM> {
  const TemperatureConverterVMBindingAdapter();

  static const BindingAdapterHandshake<TemperatureConverterVM> bindingHandshake = BindingAdapterHandshake<TemperatureConverterVM>(
    dataType: 'TemperatureConverterVM',
    signature: '195cd0fab7c720c41889a7649747f65637850834',
  );

@override
BindingAdapterHandshake<TemperatureConverterVM>? get runtimeHandshake => bindingHandshake;

@override
T? getValue<T>(TemperatureConverterVM vm, String path) {
  switch (path) {
    case 'celsiusLabel': return vm.celsiusLabel as T?;
    case 'fahrenheitLabel': return vm.fahrenheitLabel as T?;
    default: return super.getValue<T>(vm, path);
  }
}

@override
Command? command(TemperatureConverterVM vm, String name) {
  switch (name) {
    case 'decrementCelsius': return Command.parameterized((parameter) {
      final args = _commandArgs(parameter);
      final result = Function.apply(vm.decrementCelsius, args);
      if (result is Future<void>) {
        return result;
      }
      if (result is Future) {
        return result.then((_) {});
      }
      return null;
    });
    case 'incrementCelsius': return Command.parameterized((parameter) {
      final args = _commandArgs(parameter);
      final result = Function.apply(vm.incrementCelsius, args);
      if (result is Future<void>) {
        return result;
      }
      if (result is Future) {
        return result.then((_) {});
      }
      return null;
    });
    case 'decrementFahrenheit': return Command.parameterized((parameter) {
      final args = _commandArgs(parameter);
      final result = Function.apply(vm.decrementFahrenheit, args);
      if (result is Future<void>) {
        return result;
      }
      if (result is Future) {
        return result.then((_) {});
      }
      return null;
    });
    case 'incrementFahrenheit': return Command.parameterized((parameter) {
      final args = _commandArgs(parameter);
      final result = Function.apply(vm.incrementFahrenheit, args);
      if (result is Future<void>) {
        return result;
      }
      if (result is Future) {
        return result.then((_) {});
      }
      return null;
    });
    default: return super.command(vm, name);
  }
}

}

List<Object?> _commandArgs(dynamic parameter) {
  if (parameter == null) {
    return const [];
  }
  if (parameter is List<Object?>) {
    return parameter;
  }
  if (parameter is List) {
    return List<Object?>.from(parameter);
  }
  return <Object?>[parameter];
}

