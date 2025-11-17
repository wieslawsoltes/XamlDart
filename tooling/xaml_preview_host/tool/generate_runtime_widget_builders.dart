import 'dart:io';

import 'package:dart2xaml/dart2xaml.dart';

const _defaultOutputPath = 'lib/runtime/generated_runtime_widget_builders.dart';
const _defaultRegistryPath = 'assets/default_registry.json';
const _defaultFactoryImport =
    'package:xaml_runtime_loader/runtime_widget_factory.dart';

void main(List<String> args) {
  final config = _GeneratorConfig.parse(args);
  final registry = _loadRegistry(config.registryPaths);
  final output = _generateOutput(registry, config.factoryImport);
  File(config.outputPath).writeAsStringSync(output);
  stdout.writeln(
    'Generated ${registry.entries.length} widget builders → ${config.outputPath}',
  );
}

WidgetRegistry _loadRegistry(List<String> registryPaths) {
  WidgetRegistry? merged;
  for (final path in registryPaths) {
    final file = File(path);
    if (!file.existsSync()) {
      stderr.writeln('Registry file not found: $path');
      exitCode = 1;
      exit(1);
    }
    final registryJson = file.readAsStringSync();
    final current = WidgetRegistry.fromJson(
      registryJson,
      relativeTo: file.uri,
    );
    merged = merged == null ? current : merged.merge(current);
  }
  if (merged == null) {
    stderr.writeln('No registry specifications were provided.');
    exitCode = 1;
    exit(1);
  }
  return merged;
}

String _generateOutput(WidgetRegistry registry, String factoryImport) {
  final buffer = StringBuffer()
    ..writeln('// GENERATED CODE - DO NOT MODIFY')
    ..writeln('// Source: tool/generate_runtime_widget_builders.dart')
    ..writeln(
      '// ignore_for_file: non_constant_identifier_names, '
      'no_leading_underscores_for_local_identifiers, '
      'unnecessary_import, prefer_is_empty',
    )
    ..writeln();
  final imports = _collectImports(registry, factoryImport);
  for (final import in imports) {
    buffer.writeln("import '$import';");
  }
  buffer
    ..writeln()
    ..writeln(
      'final Map<String, RuntimeWidgetBuilder> generatedRuntimeWidgetBuilders = {',
    );
  final entries = registry.entries.toList()
    ..sort(
      (a, b) => WidgetRegistry.qualifiedName(
        a.namespaceUri,
        a.metadata.tagName,
      ).compareTo(
        WidgetRegistry.qualifiedName(
          b.namespaceUri,
          b.metadata.tagName,
        ),
      ),
    );
  for (final entry in entries) {
    final key = WidgetRegistry.qualifiedName(
      entry.namespaceUri,
      entry.metadata.tagName,
    );
    buffer.writeln("  '$key': ${_builderFunctionName(entry)},");
  }
  buffer
    ..writeln('};')
    ..writeln();

  for (final entry in entries) {
    buffer
      ..writeln(
        'Widget ${_builderFunctionName(entry)}(RuntimeBuildContext context) {',
      )
      ..writeln('  final namedArgs = <Symbol, dynamic>{};')
      ..writeln('  final positionalArgs = <dynamic>[];');
    for (final property in entry.metadata.properties.values) {
      _writePropertyAssignment(buffer, property);
    }
    buffer
      ..writeln('  while (positionalArgs.isNotEmpty && positionalArgs.last == null) {')
      ..writeln('    positionalArgs.removeLast();')
      ..writeln('  }')
      ..writeln('  return Function.apply(')
      ..writeln('    ${entry.metadata.dartClass}.new,')
      ..writeln('    positionalArgs,')
      ..writeln('    namedArgs,')
      ..writeln('  ) as Widget;')
      ..writeln('}')
      ..writeln();
  }
  return buffer.toString();
}

List<String> _collectImports(WidgetRegistry registry, String factoryImport) {
  final imports = <String>{};
  for (final entry in registry.entries) {
    imports.add(entry.metadata.importUri);
  }
  imports.add(factoryImport);
  final sorted = imports.toList()..sort();
  return sorted;
}

String _builderFunctionName(WidgetRegistryEntry entry) {
  final qualified = WidgetRegistry.qualifiedName(
    entry.namespaceUri,
    entry.metadata.tagName,
  );
  final safeBase = qualified
      .replaceAll(RegExp(r'[^A-Za-z0-9_]'), '_')
      .replaceAll(RegExp('_+'), '_');
  final hash =
      entry.namespaceUri.isEmpty ? '' : '_${entry.namespaceUri.hashCode.abs()}';
  return '_build$safeBase$hash';
}

String _propertyAccessor(PropertyMetadata metadata) {
  if (metadata.isChildProperty) {
    return _childAccessor(metadata);
  }
  if (metadata.isList) {
    return _listAccessor(metadata);
  }
  final method = metadata.required ? 'requireValue' : 'value';
  return "context.$method<${metadata.type}>('${metadata.name}')";
}

void _writePropertyAssignment(
  StringBuffer buffer,
  PropertyMetadata metadata,
) {
  final accessor = _propertyAccessor(metadata);
  final tempName = '_${metadata.name}';
  if (metadata.positionalIndex != null) {
    final index = metadata.positionalIndex!;
    if (metadata.required) {
      buffer
        ..writeln('  while (positionalArgs.length <= $index) {')
        ..writeln('    positionalArgs.add(null);')
        ..writeln('  }')
        ..writeln('  positionalArgs[$index] = $accessor;');
    } else {
      buffer
        ..writeln('  final $tempName = $accessor;')
        ..writeln('  if ($tempName != null) {')
        ..writeln('    while (positionalArgs.length <= $index) {')
        ..writeln('      positionalArgs.add(null);')
        ..writeln('    }')
        ..writeln('    positionalArgs[$index] = $tempName;')
        ..writeln('  }');
    }
    return;
  }

  if (metadata.isList) {
    buffer
      ..writeln('  final $tempName = $accessor;')
      ..writeln("  namedArgs[#${metadata.name}] = $tempName;");
    return;
  }

  if (metadata.isChildProperty) {
    if (metadata.required) {
      buffer.writeln("  namedArgs[#${metadata.name}] = $accessor;");
    } else {
      buffer
        ..writeln('  final $tempName = $accessor;')
        ..writeln('  if ($tempName != null) {')
        ..writeln("    namedArgs[#${metadata.name}] = $tempName;")
        ..writeln('  }');
    }
    return;
  }

  if (metadata.required) {
    buffer.writeln("  namedArgs[#${metadata.name}] = $accessor;");
    return;
  }

  buffer
    ..writeln('  final $tempName = $accessor;')
    ..writeln('  if ($tempName != null) {')
    ..writeln("    namedArgs[#${metadata.name}] = $tempName;")
    ..writeln('  }');
}

String _childAccessor(PropertyMetadata metadata) {
  final method = metadata.required ? 'requireChild' : 'child';
  final expression = "context.$method('${metadata.name}')";
  final targetType = _targetType(metadata);
  if (targetType == 'Widget' || targetType == 'Widget?') {
    return expression;
  }
  return '$expression as $targetType';
}

String _listAccessor(PropertyMetadata metadata) {
  final expression = "context.children('${metadata.name}')";
  final type = metadata.type.trim();
  final match = RegExp(r'^List<(.+)>\??$').firstMatch(type);
  if (match == null) {
    return expression;
  }
  final innerType = match.group(1)!.trim();
  if (innerType == 'Widget') {
    return expression;
  }
  return '$expression.cast<$innerType>().toList()';
}

String _targetType(PropertyMetadata metadata) {
  final baseType = metadata.type.trim();
  if (baseType.isEmpty || baseType == 'dynamic' || baseType.endsWith('?')) {
    return baseType;
  }
  return metadata.required ? baseType : '$baseType?';
}

void _printUsage() {
  stdout.writeln('Runtime builder generator');
  stdout.writeln(
      'Usage: dart run tool/generate_runtime_widget_builders.dart [options]');
  stdout.writeln('Options:');
  stdout.writeln(
      '  -r, --registry <path>       Registry JSON to include (repeatable).');
  stdout.writeln(
      '      --output <path>         Output file path (default $_defaultOutputPath).');
  stdout.writeln(
    '      --factory-import <uri>  Import to reach RuntimeWidgetFactory '
    '(default $_defaultFactoryImport).',
  );
  stdout.writeln('  -h, --help                  Show this help message.');
}

Never _usageError(String message) {
  stderr.writeln(message);
  _printUsage();
  exitCode = 64;
  exit(64);
}

class _GeneratorConfig {
  _GeneratorConfig({
    required this.registryPaths,
    required this.outputPath,
    required this.factoryImport,
  });

  final List<String> registryPaths;
  final String outputPath;
  final String factoryImport;

  static _GeneratorConfig parse(List<String> args) {
    final registries = <String>[];
    var outputPath = _defaultOutputPath;
    var factoryImport = _defaultFactoryImport;
    final iterator = args.iterator;
    while (iterator.moveNext()) {
      final arg = iterator.current;
      if (arg == '--help' || arg == '-h') {
        _printUsage();
        exit(0);
      } else if (arg.startsWith('--registry=')) {
        registries.add(arg.substring('--registry='.length));
      } else if (arg == '--registry' || arg == '-r') {
        if (!iterator.moveNext()) {
          _usageError('Missing value for $arg.');
        }
        registries.add(iterator.current);
      } else if (arg.startsWith('--output=')) {
        outputPath = arg.substring('--output='.length);
      } else if (arg == '--output') {
        if (!iterator.moveNext()) {
          _usageError('Missing value for --output.');
        }
        outputPath = iterator.current;
      } else if (arg.startsWith('--factory-import=')) {
        factoryImport = arg.substring('--factory-import='.length);
      } else if (arg == '--factory-import') {
        if (!iterator.moveNext()) {
          _usageError('Missing value for --factory-import.');
        }
        factoryImport = iterator.current;
      } else {
        _usageError('Unknown argument: $arg');
      }
    }
    if (registries.isEmpty) {
      registries.add(_defaultRegistryPath);
    }
    return _GeneratorConfig(
      registryPaths: registries,
      outputPath: outputPath,
      factoryImport: factoryImport,
    );
  }
}
