import 'package:meta/meta.dart';

/// Describes which workspace a layout should be persisted against.
@immutable
class WorkspaceLayoutScope {
  const WorkspaceLayoutScope({
    required this.userId,
    required this.projectId,
  });

  final String userId;
  final String projectId;

  static const WorkspaceLayoutScope localFallback = WorkspaceLayoutScope(
    userId: 'local',
    projectId: 'default',
  );

  String get storageKey => '$userId::$projectId';
}

@immutable
class WorkspaceLayoutState {
  const WorkspaceLayoutState({
    this.toolboxWidth = 320,
    this.inspectorWidth = 360,
    this.canvasPreviewRatio = 0.65,
    this.bindingPanelRatio = 0.55,
  });

  final double toolboxWidth;
  final double inspectorWidth;
  final double canvasPreviewRatio;
  final double bindingPanelRatio;

  static const double minToolboxWidth = 220;
  static const double maxToolboxWidth = 520;
  static const double minInspectorWidth = 260;
  static const double maxInspectorWidth = 560;
  static const double minPaneFraction = 0.2;
  static const double maxPaneFraction = 0.8;

  WorkspaceLayoutState copyWith({
    double? toolboxWidth,
    double? inspectorWidth,
    double? canvasPreviewRatio,
    double? bindingPanelRatio,
  }) {
    return WorkspaceLayoutState(
      toolboxWidth: _clamp(
        toolboxWidth ?? this.toolboxWidth,
        minToolboxWidth,
        maxToolboxWidth,
      ),
      inspectorWidth: _clamp(
        inspectorWidth ?? this.inspectorWidth,
        minInspectorWidth,
        maxInspectorWidth,
      ),
      canvasPreviewRatio: _clamp(
        canvasPreviewRatio ?? this.canvasPreviewRatio,
        minPaneFraction,
        maxPaneFraction,
      ),
      bindingPanelRatio: _clamp(
        bindingPanelRatio ?? this.bindingPanelRatio,
        minPaneFraction,
        maxPaneFraction,
      ),
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'toolboxWidth': toolboxWidth,
        'inspectorWidth': inspectorWidth,
        'canvasPreviewRatio': canvasPreviewRatio,
        'bindingPanelRatio': bindingPanelRatio,
      };

  factory WorkspaceLayoutState.fromJson(Map<String, dynamic> json) {
    return WorkspaceLayoutState(
      toolboxWidth: (json['toolboxWidth'] as num?)?.toDouble() ?? 320,
      inspectorWidth: (json['inspectorWidth'] as num?)?.toDouble() ?? 360,
      canvasPreviewRatio:
          (json['canvasPreviewRatio'] as num?)?.toDouble() ?? 0.65,
      bindingPanelRatio:
          (json['bindingPanelRatio'] as num?)?.toDouble() ?? 0.55,
    );
  }

  WorkspaceLayoutState withSanitizedBounds() => copyWith();

  @override
  int get hashCode => Object.hash(
        toolboxWidth,
        inspectorWidth,
        canvasPreviewRatio,
        bindingPanelRatio,
      );

  @override
  bool operator ==(Object other) {
    return other is WorkspaceLayoutState &&
        other.toolboxWidth == toolboxWidth &&
        other.inspectorWidth == inspectorWidth &&
        other.canvasPreviewRatio == canvasPreviewRatio &&
        other.bindingPanelRatio == bindingPanelRatio;
  }

  static double _clamp(double value, double min, double max) {
    if (value.isNaN || value.isInfinite) {
      return min;
    }
    if (value < min) {
      return min;
    }
    if (value > max) {
      return max;
    }
    return value;
  }
}
