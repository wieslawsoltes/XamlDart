/// Generates strongly typed adapters for ViewModels.
library;

import 'dart:convert';

import 'package:crypto/crypto.dart';

import 'runtime_base.dart';
import 'viewmodel_descriptor.dart';

class ViewModelAdapterGenerator {
  const ViewModelAdapterGenerator();

  String generate(ViewModelDescriptor descriptor) {
    final buffer = StringBuffer();
    buffer.writeln('// GENERATED CODE - VIEWMODEL ADAPTER');
    buffer.writeln("import '${descriptor.runtimeImport}';");
    for (final import in descriptor.imports) {
      buffer.writeln("import '$import';");
    }
    buffer.writeln();
    buffer.writeln(
      'class ${descriptor.adapterClassName} extends ViewModelAdapter<${descriptor.className}> {',
    );
    buffer.writeln(
      '  ${descriptor.adapterClassName}(${descriptor.className} vm) : super(vm);',
    );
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
      buffer.writeln('ValueListenable<T> listenable<T>(String path) {');
      buffer.writeln('  switch (path) {');
      for (final listenable in descriptor.listenables) {
        buffer.writeln(
          "    case '${listenable.path}': return ${_cast(listenable.expression, 'ValueListenable<${listenable.valueType}>')} as ValueListenable<T>;",
        );
      }
      buffer.writeln('    default: return super.listenable<T>(path);');
      buffer.writeln('  }');
      buffer.writeln('}');
      buffer.writeln();
    }

    final valueGetters =
        descriptor.values.where((value) => value.getterExpression.isNotEmpty);
    if (valueGetters.isNotEmpty) {
      buffer.writeln('@override');
      buffer.writeln('${_type('T')} getValue<T>(String path) {');
      buffer.writeln('  switch (path) {');
      for (final value in valueGetters) {
        buffer.writeln(
          "    case '${value.path}': return ${_cast(value.getterExpression, value.valueType)} as T;",
        );
      }
      buffer.writeln('    default: return super.getValue<T>(path);');
      buffer.writeln('  }');
      buffer.writeln('}');
      buffer.writeln();
    }

    final setters = descriptor.values.where((value) => value.hasSetter);
    if (setters.isNotEmpty) {
      buffer.writeln('@override');
      buffer.writeln('void setValue<T>(String path, T value) {');
      buffer.writeln('  switch (path) {');
      for (final value in setters) {
        buffer.writeln(
          "    case '${value.path}': ${value.setterExpression!.replaceAll('{value}', 'value as ${value.valueType}')} ; return;",
        );
      }
      buffer.writeln('    default:');
      buffer.writeln('      super.setValue<T>(path, value);');
      buffer.writeln('  }');
      buffer.writeln('}');
      buffer.writeln();
    }

    if (descriptor.commands.isNotEmpty) {
      buffer.writeln('@override');
      buffer.writeln('VoidCallback command(String name) {');
      buffer.writeln('  switch (name) {');
      for (final command in descriptor.commands) {
        buffer.writeln(
            "    case '${command.name}': return ${command.expression};");
      }
      buffer.writeln('    default: return super.command(name);');
      buffer.writeln('  }');
      buffer.writeln('}');
      buffer.writeln();
    }

    buffer.writeln('}');
    return buffer.toString();
  }

  String _type(String name) => name;

  String _cast(String expression, String type) {
    if (expression == 'vm.$type') {
      return expression;
    }
    return expression;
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
