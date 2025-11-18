import 'package:flutter/material.dart';

enum CanvasTransformType { move, resize, rotate }

class CanvasTransformCommand {
  CanvasTransformCommand({
    required this.type,
    required this.targetId,
    this.offset = Offset.zero,
    this.sizeDelta = Size.zero,
    this.rotationDeltaDegrees = 0,
  });

  final CanvasTransformType type;
  final String targetId;
  final Offset offset;
  final Size sizeDelta;
  final double rotationDeltaDegrees;

  CanvasTransformCommand copyWith({
    CanvasTransformType? type,
    String? targetId,
    Offset? offset,
    Size? sizeDelta,
    double? rotationDeltaDegrees,
  }) {
    return CanvasTransformCommand(
      type: type ?? this.type,
      targetId: targetId ?? this.targetId,
      offset: offset ?? this.offset,
      sizeDelta: sizeDelta ?? this.sizeDelta,
      rotationDeltaDegrees: rotationDeltaDegrees ?? this.rotationDeltaDegrees,
    );
  }
}

class CanvasTransformState {
  const CanvasTransformState({
    this.appliedTransforms = const <CanvasTransformCommand>[],
  });

  final List<CanvasTransformCommand> appliedTransforms;
}

class CanvasTransformService extends ValueNotifier<CanvasTransformState> {
  CanvasTransformService() : super(const CanvasTransformState());

  final List<String> _history = <String>[];

  List<String> get history => List.unmodifiable(_history);

  void applyTransform(CanvasTransformCommand command) {
    final description = _describeCommand(command);
    _history.add(description);
    value = CanvasTransformState(
      appliedTransforms:
          List<CanvasTransformCommand>.from(value.appliedTransforms)
            ..add(command),
    );
  }

  void reset() {
    value = const CanvasTransformState();
  }

  String _describeCommand(CanvasTransformCommand command) {
    switch (command.type) {
      case CanvasTransformType.move:
        return 'Moved ${command.targetId} by '
            '${command.offset.dx.toStringAsFixed(1)}, ${command.offset.dy.toStringAsFixed(1)}';
      case CanvasTransformType.resize:
        return 'Resized ${command.targetId} by '
            '${command.sizeDelta.width.toStringAsFixed(1)}×'
            '${command.sizeDelta.height.toStringAsFixed(1)}';
      case CanvasTransformType.rotate:
        return 'Rotated ${command.targetId} by '
            '${command.rotationDeltaDegrees.toStringAsFixed(1)}°';
    }
  }
}
