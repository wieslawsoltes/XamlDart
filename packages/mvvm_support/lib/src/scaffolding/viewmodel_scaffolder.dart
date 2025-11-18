import 'dart:io';

import '../models/viewmodel_descriptor.dart';
import '../templates/viewmodel_template.dart';

class ViewModelScaffolder {
  ViewModelScaffolder({ViewModelTemplate? template})
      : _template = template ?? const ViewModelTemplate();

  final ViewModelTemplate _template;

  Future<File> scaffold({
    required ViewModelDescriptor descriptor,
    required Directory outputDir,
  }) async {
    final contents = _template.render(descriptor);
    final file = File(
      '${outputDir.path}/${_snakeCase(descriptor.name)}.dart',
    );
    await file.create(recursive: true);
    return file.writeAsString(contents);
  }

  String _snakeCase(String input) {
    return input.replaceAllMapped(
      RegExp('([a-z0-9])([A-Z])'),
      (match) => '${match.group(1)}_${match.group(2)}',
    ).toLowerCase();
  }
}
