import 'dart:convert';
import 'dart:io';

import 'package:args/args.dart';
import 'package:dart2xaml/dart2xaml.dart' as dart2xaml;
import 'package:path/path.dart' as p;

Future<void> main(List<String> args) async {
  final parser = ArgParser()
    ..addMultiOption(
      'registry',
      abbr: 'r',
      help: 'One or more registry JSON files to aggregate.',
      defaultsTo: const [
        'packages/dart2xaml/assets/registry/flutter_core.json',
      ],
    )
    ..addOption(
      'output',
      abbr: 'o',
      defaultsTo: 'build/schemas/registry.json',
      help: 'Path to the generated schema json file.',
    )
    ..addFlag(
      'pretty',
      defaultsTo: true,
      help: 'Pretty-print the generated JSON for easier diffing.',
    );
  final results = parser.parse(args);
  final outputPath = results['output'] as String;
  final registryPaths = (results['registry'] as List).cast<String>();
  final pretty = results['pretty'] as bool;
  final registries = <dart2xaml.WidgetRegistry>[];

  for (final relative in registryPaths) {
    final resolved = _resolveRegistry(path: relative);
    if (resolved == null) {
      stderr.writeln('[generate_schema] Skipping missing registry: $relative');
      continue;
    }
    final content = await resolved.readAsString();
    registries.add(
      dart2xaml.WidgetRegistry.fromJson(
        content,
        relativeTo: resolved.absolute.uri,
      ),
    );
  }

  if (registries.isEmpty) {
    stderr.writeln('[generate_schema] No registries were loaded.');
    exitCode = 64;
    return;
  }

  var merged = registries.first;
  for (final registry in registries.skip(1)) {
    merged = merged.merge(registry);
  }
  final widgetEntries = merged.entries.toList();

  final payload = {
    'generatedAt': DateTime.now().toIso8601String(),
    'namespaces': [
      for (final namespace in merged.namespaces)
        {
          'prefix': namespace.prefix,
          'uri': namespace.uri,
          'importUri': namespace.importUri,
        },
    ],
    'widgets': [
      for (final entry in widgetEntries)
        {
          'namespace': entry.namespaceUri,
          ...entry.metadata.toJson(),
        },
    ],
    'stats': {
      'namespaceCount': merged.namespaces.length,
      'widgetCount': widgetEntries.length,
    },
  };

  final file = File(outputPath);
  await file.parent.create(recursive: true);
  final encoder =
      pretty ? const JsonEncoder.withIndent('  ') : const JsonEncoder();
  await file.writeAsString(encoder.convert(payload));
  stdout.writeln('[generate_schema] Wrote schema to ${p.normalize(file.path)}');
}

File? _resolveRegistry({required String path}) {
  final direct = File(path);
  if (direct.existsSync()) {
    return direct;
  }

  final root = _workspaceRoot();
  if (root != null) {
    final relativeToRoot = File(p.join(root.path, path));
    if (relativeToRoot.existsSync()) {
      return relativeToRoot;
    }
  }
  return null;
}

Directory? _workspaceRoot() {
  var directory = Directory.current;
  while (true) {
    final melosFile = File(p.join(directory.path, 'melos.yaml'));
    if (melosFile.existsSync()) {
      return directory;
    }
    final parent = directory.parent;
    if (parent.path == directory.path) {
      return null;
    }
    directory = parent;
  }
}
