import 'package:flutter/material.dart';
import 'package:meta/meta.dart';

enum ToolboxCategoryKind {
  layout,
  controls,
  media,
  data,
  customComponents,
}

extension ToolboxCategoryMetadata on ToolboxCategoryKind {
  String get label {
    switch (this) {
      case ToolboxCategoryKind.layout:
        return 'Layout';
      case ToolboxCategoryKind.controls:
        return 'Controls';
      case ToolboxCategoryKind.media:
        return 'Media';
      case ToolboxCategoryKind.data:
        return 'Data & async';
      case ToolboxCategoryKind.customComponents:
        return 'Custom components';
    }
  }

  IconData get icon {
    switch (this) {
      case ToolboxCategoryKind.layout:
        return Icons.view_agenda_outlined;
      case ToolboxCategoryKind.controls:
        return Icons.tune;
      case ToolboxCategoryKind.media:
        return Icons.image_outlined;
      case ToolboxCategoryKind.data:
        return Icons.storage_outlined;
      case ToolboxCategoryKind.customComponents:
        return Icons.auto_awesome;
    }
  }
}

enum ToolboxBadge {
  stateful,
  async,
  dataBound,
}

extension ToolboxBadgeInfo on ToolboxBadge {
  IconData get icon {
    switch (this) {
      case ToolboxBadge.stateful:
        return Icons.bolt;
      case ToolboxBadge.async:
        return Icons.cloud_sync_outlined;
      case ToolboxBadge.dataBound:
        return Icons.data_object;
    }
  }

  String get label {
    switch (this) {
      case ToolboxBadge.stateful:
        return 'Stateful';
      case ToolboxBadge.async:
        return 'Async';
      case ToolboxBadge.dataBound:
        return 'Data-bound';
    }
  }
}

@immutable
class ToolboxItem {
  const ToolboxItem({
    required this.id,
    required this.displayName,
    required this.description,
    required this.icon,
    required this.category,
    required this.snippet,
    this.badges = const <ToolboxBadge>[],
    this.tags = const <String>[],
    this.origin = ToolboxItemOrigin.coreWidget,
  });

  final String id;
  final String displayName;
  final String description;
  final IconData icon;
  final ToolboxCategoryKind category;
  final List<ToolboxBadge> badges;
  final List<String> tags;
  final String snippet;
  final ToolboxItemOrigin origin;

  bool get isCustomComponent =>
      origin == ToolboxItemOrigin.customComponent &&
      category == ToolboxCategoryKind.customComponents;

  bool matchesQuery(String query) {
    if (query.isEmpty) {
      return true;
    }
    final normalizedQuery = query.toLowerCase();
    final searchable = <String>[
      displayName,
      description,
      ...tags,
    ].join(' ').toLowerCase();
    return searchable.contains(normalizedQuery);
  }
}

enum ToolboxItemOrigin {
  coreWidget,
  customComponent,
  dataSource,
}

@immutable
class ToolboxDragPayload {
  const ToolboxDragPayload({
    required this.itemId,
    required this.displayName,
    required this.category,
    required this.snippet,
    required this.origin,
  });

  final String itemId;
  final String displayName;
  final ToolboxCategoryKind category;
  final String snippet;
  final ToolboxItemOrigin origin;
}
