import 'package:editor_shell/editor_shell.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:xaml_editor/xaml_editor.dart';

void main() {
  runApp(const ProviderScope(child: EditorRootApp()));
}

class EditorRootApp extends ConsumerWidget {
  const EditorRootApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp(
      title: 'XamlDart Editor',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.blue),
        useMaterial3: true,
      ),
      home: const EditorAppShell(),
    );
  }
}
