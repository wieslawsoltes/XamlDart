import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:args/args.dart';
import 'package:dart2xaml/dart2xaml.dart';
import 'package:path/path.dart' as p;
import 'package:watcher/watcher.dart';
import 'package:xml/xml.dart';

const _defaultRegistrySpec =
    'package:dart2xaml/assets/registry/flutter_core.json';
const _watchDebounceDuration = Duration(milliseconds: 150);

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
      help:
          'Target path for the generated Dart widget (defaults to <input>.dart).',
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
      'watch',
      abbr: 'w',
      negatable: false,
      help:
          'Watch the input/registry files and rebuild automatically (pair with Flutter hot reload).',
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

  final options = _CompilationOptions(
    sourceFile: File(inputPath),
    outputOverride: results['output'] as String?,
    adapterOverride: results['adapter-output'] as String?,
    registrySpecs: registrySpecs,
    dumpAst: results['dump-ast'] == true,
  );

  final watchMode = results['watch'] == true;
  if (watchMode) {
    await _runWatchMode(options);
    return;
  }

  await _compileOnce(options);
}

class _CompilationOptions {
  const _CompilationOptions({
    required this.sourceFile,
    required this.outputOverride,
    required this.adapterOverride,
    required this.registrySpecs,
    required this.dumpAst,
  });

  final File sourceFile;
  final String? outputOverride;
  final String? adapterOverride;
  final List<String> registrySpecs;
  final bool dumpAst;
}

Future<bool> _compileOnce(
  _CompilationOptions options, {
  bool setExitCode = true,
}) async {
  WidgetRegistry registry;
  try {
    registry = await _loadRegistry(options.registrySpecs);
  } on Object catch (error) {
    stderr.writeln('Failed to load registry: $error');
    if (setExitCode) {
      exitCode = 66;
    }
    return false;
  }

  final sourceFile = options.sourceFile;
  if (!await sourceFile.exists()) {
    stderr.writeln('Input file not found: ${sourceFile.path}');
    if (setExitCode) {
      exitCode = 66;
    }
    return false;
  }

  var source = await sourceFile.readAsString();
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
    if (options.dumpAst) {
      _dumpNode(compilation.document.root, 0);
    }
  } on XmlParserException catch (error) {
    _printParserError(error, sourceFile.path);
    if (setExitCode) {
      exitCode = 65;
    }
    return false;
  } on BindingAnalysisException catch (error) {
    _printDiagnostic(error.message, error.location);
    if (setExitCode) {
      exitCode = 65;
    }
    return false;
  } catch (error, stackTrace) {
    stderr.writeln('Unexpected error: $error');
    stderr.writeln(stackTrace);
    if (setExitCode) {
      exitCode = 70;
    }
    return false;
  }

  final outputPath = _resolveOutputPath(
    sourceFile.path,
    options.outputOverride,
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

  final sourceMap = compilation.sourceMap;
  if (sourceMap != null && sourceMap.isNotEmpty) {
    final mapFile = File('$outputPath.map');
    final mapJson =
        json.encode(sourceMap.toJson(generatedUri: widgetFile.absolute.uri));
    await mapFile.writeAsString('$mapJson\n');
  }

  final adapterCode = compilation.adapterCode;
  if (adapterCode != null) {
    final adapterOutput = _resolveOutputPath(
      sourceFile.path,
      options.adapterOverride,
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
    final adapterOverride = options.adapterOverride;
    if (adapterOverride != null && adapterOverride.trim().isNotEmpty) {
      stdout.writeln(
        'Adapter output was skipped (no bindings); requested path not written.',
      );
    }
  }

  final signature = compilation.adapterSignature;
  if (signature != null && signature.isNotEmpty) {
    final updated = _embedAdapterSignatureDirective(source, signature);
    if (updated != null && updated != source) {
      await sourceFile.writeAsString(updated);
      source = updated;
      stdout.writeln(
        'Embedded x:AdapterSignature="$signature" into ${sourceFile.path}',
      );
    }
  }

  if (setExitCode) {
    exitCode = 0;
  }
  return true;
}

Future<void> _runWatchMode(_CompilationOptions options) async {
  stdout.writeln('Starting watch mode for ${options.sourceFile.path}.');
  stdout.writeln(
    'Keep `flutter run` alive; once a rebuild finishes press `r` to hot reload the updated Dart output.',
  );
  stdout.writeln('Press Ctrl+C to stop.');

  var shuttingDown = false;
  final controller = StreamController<void>();
  var buildNumber = 0;

  Future<void> performBuild() async {
    buildNumber++;
    final start = DateTime.now();
    final success = await _compileOnce(options, setExitCode: false);
    final elapsed = DateTime.now().difference(start);
    final status = success ? 'succeeded' : 'failed';
    stdout.writeln(
      '[watch] Build #$buildNumber $status in ${elapsed.inMilliseconds}ms. Waiting for changes...',
    );
  }

  final buildSubscription =
      controller.stream.asyncMap((_) => performBuild()).listen((_) {});
  controller.add(null);

  final subscriptions = <StreamSubscription<dynamic>>[];
  Timer? debounceTimer;

  void scheduleBuild(String reason) {
    if (shuttingDown) {
      return;
    }
    debounceTimer?.cancel();
    debounceTimer = Timer(_watchDebounceDuration, () {
      if (shuttingDown) {
        return;
      }
      final stamp = DateTime.now().toIso8601String();
      stdout.writeln('[$stamp] Change detected in $reason.');
      controller.add(null);
    });
  }

  void watchFile(File file, String description) {
    try {
      final sub = FileWatcher(file.path).events.listen(
        (event) => scheduleBuild('$description (${event.type})'),
        onError: (error, stackTrace) {
          stderr.writeln('Watcher error for ${file.path}: $error');
        },
      );
      subscriptions.add(sub);
    } on Object catch (error) {
      stderr.writeln('Unable to watch $description at ${file.path}: $error');
    }
  }

  watchFile(options.sourceFile, 'XAML source');

  for (final spec in _effectiveRegistrySpecs(options.registrySpecs)) {
    try {
      final uri = await _resolveSpecUri(spec);
      final registryFile = File.fromUri(uri);
      watchFile(registryFile, 'registry $spec');
    } on Object catch (error) {
      stderr.writeln('Skipping watch for registry $spec: $error');
    }
  }

  final signalFutures = <Future<Object?>>[
    ProcessSignal.sigint.watch().first,
  ];
  try {
    signalFutures.add(ProcessSignal.sigterm.watch().first);
  } catch (_) {}

  await Future.any(signalFutures);
  shuttingDown = true;
  stdout.writeln('\nStopping watch mode...');
  debounceTimer?.cancel();
  for (final sub in subscriptions) {
    await sub.cancel();
  }
  await buildSubscription.cancel();
  await controller.close();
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
  WidgetRegistry? combined;
  for (final spec in _effectiveRegistrySpecs(specs)) {
    final registry = await _loadRegistrySpec(spec);
    combined = combined == null ? registry : combined.merge(registry);
  }
  return combined!;
}

Iterable<String> _effectiveRegistrySpecs(List<String> specs) {
  return specs.isEmpty ? const [_defaultRegistrySpec] : specs;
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
      final altPath =
          packageRoot.isEmpty ? remainder : p.join(packageRoot, remainder);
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

String? _embedAdapterSignatureDirective(String source, String signature) {
  final range = _findRootStartTag(source);
  if (range == null) {
    return null;
  }
  final startTag = source.substring(range.start, range.end);
  final pattern = RegExp(r'''x:AdapterSignature\s*=\s*([\'\"])([^\'\"]*)\1''');
  final match = pattern.firstMatch(startTag);
  if (match != null && match.group(2) == signature) {
    return null;
  }
  final replaced = match != null
      ? startTag.replaceRange(
          match.start,
          match.end,
          'x:AdapterSignature="$signature"',
        )
      : _insertAdapterSignature(startTag, signature);
  if (replaced == startTag) {
    return null;
  }
  return source.replaceRange(range.start, range.end, replaced);
}

String _insertAdapterSignature(String startTag, String signature) {
  final gtIndex = startTag.lastIndexOf('>');
  if (gtIndex == -1) {
    return startTag;
  }
  var tailStart = gtIndex;
  var i = gtIndex - 1;
  while (i >= 0 && startTag[i].trim().isEmpty) {
    i--;
  }
  if (i >= 0 && startTag[i] == '/') {
    tailStart = i;
  }
  final head = startTag.substring(0, tailStart);
  final tail = startTag.substring(tailStart);
  final newlineIndex = head.lastIndexOf('\n');
  String insertion;
  if (newlineIndex == -1) {
    final spacer = head.isEmpty || head.endsWith(' ') ? '' : ' ';
    insertion = '${spacer}x:AdapterSignature="$signature"';
  } else {
    final indentBuffer = StringBuffer();
    for (var j = newlineIndex + 1; j < head.length; j++) {
      final char = head[j];
      if (char == ' ' || char == '\t') {
        indentBuffer.write(char);
      } else {
        break;
      }
    }
    final indent = indentBuffer.toString();
    insertion = '\n${indent}x:AdapterSignature="$signature"';
  }
  return '$head$insertion$tail';
}

_TagRange? _findRootStartTag(String source) {
  final length = source.length;
  var index = 0;
  while (index < length) {
    if (source.startsWith('<?', index)) {
      final close = source.indexOf('?>', index + 2);
      if (close == -1) {
        return null;
      }
      index = close + 2;
      continue;
    }
    if (source.startsWith('<!--', index)) {
      final close = source.indexOf('-->', index + 4);
      if (close == -1) {
        return null;
      }
      index = close + 3;
      continue;
    }
    final lookahead = source.substring(index).toLowerCase();
    if (lookahead.startsWith('<!doctype')) {
      final close = source.indexOf('>', index + 2);
      if (close == -1) {
        return null;
      }
      index = close + 1;
      continue;
    }
    final char = source[index];
    if (char.trim().isEmpty) {
      index++;
      continue;
    }
    break;
  }
  if (index >= length || source[index] != '<') {
    return null;
  }
  final start = index;
  var inQuotes = false;
  String? quoteChar;
  for (var i = index + 1; i < length; i++) {
    final char = source[i];
    if (!inQuotes) {
      if (char == '"' || char == "'") {
        inQuotes = true;
        quoteChar = char;
      } else if (char == '>') {
        return _TagRange(start, i + 1);
      }
    } else if (char == quoteChar) {
      inQuotes = false;
    }
  }
  return null;
}

class _TagRange {
  const _TagRange(this.start, this.end);

  final int start;
  final int end;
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
  final path = uri == null ? '' : uri.toFilePath(windows: Platform.isWindows);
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
