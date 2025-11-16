// GENERATED CODE - DO NOT MODIFY
// Source: package:seven_gui_app/ui/timer.xaml
// GENERATED CODE - VIEWMODEL ADAPTER
import 'dart:async';
import 'package:xaml_runtime/runtime.dart';
import 'package:seven_gui_app/viewmodels/timer_vm.dart';
import 'package:flutter/foundation.dart';

class TimerVMBindingAdapter extends BindingAdapter<TimerVM> {
  const TimerVMBindingAdapter();

  static const BindingAdapterHandshake<TimerVM> bindingHandshake = BindingAdapterHandshake<TimerVM>(
    dataType: 'TimerVM',
    signature: 'd15bfdf8cef49d1bc7bebd4db61a127fec9f97d0',
  );

@override
BindingAdapterHandshake<TimerVM>? get runtimeHandshake => bindingHandshake;

@override
T? getValue<T>(TimerVM vm, String path) {
  switch (path) {
    case 'elapsedLabel': return vm.elapsedLabel as T?;
    default: return super.getValue<T>(vm, path);
  }
}

@override
Command? command(TimerVM vm, String name) {
  switch (name) {
    case 'start': return Command.parameterized((parameter) {
      final args = _commandArgs(parameter);
      final result = Function.apply(vm.start, args);
      if (result is Future<void>) {
        return result;
      }
      if (result is Future) {
        return result.then((_) {});
      }
      return null;
    });
    case 'stop': return Command.parameterized((parameter) {
      final args = _commandArgs(parameter);
      final result = Function.apply(vm.stop, args);
      if (result is Future<void>) {
        return result;
      }
      if (result is Future) {
        return result.then((_) {});
      }
      return null;
    });
    case 'reset': return Command.parameterized((parameter) {
      final args = _commandArgs(parameter);
      final result = Function.apply(vm.reset, args);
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

