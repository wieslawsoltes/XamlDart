import 'dart:convert';
import 'dart:io';

import 'package:dart2xaml/dart2xaml.dart';

void main(List<String> args) async {
  if (args.length != 2) {
    stderr
        .writeln('Usage: schema_diff <old_registry.json> <new_registry.json>');
    exitCode = 64;
    return;
  }
  final oldFile = File(args[0]);
  final newFile = File(args[1]);
  if (!await oldFile.exists() || !await newFile.exists()) {
    stderr.writeln('Both registry files must exist.');
    exitCode = 66;
    return;
  }
  final oldRegistry = WidgetRegistry.fromJson(await oldFile.readAsString(),
      relativeTo: oldFile.uri);
  final newRegistry = WidgetRegistry.fromJson(await newFile.readAsString(),
      relativeTo: newFile.uri);
  final diff = diffWidgetRegistries(oldRegistry, newRegistry);
  final output = {
    'added': [
      for (final widget in diff.added)
        {
          'qualifiedName': widget.qualifiedName,
          'class': widget.metadata.dartClass,
          'import': widget.metadata.importUri,
        }
    ],
    'removed': [
      for (final widget in diff.removed)
        {
          'qualifiedName': widget.qualifiedName,
          'class': widget.metadata.dartClass,
          'import': widget.metadata.importUri,
        }
    ],
    'changed': [
      for (final change in diff.changed)
        {
          'qualifiedName': WidgetRegistry.qualifiedName(
            change.namespaceUri,
            change.newMetadata.tagName,
          ),
          'properties': {
            'added': [for (final prop in change.propertyDiff.added) prop.name],
            'removed': [
              for (final prop in change.propertyDiff.removed) prop.name
            ],
            'changed': [
              for (final prop in change.propertyDiff.changed) prop.name
            ],
          },
        }
    ],
  };
  stdout.writeln(const JsonEncoder.withIndent('  ').convert(output));
}
