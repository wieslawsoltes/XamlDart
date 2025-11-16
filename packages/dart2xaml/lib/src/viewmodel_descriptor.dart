/// Describes ViewModel bindings that the adapter generator consumes.
library;

class ViewModelDescriptor {
  const ViewModelDescriptor({
    required this.className,
    required this.adapterClassName,
    this.dataType,
    this.imports = const [],
    this.listenables = const [],
    this.values = const [],
    this.commands = const [],
    this.wireCommands = const [],
    this.runtimeImport = 'package:xaml_runtime/runtime.dart',
  });

  final String className;
  final String adapterClassName;
  final String? dataType;
  final List<String> imports;
  final List<ViewModelListenableDescriptor> listenables;
  final List<ViewModelValueDescriptor> values;
  final List<ViewModelCommandDescriptor> commands;
  final List<ViewModelWireDescriptor> wireCommands;
  final String runtimeImport;

  bool get hasWireCommands => wireCommands.isNotEmpty;
}

class ViewModelListenableDescriptor {
  const ViewModelListenableDescriptor({
    required this.path,
    required this.expression,
    required this.valueType,
  });

  final String path;
  final String expression;
  final String valueType;
}

class ViewModelValueDescriptor {
  const ViewModelValueDescriptor({
    required this.path,
    required this.getterExpression,
    required this.valueType,
    this.setterExpression,
  });

  final String path;
  final String getterExpression;
  final String? setterExpression;
  final String valueType;

  bool get hasSetter => setterExpression != null;
}

class ViewModelCommandDescriptor {
  const ViewModelCommandDescriptor({
    required this.name,
    required this.expression,
  });

  final String name;
  final String expression;
}

class ViewModelWireDescriptor {
  const ViewModelWireDescriptor({
    required this.name,
  });

  final String name;
}
