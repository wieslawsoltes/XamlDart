import 'dart:io';
import 'dart:isolate';

import 'package:args/args.dart';
import 'package:dart2xaml/dart2xaml.dart';
import 'package:path/path.dart' as p;
import 'package:xml/xml.dart';

const _defaultRegistrySpec =
    'package:dart2xaml/assets/registry/flutter_core.json';

Future<void> main(List<String> args) async {
  final parser = ArgParser()
    ..addOption(
      'input',
      abbr: 'i',
      help: 'Path to the XAML file that should be compiled.',
    )
    ..addOption(
      'output',
      abbr: 'o',
      help: 'Target path for the generated Dart widget (defaults to <input>.dart).',
      valueHelp: 'path',
    )
    ..addOption(
      'adapter-output',
      help: 'Override the path for the generated ViewModel adapter.',
      valueHelp: 'path',
    )
    ..addMultiOption(
      'registry',
      abbr: 'r',
      help:
          'One or more registry JSON files to load (file paths or package: URIs).',
      valueHelp: 'path',
    )
    ..addFlag(
      'dump-ast',
      help: 'Print the parsed AST for debugging purposes.',
    )
    ..addFlag(
      'help',
      abbr: 'h',
      negatable: false,
      help: 'Print usage information.',
    );

  ArgResults results;
  try {
    results = parser.parse(args);
  } on ArgParserException catch (error) {
    _printUsage(parser, error.message);
    exitCode = 64;
    return;
  }

  if (results['help'] == true) {
    _printUsage(parser, null);
    return;
  }

  final inputPath = results['input'] as String?;
  if (inputPath == null || inputPath.isEmpty) {
    _printUsage(parser, 'Missing required --input option.');
    exitCode = 64;
    return;
  }

  final registrySpecs = (results['registry'] as List<String>)
      .where((entry) => entry.trim().isNotEmpty)
      .toList(growable: false);

  WidgetRegistry registry;
  try {
    registry = await _loadRegistry(registrySpecs);
  } on Object catch (error) {
    stderr.writeln('Failed to load registry: $error');
    exitCode = 66;
    return;
  }

  final sourceFile = File(inputPath);
  if (!await sourceFile.exists()) {
    stderr.writeln('Input file not found: $inputPath');
    exitCode = 66;
    return;
  }

  final source = await sourceFile.readAsString();
  final compiler = XamlCompiler();
  XamlCompilationResult compilation;
  try {
    compilation = compiler.compile(
      XamlCompilationRequest(
        source: source,
        uri: sourceFile.uri,
        registry: registry,
        functionName: widgetFunctionNameForPath(sourceFile.path),
      ),
    );
    stdout.writeln('Compiled ${compilation.document.root.qualifiedName}');
    if (results['dump-ast'] == true) {
      _dumpNode(compilation.document.root, 0);
    }
  } on XmlParserException catch (error) {
    _printParserError(error, inputPath);
    exitCode = 65;
    return;
  } on BindingAnalysisException catch (error) {
    _printDiagnostic(error.message, error.location);
    exitCode = 65;
    return;
  } catch (error, stackTrace) {
    stderr.writeln('Unexpected error: $error');
    stderr.writeln(stackTrace);
    exitCode = 70;
    return;
  }

  final outputPath = _resolveOutputPath(
    inputPath,
    results['output'] as String?,
    extension: '.xaml.dart',
  );
  final widgetFile = File(outputPath);
  await widgetFile.parent.create(recursive: true);
  final widgetBuffer = StringBuffer()
    ..writeln('// GENERATED CODE - DO NOT MODIFY')
    ..writeln('// Source: ${sourceFile.uri}')
    ..writelnAll(compilation.widgetImports.map((uri) => "import '$uri';"))
    ..writeln()
    ..writeln(compilation.widgetCode);
  await widgetFile.writeAsString(widgetBuffer.toString());

  final adapterCode = compilation.adapterCode;
  if (adapterCode != null) {
    final adapterOutput = _resolveOutputPath(
      inputPath,
      results['adapter-output'] as String?,
      extension: '.xaml.adapter.dart',
    );
    final adapterFile = File(adapterOutput);
    await adapterFile.parent.create(recursive: true);
    final adapterBuffer = StringBuffer()
      ..writeln('// GENERATED CODE - DO NOT MODIFY')
      ..writeln('// Source: ${sourceFile.uri}')
      ..writeln(adapterCode);
    await adapterFile.writeAsString(adapterBuffer.toString());
    stdout.writeln('Wrote ${widgetFile.path} and ${adapterFile.path}');
  } else {
    stdout.writeln('Wrote ${widgetFile.path}');
    final adapterOverride = results['adapter-output'] as String?;
    if (adapterOverride != null && adapterOverride.trim().isNotEmpty) {
      stdout.writeln(
        'Adapter output was skipped (no bindings); requested path not written.',
      );
    }
  }
}

void _printUsage(ArgParser parser, String? message) {
  if (message != null) {
    stderr.writeln(message);
  }
  stderr.writeln(
    'Usage: dart run dart2xaml --input path/to/page.xaml [--output out.dart]',
  );
  stderr.writeln(parser.usage);
}

Future<WidgetRegistry> _loadRegistry(List<String> specs) async {
  final effectiveSpecs = specs.isEmpty ? const [_defaultRegistrySpec] : specs;
  WidgetRegistry? combined;
  for (final spec in effectiveSpecs) {
    final registry = await _loadRegistrySpec(spec);
    combined = combined == null ? registry : combined.merge(registry);
  }
  return combined!;
}

Future<WidgetRegistry> _loadRegistrySpec(String spec) async {
  final trimmed = spec.trim();
  if (trimmed.isEmpty) {
    throw ArgumentError('Registry path cannot be empty.');
  }
  final uri = await _resolveSpecUri(trimmed);
  final file = File.fromUri(uri);
  if (!await file.exists()) {
    throw FileSystemException('Registry file not found', file.path);
  }
  final contents = await file.readAsString();
  return WidgetRegistry.fromJson(contents, relativeTo: uri);
}

Future<Uri> _resolveSpecUri(String spec) async {
  if (spec.startsWith('package:')) {
    final resolved = await Isolate.resolvePackageUri(Uri.parse(spec));
    if (resolved == null) {
      throw ArgumentError('Unable to resolve $spec');
    }
    final resolvedFile = File.fromUri(resolved);
    if (await resolvedFile.exists()) {
      return resolved;
    }
    final pathSegments = p.split(resolvedFile.path);
    final libIndex = pathSegments.lastIndexOf('lib');
    if (libIndex != -1) {
      final packageRoot = p.joinAll(pathSegments.sublist(0, libIndex));
      final remainder = p.joinAll(pathSegments.sublist(libIndex + 1));
      final altPath = packageRoot.isEmpty
          ? remainder
          : p.join(packageRoot, remainder);
      final altFile = File(altPath);
      if (await altFile.exists()) {
        return altFile.uri;
      }
    }
    return resolved;
  }
  final file = File(spec);
  return file.absolute.uri;
}

String _resolveOutputPath(
  String inputPath,
  String? override, {
  required String extension,
}) {
  final trimmed = override?.trim();
  if (trimmed != null && trimmed.isNotEmpty) {
    return trimmed;
  }
  return p.setExtension(inputPath, extension);
}

void _printParserError(XmlParserException error, String inputPath) {
  final line = error.line;
  final column = error.column;
  final location = '$inputPath:$line:$column';
  stderr.writeln('$location: ${error.message}');
}

void _printDiagnostic(String message, XamlLocation? location) {
  if (location == null || location.line < 0 || location.column < 0) {
    stderr.writeln(message);
    return;
  }
  final uri = location.uri;
  final path = uri == null
      ? ''
      : uri.toFilePath(windows: Platform.isWindows);
  final prefix = path.isEmpty ? '' : '$path:';
  stderr.writeln('${prefix}${location.line}:${location.column}: $message');
}

void _dumpNode(XamlNode node, int indent) {
  final prefix = ' ' * indent;
  if (node is ElementNode) {
    stdout.writeln(
      '$prefix<Element ${node.qualifiedName} props=${node.properties.length} children=${node.children.length}>',
    );
    for (final prop in node.properties) {
      stdout.writeln('$prefix  - ${prop.name}: ${prop.value.runtimeType}');
    }
    for (final directive in node.directives) {
      stdout.writeln('$prefix  * directive ${directive.name}');
    }
    for (final child in node.children) {
      _dumpNode(child, indent + 2);
    }
  } else if (node is TextNode) {
    stdout.writeln('$prefix<Text "${node.text}">');
  } else {
    stdout.writeln('$prefix$node');
  }
}

extension on StringBuffer {
  void writelnAll(Iterable<String> lines) {
    for (final line in lines) {
      writeln(line);
    }
  }
}
