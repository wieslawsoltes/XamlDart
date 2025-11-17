import 'package:dart2xaml/dart2xaml.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'src/preview_controller.dart';
import 'src/preview_messenger.dart';
import 'src/preview_renderer.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final baseRegistry = await _loadDefaultRegistry();
  final controller = PreviewController(baseRegistry: baseRegistry);
  final messenger = PreviewMessenger(controller)..initialize();
  runApp(PreviewApp(
    controller: controller,
    messenger: messenger,
  ));
}

Future<WidgetRegistry> _loadDefaultRegistry() async {
  final contents = await rootBundle.loadString('assets/default_registry.json');
  return WidgetRegistry.fromJson(contents);
}

class PreviewApp extends StatefulWidget {
  const PreviewApp({
    super.key,
    required this.controller,
    required this.messenger,
  });

  final PreviewController controller;
  final PreviewMessenger messenger;

  @override
  State<PreviewApp> createState() => _PreviewAppState();
}

class _PreviewAppState extends State<PreviewApp> {
  @override
  void dispose() {
    widget.messenger.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        return MaterialApp(
          debugShowCheckedModeBanner: false,
          title: 'Xaml Preview Host',
          theme: ThemeData(
            colorSchemeSeed: const Color(0xFF3367D6),
            brightness: Brightness.light,
            useMaterial3: true,
          ),
          darkTheme: ThemeData(
            colorSchemeSeed: const Color(0xFF90CAF9),
            brightness: Brightness.dark,
            useMaterial3: true,
          ),
          themeMode: widget.controller.themeMode,
          home: Builder(
            builder: (homeContext) {
              final colorScheme = Theme.of(homeContext).colorScheme;
              final surface = colorScheme.surfaceContainerHighest;
              final toned = surface.withValues(alpha: 0.92);
              return Scaffold(
                backgroundColor: toned,
                body: SafeArea(
                  child: PreviewRenderer(controller: widget.controller),
                ),
              );
            },
          ),
        );
      },
    );
  }
}
