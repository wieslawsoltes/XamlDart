import '../models/viewmodel_descriptor.dart';

class ViewModelTemplate {
  const ViewModelTemplate();

  String render(ViewModelDescriptor descriptor) {
    final buffer = StringBuffer();
    buffer.writeln("import 'package:freezed_annotation/freezed_annotation.dart';");
    buffer.writeln("part '${_snakeCase(descriptor.name)}.freezed.dart';");
    buffer.writeln("part '${_snakeCase(descriptor.name)}.g.dart';");
    buffer.writeln();
    buffer.writeln('@freezed');
    buffer.writeln('class ${descriptor.name} with _\$${descriptor.name} {');
    buffer.writeln('  const factory ${descriptor.name}({');
    for (final property in descriptor.properties) {
      final typeSuffix = property.isMutable ? '' : '?';
      buffer.writeln(
          '    ${property.type}$typeSuffix ${property.name},');
    }
    buffer.writeln('  }) = _${descriptor.name};');
    buffer.writeln();
    buffer.writeln(
        '  factory ${descriptor.name}.fromJson(Map<String, dynamic> json) => _\$${descriptor.name}FromJson(json);');
    if (descriptor.backingViewName != null) {
      buffer.writeln();
      buffer.writeln('  static const backingView = "${descriptor.backingViewName}";');
    }
    buffer.writeln('}');
    buffer.writeln();
    buffer.writeln('extension ${descriptor.name}Preview on ${descriptor.name} {');
    buffer.writeln('  static ${descriptor.name} designSample() => ${descriptor.name}(');
    for (final property in descriptor.properties) {
      buffer.writeln('    ${property.name}: ${property.initialValue ?? _defaultValue(property.type)},');
    }
    buffer.writeln('  );');
    buffer.writeln('}');
    return buffer.toString();
  }

  String _snakeCase(String input) {
    return input.replaceAllMapped(
      RegExp('([a-z0-9])([A-Z])'),
      (match) => '${match.group(1)}_${match.group(2)}',
    ).toLowerCase();
  }

  String _defaultValue(String type) {
    switch (type) {
      case 'String':
        return '\'Sample\'';
      case 'bool':
        return 'false';
      case 'int':
        return '0';
      case 'double':
        return '0.0';
      default:
        return 'null';
    }
  }
}
