import 'package:flutter/material.dart';

/// A draggable splitter used to resize two adjacent panes.
class WorkspaceDivider extends StatelessWidget {
  const WorkspaceDivider({
    super.key,
    required this.axis,
    required this.onDragUpdate,
  });

  final Axis axis;
  final ValueChanged<double> onDragUpdate;

  static const double _thickness = 10;

  @override
  Widget build(BuildContext context) {
    final cursor = axis == Axis.vertical
        ? SystemMouseCursors.resizeColumn
        : SystemMouseCursors.resizeRow;
    final dividerColor =
        Theme.of(context).colorScheme.outlineVariant.withOpacity(0.4);

    return MouseRegion(
      cursor: cursor,
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onPanUpdate: (details) {
          final delta =
              axis == Axis.vertical ? details.delta.dx : details.delta.dy;
          onDragUpdate(delta);
        },
        child: Container(
          width: axis == Axis.vertical ? _thickness : null,
          height: axis == Axis.horizontal ? _thickness : null,
          child: CustomPaint(
            painter: _WorkspaceDividerPainter(
              axis: axis,
              color: dividerColor,
            ),
          ),
        ),
      ),
    );
  }
}

class _WorkspaceDividerPainter extends CustomPainter {
  _WorkspaceDividerPainter({
    required this.axis,
    required this.color,
  });

  final Axis axis;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    const indicatorLength = 32.0;
    const indicatorThickness = 2.0;
    final rectColor = color.withOpacity(0.15);
    final backgroundPaint = Paint()..color = rectColor;
    canvas.drawRect(Offset.zero & size, backgroundPaint);

    if (axis == Axis.vertical) {
      final dx = size.width / 2 - indicatorThickness / 2;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(
            dx,
            size.height / 2 - indicatorLength / 2,
            indicatorThickness,
            indicatorLength,
          ),
          const Radius.circular(2),
        ),
        paint,
      );
    } else {
      final dy = size.height / 2 - indicatorThickness / 2;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(
            size.width / 2 - indicatorLength / 2,
            dy,
            indicatorLength,
            indicatorThickness,
          ),
          const Radius.circular(2),
        ),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_WorkspaceDividerPainter oldDelegate) {
    return axis != oldDelegate.axis || color != oldDelegate.color;
  }
}
