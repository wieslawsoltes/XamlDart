import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:xaml_editor/xaml_editor.dart';

import '../toolbox/toolbox_controller.dart';
import '../toolbox/toolbox_models.dart';
import '../toolbox/toolbox_repository.dart';

class ToolboxPanel extends ConsumerStatefulWidget {
  const ToolboxPanel({
    super.key,
    required this.outline,
    required this.selection,
    required this.onSelectNode,
  });

  final List<DocumentNodeSummary> outline;
  final SelectionState selection;
  final ValueChanged<String> onSelectNode;

  @override
  ConsumerState<ToolboxPanel> createState() => _ToolboxPanelState();
}

class _ToolboxPanelState extends ConsumerState<ToolboxPanel> {
  late final TextEditingController _searchController;

  @override
  void initState() {
    super.initState();
    final initialQuery = ref.read(toolboxControllerProvider).query;
    _searchController = TextEditingController(text: initialQuery);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final toolboxState = ref.watch(toolboxControllerProvider);
    final toolboxController = ref.read(toolboxControllerProvider.notifier);
    final catalog = ref.watch(toolboxCatalogProvider);
    final filteredItems = catalog.items
        .where((item) => item.matchesQuery(toolboxState.query))
        .toList();
    final filteredMap = {
      for (final item in filteredItems) item.id: item,
    };
    final favorites = filteredItems
        .where((item) => toolboxState.favoriteIds.contains(item.id))
        .toList();
    final recents = toolboxState.recentIds
        .map(filteredMap.get)
        .where((item) => item != null)
        .cast<ToolboxItem>()
        .toList();
    final customComponents =
        filteredItems.where((item) => item.isCustomComponent).toList();

    final grouped = <ToolboxCategoryKind, List<ToolboxItem>>{};
    for (final item in filteredItems) {
      grouped.putIfAbsent(item.category, () => <ToolboxItem>[]).add(item);
    }

    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          flex: 3,
          child: Scrollbar(
            thumbVisibility: true,
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              children: [
                Text(
                  'Toolbox',
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _searchController,
                  onChanged: toolboxController.setQuery,
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.search),
                    labelText: 'Search widgets or components',
                    suffixIcon: toolboxState.query.isEmpty
                        ? null
                        : IconButton(
                            tooltip: 'Clear search',
                            icon: const Icon(Icons.clear),
                            onPressed: () {
                              _searchController.clear();
                              toolboxController.setQuery('');
                            },
                          ),
                  ),
                ),
                const SizedBox(height: 16),
                _ToolboxSection(
                  title: 'Favorites',
                  emptyPlaceholder:
                      'Star widgets you reuse often. Favorites sync per user.',
                  items: favorites,
                  toolboxController: toolboxController,
                ),
                const SizedBox(height: 12),
                _ToolboxSection(
                  title: 'Recent',
                  action: TextButton.icon(
                    onPressed: recents.isEmpty
                        ? null
                        : () => toolboxController.clearRecents(),
                    icon: const Icon(Icons.history),
                    label: const Text('Clear'),
                  ),
                  emptyPlaceholder:
                      'Recently-inserted widgets appear here for quick access.',
                  items: recents,
                  toolboxController: toolboxController,
                ),
                const SizedBox(height: 12),
                if (customComponents.isNotEmpty)
                  _ToolboxSection(
                    title: 'Custom components',
                    items: customComponents,
                    toolboxController: toolboxController,
                  ),
                if (customComponents.isNotEmpty) const SizedBox(height: 12),
                ...ToolboxCategoryKind.values
                    .where(
                  (category) =>
                      category != ToolboxCategoryKind.customComponents,
                )
                    .map(
                  (category) {
                    final items = grouped[category] ?? const <ToolboxItem>[];
                    if (items.isEmpty) {
                      return const SizedBox.shrink();
                    }
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _ToolboxCategorySection(
                        category: category,
                        items: items,
                        toolboxController: toolboxController,
                      ),
                    );
                  },
                ),
                if (filteredItems.isEmpty)
                  Text(
                    'No toolbox entries match “${toolboxState.query}”.',
                    style: theme.textTheme.bodySmall,
                  ),
              ],
            ),
          ),
        ),
        const Divider(height: 24),
        Expanded(
          flex: 2,
          child: _OutlineSection(
            outline: widget.outline,
            selection: widget.selection,
            onSelectNode: widget.onSelectNode,
          ),
        ),
      ],
    );
  }
}

class _ToolboxSection extends StatelessWidget {
  const _ToolboxSection({
    required this.title,
    required this.items,
    required this.toolboxController,
    this.emptyPlaceholder,
    this.action,
  });

  final String title;
  final List<ToolboxItem> items;
  final ToolboxController toolboxController;
  final String? emptyPlaceholder;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  title,
                  style: Theme.of(context)
                      .textTheme
                      .titleSmall
                      ?.copyWith(fontWeight: FontWeight.bold),
                ),
                const Spacer(),
                if (action != null) action!,
              ],
            ),
            const SizedBox(height: 8),
            if (items.isEmpty && emptyPlaceholder != null)
              Text(
                emptyPlaceholder!,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            if (items.isNotEmpty)
              Column(
                children: items
                    .map(
                      (item) => _ToolboxItemTile(
                        item: item,
                        toolboxController: toolboxController,
                      ),
                    )
                    .toList(),
              ),
          ],
        ),
      ),
    );
  }
}

class _OutlineSection extends StatelessWidget {
  const _OutlineSection({
    required this.outline,
    required this.selection,
    required this.onSelectNode,
  });

  final List<DocumentNodeSummary> outline;
  final SelectionState selection;
  final ValueChanged<String> onSelectNode;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(12, 8, 12, 4),
          child: Text(
            'Document Outline',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: outline.isEmpty
              ? const Center(
                  child: Text('Load or author a document to begin.'),
                )
              : Scrollbar(
                  thumbVisibility: true,
                  child: ListView.builder(
                    itemCount: outline.length,
                    itemBuilder: (context, index) {
                      final summary = outline[index];
                      final isSelected = selection.primaryId == summary.id;
                      return ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.only(
                          left: 12 + summary.depth * 12,
                          right: 12,
                        ),
                        title: Text(summary.displayName),
                        selected: isSelected,
                        onTap: () => onSelectNode(summary.id),
                      );
                    },
                  ),
                ),
        ),
      ],
    );
  }
}

class _ToolboxCategorySection extends StatelessWidget {
  const _ToolboxCategorySection({
    required this.category,
    required this.items,
    required this.toolboxController,
  });

  final ToolboxCategoryKind category;
  final List<ToolboxItem> items;
  final ToolboxController toolboxController;

  @override
  Widget build(BuildContext context) {
    return ExpansionTile(
      maintainState: true,
      initiallyExpanded: true,
      leading: Icon(category.icon),
      title: Text(category.label),
      children: items
          .map(
            (item) => _ToolboxItemTile(
              item: item,
              toolboxController: toolboxController,
            ),
          )
          .toList(),
    );
  }
}

class _ToolboxItemTile extends StatelessWidget {
  const _ToolboxItemTile({
    required this.item,
    required this.toolboxController,
  });

  final ToolboxItem item;
  final ToolboxController toolboxController;

  @override
  Widget build(BuildContext context) {
    final isFavorite = toolboxController.isFavorite(item.id);
    final theme = Theme.of(context);
    final payload = ToolboxDragPayload(
      itemId: item.id,
      displayName: item.displayName,
      category: item.category,
      snippet: item.snippet,
      origin: item.origin,
    );

    return Tooltip(
      message: '${item.description}\n\n${item.snippet.trim()}',
      textStyle: theme.textTheme.bodySmall?.copyWith(color: Colors.white),
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.85),
        borderRadius: BorderRadius.circular(8),
      ),
      padding: const EdgeInsets.all(12),
      margin: const EdgeInsets.all(4),
      preferBelow: false,
      child: InkWell(
        onTap: () => toolboxController.markUsed(item.id),
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: theme.colorScheme.primaryContainer,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  item.icon,
                  color: theme.colorScheme.onPrimaryContainer,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          item.displayName,
                          style: theme.textTheme.titleSmall,
                        ),
                        const SizedBox(width: 8),
                        if (item.origin == ToolboxItemOrigin.dataSource)
                          Chip(
                            label: const Text('Data source'),
                            visualDensity: VisualDensity.compact,
                            materialTapTargetSize:
                                MaterialTapTargetSize.shrinkWrap,
                          )
                        else if (item.isCustomComponent)
                          Chip(
                            label: const Text('Custom'),
                            visualDensity: VisualDensity.compact,
                            materialTapTargetSize:
                                MaterialTapTargetSize.shrinkWrap,
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      item.description,
                      style: theme.textTheme.bodySmall,
                    ),
                    if (item.badges.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: item.badges
                            .map(
                              (badge) => Chip(
                                label: Text(badge.label),
                                avatar: Icon(
                                  badge.icon,
                                  size: 16,
                                ),
                                visualDensity: VisualDensity.compact,
                                materialTapTargetSize:
                                    MaterialTapTargetSize.shrinkWrap,
                              ),
                            )
                            .toList(),
                      ),
                    ],
                  ],
                ),
              ),
              Column(
                children: [
                  IconButton(
                    tooltip: isFavorite
                        ? 'Remove from favorites'
                        : 'Favorite widget',
                    icon: Icon(
                      isFavorite ? Icons.star : Icons.star_border,
                      color: isFavorite
                          ? theme.colorScheme.primary
                          : theme.iconTheme.color,
                    ),
                    onPressed: () => toolboxController.toggleFavorite(item.id),
                  ),
                  const SizedBox(height: 4),
                  LongPressDraggable<ToolboxDragPayload>(
                    data: payload,
                    dragAnchorStrategy: pointerDragAnchorStrategy,
                    feedback: _ToolboxDragFeedback(item: item),
                    onDragStarted: () => toolboxController.markUsed(item.id),
                    child: const Icon(Icons.drag_indicator),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ToolboxDragFeedback extends StatelessWidget {
  const _ToolboxDragFeedback({required this.item});

  final ToolboxItem item;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: Card(
        elevation: 8,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(item.icon),
              const SizedBox(width: 8),
              Text(item.displayName),
            ],
          ),
        ),
      ),
    );
  }
}

extension _ItemLookup on Map<String, ToolboxItem> {
  ToolboxItem? get(String id) => this[id];
}
