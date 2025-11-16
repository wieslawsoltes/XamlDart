// GENERATED CODE - DO NOT MODIFY
// Source: package:seven_gui_app/ui/counter.xaml
// GENERATED CODE - VIEWMODEL ADAPTER
import 'dart:async';
import 'package:xaml_runtime/runtime.dart';
import 'package:seven_gui_app/viewmodels/counter_vm.dart';
import 'package:flutter/foundation.dart';

class CounterVMBindingAdapter extends BindingAdapter<CounterVM> {
  const CounterVMBindingAdapter();

  static const BindingAdapterHandshake<CounterVM> bindingHandshake = BindingAdapterHandshake<CounterVM>(
    dataType: 'CounterVM',
    signature: '1044760754ffe0e9a91e925833c43bf170a3308a',
  );

@override
BindingAdapterHandshake<CounterVM>? get runtimeHandshake => bindingHandshake;

  @override
  ValueListenable<T>? bindingListenable<T>(CounterVM vm, String path) {
    switch (path) {
      case 'hasCountTrigger': return vm.hasCountTrigger as ValueListenable<T>;
      default: return super.bindingListenable<T>(vm, path);
    }
  }

@override
  T? getValue<T>(CounterVM vm, String path) {
    switch (path) {
      case 'countLabel': return vm.countLabel as T?;
      case 'hasCount': return vm.hasCount as T?;
      case 'history': return vm.history as T?;
      case 'hasHistory': return vm.hasHistory as T?;
      default: return super.getValue<T>(vm, path);
    }
  }

@override
Command? command(CounterVM vm, String name) {
  switch (name) {
    case 'increment': return Command.parameterized((parameter) {
      final args = _commandArgs(parameter);
      final result = Function.apply(vm.increment, args);
      if (result is Future<void>) {
        return result;
      }
      if (result is Future) {
        return result.then((_) {});
      }
      return null;
    });
    case 'decrement': return Command.parameterized((parameter) {
      final args = _commandArgs(parameter);
      final result = Function.apply(vm.decrement, args);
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
