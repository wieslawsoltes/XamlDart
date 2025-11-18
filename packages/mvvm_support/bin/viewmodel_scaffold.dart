import 'dart:convert';
import 'dart:io';

import 'package:args/args.dart';
import 'package:mvvm_support/mvvm_support.dart';

Future<void> main(List<String> args) async {
  final parser = ArgParser()
    ..addOption(
      'xaml',
      abbr: 'x',
      help: 'Path to the XAML file describing the view.',
      mandatory: true,
    )
    ..addOption(
      'output',
      abbr: 'o',
      help: 'Output directory for the generated view model.',
      defaultsTo: 'lib/viewmodels',
    )
    ..addFlag(
      'dry-run',
      help: 'Print generated output without writing.',
    );

  final results = parser.parse(args);
  final xamlPath = results['xaml'] as String;
  final outputDir = Directory(results['output'] as String);
  final dryRun = results['dry-run'] as bool;

  final xamlFile = File(xamlPath);
  if (!await xamlFile.exists()) {
    stderr.writeln('XAML file not found: $xamlPath');
    exitCode = 1;
    return;
  }

  final descriptor = await _deriveDescriptorFromXaml(xamlFile);
  final scaffolder = ViewModelScaffolder();

  if (dryRun) {
    final templateOutput =
        const ViewModelTemplate().render(descriptor).split('\n');
    stdout.writeln('--- Generated ${descriptor.name} ---');
    stdout.writeln(templateOutput.join('\n'));
    return;
  }

  final file = await scaffolder.scaffold(
    descriptor: descriptor,
    outputDir: outputDir,
  );
  stdout.writeln('Generated ${file.path}');
}

Future<ViewModelDescriptor> _deriveDescriptorFromXaml(File xamlFile) async {
  final source = await xamlFile.readAsString();
  // TODO: parse actual bindings; placeholder uses file name.
  final viewName =
      xamlFile.uri.pathSegments.last.replaceAll('.xaml', '').replaceAll('-', '');
  return ViewModelDescriptor(
    name: '${_pascal(viewName)}ViewModel',
    bindings: const [],
    properties: [
      ViewModelProperty(name: 'title', type: 'String'),
      ViewModelProperty(name: 'isBusy', type: 'bool', isMutable: true),
    ],
  );
}

String _pascal(String input) {
  final normalized = input.split(RegExp('[^a-zA-Z0-9]')).where((part) => part.isNotEmpty);
  return normalized
      .map((part) => '${part[0].toUpperCase()}${part.substring(1).toLowerCase()}')
      .join();
}
