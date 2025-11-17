import 'package:dart2xaml/dart2xaml.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:xaml_preview_host/src/preview_controller.dart';
import 'package:xaml_preview_host/src/preview_renderer.dart';

void main() {
  testWidgets('Preview renderer shows placeholder before updates',
      (tester) async {
    final registry = WidgetRegistry({});
    final controller = PreviewController(baseRegistry: registry);

    await tester.pumpWidget(
      MaterialApp(
        home: PreviewRenderer(controller: controller),
      ),
    );

    expect(find.text('Waiting for XAML document...'), findsOneWidget);
  });
}
