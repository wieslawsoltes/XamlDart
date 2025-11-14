import 'dart:io';

import 'package:args/args.dart';
import 'package:dart2xaml/dart2xaml.dart';
import 'package:xml/xml.dart';

Future<void> main(List<String> args) async {
  final parser = ArgParser()
    ..addOption(
      'input',
      abbr: 'i',
      help: 'Path to the XAML file that should be compiled.',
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

  final sourceFile = File(inputPath);
  if (!await sourceFile.exists()) {
    stderr.writeln('Input file not found: $inputPath');
    exitCode = 66;
    return;
  }

  final source = await sourceFile.readAsString();
  final xamlParser = XamlParser();
  try {
    final document = xamlParser.parse(source, uri: sourceFile.uri);
    stdout.writeln('Parsed ${document.root.qualifiedName}');
    if (results['dump-ast'] == true) {
      _dumpNode(document.root, 0);
    }
  } on XmlParserException catch (error) {
    stderr.writeln('Failed to parse $inputPath: $error');
    exitCode = 65;
  } catch (error, stackTrace) {
    stderr.writeln('Unexpected error: $error');
    stderr.writeln(stackTrace);
    exitCode = 70;
  }
}

void _printUsage(ArgParser parser, String? message) {
  if (message != null) {
    stderr.writeln(message);
  }
  stderr.writeln('Usage: dart run dart2xaml --input path/to/page.xaml');
  stderr.writeln(parser.usage);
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
