import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:runtime_bridge/runtime_bridge.dart';
import 'package:xaml_editor/xaml_editor.dart';

import 'stories/basic_story.dart';

final galleryStoryProvider = FutureProvider<GalleryStory>((ref) async {
  final story = await GalleryStory.fromAsset('assets/stories/basic_story.json');
  await ref.read(documentServiceProvider.notifier).loadFromText(story.xaml);
  return story;
});

void main() {
  runApp(const ProviderScope(child: WidgetGalleryApp()));
}

class WidgetGalleryApp extends StatelessWidget {
  const WidgetGalleryApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Widget Gallery',
      theme: ThemeData(useMaterial3: true),
      home: const GalleryHomePage(),
    );
  }
}

class GalleryHomePage extends ConsumerWidget {
  const GalleryHomePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final docState = ref.watch(documentServiceProvider);
    final snapshot = docState.snapshot;
    final story = ref.watch(galleryStoryProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Widget Gallery'),
        actions: [
          IconButton(
            icon: const Icon(Icons.description),
            onPressed: () => ref
                .read(documentServiceProvider.notifier)
                .loadFromText('<StackPanel></StackPanel>'),
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            story.when(
              data: (value) => Text(
                value.title,
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              error: (err, _) => Text('Failed to load story: $err'),
              loading: () => const LinearProgressIndicator(),
            ),
            const SizedBox(height: 24),
            Expanded(child: RuntimePreview(snapshot: snapshot)),
          ],
        ),
      ),
    );
  }
}
