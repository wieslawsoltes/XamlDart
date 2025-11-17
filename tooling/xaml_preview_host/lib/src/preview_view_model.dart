import 'package:flutter/foundation.dart';
import 'package:xaml_runtime/runtime.dart';

import 'preview_models.dart';

class PreviewViewModel extends ChangeNotifier {
  PreviewViewModel({
    Map<String, Object?>? values,
    Map<String, ValueNotifier<dynamic>>? listenables,
    Map<String, Command>? commands,
    this.logSink,
  })  : _values = Map<String, Object?>.from(values ?? const {}),
        _listenables =
            Map<String, ValueNotifier<dynamic>>.from(listenables ?? const {}),
        _commands = Map<String, Command>.from(commands ?? const {});

  factory PreviewViewModel.fromData(
    PreviewVmData data, {
    ValueChanged<String>? logSink,
  }) {
    final listenables = <String, ValueNotifier<dynamic>>{};
    data.listenables.forEach((key, value) {
      listenables[key] = ValueNotifier<dynamic>(value);
    });
    final commands = <String, Command>{};
    data.commands.forEach((name, commandData) {
      commands[name] = _buildCommand(name, commandData, logSink);
    });
    return PreviewViewModel(
      values: data.values,
      listenables: listenables,
      commands: commands,
      logSink: logSink,
    );
  }

  final Map<String, Object?> _values;
  final Map<String, ValueNotifier<dynamic>> _listenables;
  final Map<String, Command> _commands;
  final ValueChanged<String>? logSink;

  T? value<T>(String path) {
    if (_values.containsKey(path)) {
      return _values[path] as T?;
    }
    final listenable = _listenables[path];
    if (listenable != null) {
      return listenable.value as T?;
    }
    return null;
  }

  ValueListenable<dynamic>? listenable(String path) {
    return _listenables[path];
  }

  Command? command(String name) {
    return _commands[name];
  }

  Map<String, Object?> describe() {
    return {
      'values': Map<String, Object?>.from(_values),
      'listenableValues': _listenables.map(
        (key, value) => MapEntry(key, value.value),
      ),
      'commands': _commands.keys.toList(growable: false),
    };
  }
}

class PreviewBindingAdapter extends BindingAdapter<PreviewViewModel> {
  const PreviewBindingAdapter();

  static const BindingAdapterHandshake<PreviewViewModel> handshake =
      BindingAdapterHandshake<PreviewViewModel>(
    dataType: 'PreviewViewModel',
    signature: 'xaml-preview-host',
  );

  @override
  BindingAdapterHandshake<PreviewViewModel>? get runtimeHandshake =>
      handshake;

  @override
  ValueListenable<T>? bindingListenable<T>(
    PreviewViewModel vm,
    String path,
  ) {
    return vm.listenable(path) as ValueListenable<T>?;
  }

  @override
  T? getValue<T>(PreviewViewModel vm, String path) {
    final value = vm.value<T>(path);
    if (value != null) {
      return value;
    }
    return super.getValue<T>(vm, path);
  }

  @override
  Command? command(PreviewViewModel vm, String name) {
    final command = vm.command(name);
    if (command != null) {
      return command;
    }
    return super.command(vm, name);
  }
}

Command _buildCommand(
  String name,
  PreviewCommandData data,
  ValueChanged<String>? logSink,
) {
  final enabledListenable = ValueNotifier<bool>(data.enabled);
  return Command.parameterized(
    (parameter) {
      if (data.logInvocation) {
        logSink?.call(
          'Command "$name" invoked${parameter == null ? '' : ' (parameter: $parameter)'}',
        );
      }
      return null;
    },
    canExecute: enabledListenable,
  );
}
