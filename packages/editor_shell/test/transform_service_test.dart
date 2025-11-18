import 'package:editor_shell/src/canvas/transform_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('CanvasTransformService', () {
    test('applies move command and records history', () {
      final service = CanvasTransformService();

      service.applyTransform(
        CanvasTransformCommand(
          type: CanvasTransformType.move,
          targetId: 'node1',
          offset: const Offset(5, -3),
        ),
      );

      expect(service.value.appliedTransforms, hasLength(1));
      expect(service.history.single, contains('node1'));
    });

    test('reset clears transforms and history', () {
      final service = CanvasTransformService();
      service.applyTransform(
        CanvasTransformCommand(
          type: CanvasTransformType.rotate,
          targetId: 'node1',
          rotationDeltaDegrees: 15,
        ),
      );
      expect(service.value.appliedTransforms, isNotEmpty);
      service.reset();
      expect(service.value.appliedTransforms, isEmpty);
    });
  });
}
