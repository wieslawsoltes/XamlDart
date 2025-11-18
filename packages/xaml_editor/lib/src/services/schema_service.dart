import 'package:dart2xaml/dart2xaml.dart';
import 'package:meta/meta.dart';
import 'package:riverpod/riverpod.dart';

@immutable
class SchemaState {
  const SchemaState({this.registry});

  final WidgetRegistry? registry;
  bool get hasRegistry => registry != null;
}

class SchemaService extends StateNotifier<SchemaState> {
  SchemaService() : super(const SchemaState());

  void setRegistry(WidgetRegistry registry) {
    state = SchemaState(registry: registry);
  }

  Future<void> loadRegistryFromJson(
    String jsonSource, {
    Uri? relativeTo,
  }) async {
    final registry = WidgetRegistry.fromJson(
      jsonSource,
      relativeTo: relativeTo,
    );
    setRegistry(registry);
  }

  void clear() => state = const SchemaState();
}

final schemaServiceProvider = StateNotifierProvider<SchemaService, SchemaState>(
  (ref) => SchemaService(),
);

final widgetRegistryProvider = Provider<WidgetRegistry?>(
  (ref) => ref.watch(schemaServiceProvider).registry,
);
