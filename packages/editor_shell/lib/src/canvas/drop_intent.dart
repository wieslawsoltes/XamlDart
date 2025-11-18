import 'dart:math' as math;

import 'package:xaml_editor/xaml_editor.dart';

enum DropIntentOperation { insertBefore, insertAfter, addChild }

class DropIntentResult {
  const DropIntentResult({
    required this.operation,
    required this.indicatorY,
    required this.isValid,
    this.target,
  });

  final DocumentNodeSummary? target;
  final DropIntentOperation operation;
  final double indicatorY;
  final bool isValid;
}

DropIntentResult computeDropIntent({
  required List<DocumentNodeSummary> outline,
  required double localDy,
  required double surfaceHeight,
}) {
  if (outline.isEmpty || surfaceHeight <= 0) {
    final indicator = surfaceHeight <= 0 ? 0.0 : surfaceHeight / 2;
    return DropIntentResult(
      target: null,
      operation: DropIntentOperation.addChild,
      indicatorY: indicator,
      isValid: true,
    );
  }

  final clampedDy = localDy.clamp(0.0, surfaceHeight);
  final itemHeight = surfaceHeight / outline.length;
  final index = math.min(
    outline.length - 1,
    math.max(0, (clampedDy ~/ itemHeight).toInt()),
  );
  final summary = outline[index];
  final localWithinItem = clampedDy - (index * itemHeight);
  final ratioWithinItem = itemHeight == 0 ? 0 : localWithinItem / itemHeight;

  DropIntentOperation operation;
  if (ratioWithinItem < 0.25) {
    operation = DropIntentOperation.insertBefore;
  } else if (ratioWithinItem > 0.75) {
    operation = DropIntentOperation.insertAfter;
  } else {
    operation = DropIntentOperation.addChild;
  }

  double indicatorY;
  if (operation == DropIntentOperation.insertAfter) {
    indicatorY = (index + 1) * itemHeight;
  } else if (operation == DropIntentOperation.insertBefore) {
    indicatorY = index * itemHeight;
  } else {
    indicatorY = index * itemHeight + itemHeight / 2;
  }
  indicatorY = indicatorY.clamp(0, surfaceHeight);

  var isValid = true;
  if (operation == DropIntentOperation.addChild &&
      summary.kind == DocumentNodeKind.propertyElement) {
    isValid = false;
  }

  return DropIntentResult(
    target: summary,
    operation: operation,
    indicatorY: indicatorY,
    isValid: isValid,
  );
}
