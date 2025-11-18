import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mvvm_support/mvvm_support.dart';

void main() {
  test('scaffolds view model to target directory', () async {
    final tempDir = await Directory.systemTemp.createTemp('vm_scaffold');
    addTearDown(() => tempDir.delete(recursive: true));

    final descriptor = ViewModelDescriptor(
      name: 'SampleViewModel',
      bindings: const [],
      properties: const [
        ViewModelProperty(name: 'title', type: 'String'),
      ],
    );
    final scaffolder = ViewModelScaffolder();

    final file = await scaffolder.scaffold(
      descriptor: descriptor,
      outputDir: tempDir,
    );

    expect(await file.exists(), isTrue);
    final contents = await file.readAsString();
    expect(contents, contains('class SampleViewModel'));
  });
}
