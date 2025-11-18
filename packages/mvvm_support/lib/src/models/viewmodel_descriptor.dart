import 'package:meta/meta.dart';

@immutable
class ViewModelDescriptor {
  const ViewModelDescriptor({
    required this.name,
    required this.bindings,
    required this.properties,
    this.backingViewName,
  });

  final String name;
  final List<BindingDescriptor> bindings;
  final List<ViewModelProperty> properties;
  final String? backingViewName;
}

@immutable
class BindingDescriptor {
  const BindingDescriptor({
    required this.targetPath,
    required this.sourcePath,
  });

  final String targetPath;
  final String sourcePath;
}

@immutable
class ViewModelProperty {
  const ViewModelProperty({
    required this.name,
    required this.type,
    this.isMutable = false,
    this.initialValue,
  });

  final String name;
  final String type;
  final bool isMutable;
  final String? initialValue;
}
