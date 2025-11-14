/// Generates strongly typed adapters for ViewModels.
library;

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
}
