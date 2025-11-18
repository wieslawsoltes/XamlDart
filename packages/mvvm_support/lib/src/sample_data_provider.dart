import 'package:riverpod/riverpod.dart';

class SampleData {
  const SampleData({required this.name, required this.values});

  factory SampleData.fromJson(Map<String, Object?> json) => SampleData(
    name: json['name'] as String? ?? 'sample',
    values: Map<String, Object?>.from(json['values'] as Map? ?? const {}),
  );

  final String name;
  final Map<String, Object?> values;
}

final sampleDataProvider = FutureProvider.family<SampleData, Uri>((
  ref,
  uri,
) async {
  // Placeholder: load sample JSON; in Phase 5+ we will hook up runtime bridge.
  return SampleData(
    name: uri.pathSegments.isEmpty ? 'default' : uri.pathSegments.last,
    values: const {},
  );
});
