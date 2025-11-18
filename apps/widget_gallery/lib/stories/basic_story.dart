import 'dart:convert';
import 'package:flutter/services.dart' show rootBundle;

class GalleryStory {
  const GalleryStory({
    required this.id,
    required this.title,
    required this.description,
    required this.xaml,
  });

  final String id;
  final String title;
  final String description;
  final String xaml;

  static Future<GalleryStory> fromAsset(String assetPath) async {
    final raw = await rootBundle.loadString(assetPath);
    final data = json.decode(raw) as Map<String, Object?>;
    return GalleryStory(
      id: data['id'] as String,
      title: data['title'] as String,
      description: data['description'] as String,
      xaml: data['xaml'] as String,
    );
  }
}
