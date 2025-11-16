/// Generates strongly typed adapters for ViewModels.
library;

import 'dart:convert';

import 'package:crypto/crypto.dart';

import 'viewmodel_descriptor.dart';

class AdapterGenerationOutput {
  const AdapterGenerationOutput({
    required this.code,
    required this.signature,
  });

  final String code;
  final String signature;
}

class ViewModelAdapterGenerator {
  const ViewModelAdapterGenerator();

  AdapterGenerationOutput generate(ViewModelDescriptor descriptor) {
    final buffer = StringBuffer();
    buffer.writeln('// GENERATED CODE - VIEWMODEL ADAPTER');
    if (descriptor.hasWireCommands) {
      buffer.writeln("import 'dart:async';");
    }
    buffer.writeln("import '${descriptor.runtimeImport}';");
    for (final import in descriptor.imports) {
      buffer.writeln("import '$import';");
    }
    buffer.writeln();
    buffer.writeln(
      'class ${descriptor.adapterClassName} extends BindingAdapter<${descriptor.className}> {',
    );
    buffer.writeln('  const ${descriptor.adapterClassName}();');
    buffer.writeln();
    final dataType = descriptor.dataType ?? descriptor.className;
    final signature = _computeSignature(descriptor);
    buffer.writeln(
      '  static const BindingAdapterHandshake<${descriptor.className}> bindingHandshake = BindingAdapterHandshake<${descriptor.className}>(',
    );
    buffer.writeln("    dataType: '$dataType',");
    buffer.writeln("    signature: '$signature',");
    buffer.writeln('  );');
    buffer.writeln();
    buffer.writeln('@override');
    buffer.writeln(
      'BindingAdapterHandshake<${descriptor.className}>? get runtimeHandshake => bindingHandshake;',
    );
    buffer.writeln();

    if (descriptor.listenables.isNotEmpty) {
      buffer.writeln('@override');
      buffer.writeln(
          'ValueListenable<T>? bindingListenable<T>(${descriptor.className} vm, String path) {');
      buffer.writeln('  switch (path) {');
      for (final listenable in descriptor.listenables) {
        buffer.writeln(
          "    case '${listenable.path}': return ${listenable.expression} as ValueListenable<T>;",
        );
      }
      buffer.writeln(
          '    default: return super.bindingListenable<T>(vm, path);');
      buffer.writeln('  }');
      buffer.writeln('}');
      buffer.writeln();
    }

    final valueGetters =
        descriptor.values.where((value) => value.getterExpression.isNotEmpty);
    if (valueGetters.isNotEmpty) {
      buffer.writeln('@override');
      buffer.writeln('T? getValue<T>(${descriptor.className} vm, String path) {');
      buffer.writeln('  switch (path) {');
      for (final value in valueGetters) {
        buffer.writeln(
          "    case '${value.path}': return ${value.getterExpression} as T?;",
        );
      }
      buffer.writeln('    default: return super.getValue<T>(vm, path);');
      buffer.writeln('  }');
      buffer.writeln('}');
      buffer.writeln();
    }

    final setters = descriptor.values.where((value) => value.hasSetter);
    if (setters.isNotEmpty) {
      buffer.writeln('@override');
      buffer.writeln(
          'void setValue<T>(${descriptor.className} vm, String path, T value) {');
      buffer.writeln('  switch (path) {');
      for (final value in setters) {
        buffer.writeln(
          "    case '${value.path}': ${value.setterExpression!.replaceAll('{value}', 'value as ${value.valueType}')} ; return;",
        );
      }
      buffer.writeln('    default:');
      buffer.writeln('      super.setValue<T>(vm, path, value);');
      buffer.writeln('  }');
      buffer.writeln('}');
      buffer.writeln();
    }

    if (descriptor.commands.isNotEmpty || descriptor.wireCommands.isNotEmpty) {
      buffer.writeln('@override');
      buffer.writeln(
          'Command? command(${descriptor.className} vm, String name) {');
      buffer.writeln('  switch (name) {');
      for (final command in descriptor.commands) {
        buffer.writeln(
            "    case '${command.name}': return ${command.expression};");
      }
      for (final command in descriptor.wireCommands) {
        buffer.writeln("    case '${command.name}': return Command.parameterized((parameter) {");
        buffer.writeln('      final args = _commandArgs(parameter);');
        buffer.writeln('      final result = Function.apply(vm.${command.name}, args);');
        buffer.writeln('      if (result is Future<void>) {');
        buffer.writeln('        return result;');
        buffer.writeln('      }');
        buffer.writeln('      if (result is Future) {');
        buffer.writeln('        return result.then((_) {});');
        buffer.writeln('      }');
        buffer.writeln('      return null;');
        buffer.writeln('    });');
      }
      buffer.writeln('    default: return super.command(vm, name);');
      buffer.writeln('  }');
      buffer.writeln('}');
      buffer.writeln();
    }

    buffer.writeln('}');
    if (descriptor.hasWireCommands) {
      buffer.writeln();
      buffer.writeln('List<Object?> _commandArgs(dynamic parameter) {');
      buffer.writeln('  if (parameter == null) {');
      buffer.writeln('    return const [];');
      buffer.writeln('  }');
      buffer.writeln('  if (parameter is List<Object?>) {');
      buffer.writeln('    return parameter;');
      buffer.writeln('  }');
      buffer.writeln('  if (parameter is List) {');
      buffer.writeln('    return List<Object?>.from(parameter);');
      buffer.writeln('  }');
      buffer.writeln('  return <Object?>[parameter];');
      buffer.writeln('}');
    }
    return AdapterGenerationOutput(
      code: buffer.toString(),
      signature: signature,
    );
  }

  String _computeSignature(ViewModelDescriptor descriptor) {
    final fragments = <String>[];
    for (final listenable in descriptor.listenables) {
      fragments.add('L:${listenable.path}:${listenable.valueType}');
    }
    for (final value in descriptor.values) {
      fragments.add('V:${value.path}:${value.valueType}');
    }
    for (final command in descriptor.commands) {
      fragments.add('C:${command.name}');
    }
    for (final command in descriptor.wireCommands) {
      fragments.add('W:${command.name}');
    }
    fragments.sort();
    final buffer = StringBuffer()
      ..write(descriptor.className)
      ..write('|')
      ..write(descriptor.adapterClassName);
    for (final fragment in fragments) {
      buffer
        ..write('|')
        ..write(fragment);
    }
    final data = utf8.encode(buffer.toString());
    return sha1.convert(data).toString();
  }
}
