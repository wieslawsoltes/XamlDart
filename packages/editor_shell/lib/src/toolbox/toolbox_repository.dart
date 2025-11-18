import 'package:dart2xaml/dart2xaml.dart' as dart2xaml;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:xaml_editor/xaml_editor.dart';

import 'toolbox_models.dart';

class ToolboxCatalog {
  const ToolboxCatalog(this.items);

  final List<ToolboxItem> items;

  Iterable<ToolboxItem> itemsForCategory(ToolboxCategoryKind category) =>
      items.where((item) => item.category == category);
}

class ToolboxRepository {
  const ToolboxRepository();

  ToolboxCatalog loadCatalog(dart2xaml.WidgetRegistry? registry) {
    if (registry == null) {
      return const ToolboxCatalog(_defaultToolboxItems);
    }
    final mapped = _mapRegistryToItems(registry);
    if (mapped.isEmpty) {
      return const ToolboxCatalog(_defaultToolboxItems);
    }
    return ToolboxCatalog(mapped);
  }
}

final toolboxCatalogProvider = Provider<ToolboxCatalog>(
  (ref) {
    final registry = ref.watch(widgetRegistryProvider);
    return const ToolboxRepository().loadCatalog(registry);
  },
);

List<ToolboxItem> _mapRegistryToItems(dart2xaml.WidgetRegistry registry) {
  final items = registry.entries
      .map((entry) => _toToolboxItem(registry, entry))
      .toList(growable: false)
    ..sort(
      (a, b) => a.displayName.toLowerCase().compareTo(
            b.displayName.toLowerCase(),
          ),
    );
  return items;
}

ToolboxItem _toToolboxItem(
  dart2xaml.WidgetRegistry registry,
  dart2xaml.WidgetRegistryEntry entry,
) {
  final metadata = entry.metadata;
  final category = _categorizeWidget(metadata);
  final qualifiedId = dart2xaml.WidgetRegistry.qualifiedName(
    entry.namespaceUri,
    metadata.tagName,
  );
  final qualifiedTag =
      _qualifiedTagName(registry, entry.namespaceUri, metadata.tagName);
  final badges = _buildBadges(metadata, category);

  return ToolboxItem(
    id: qualifiedId,
    displayName: metadata.tagName,
    description: '${metadata.dartClass} · ${metadata.importUri}',
    icon: category.icon,
    category: category,
    snippet: metadata.canAcceptChildren
        ? '<$qualifiedTag>\n  \n</$qualifiedTag>\n'
        : '<$qualifiedTag />\n',
    tags: _buildTags(metadata),
    badges: badges,
  );
}

List<String> _buildTags(dart2xaml.WidgetMetadata metadata) {
  final tags = <String>[
    metadata.tagName,
    metadata.dartClass,
    metadata.importUri,
  ];
  tags.addAll(metadata.properties.keys);
  tags.addAll(metadata.attachedProperties.keys);
  return tags;
}

List<ToolboxBadge> _buildBadges(
  dart2xaml.WidgetMetadata metadata,
  ToolboxCategoryKind category,
) {
  final name = metadata.tagName.toLowerCase();
  final badges = <ToolboxBadge>[];

  if (!metadata.constFriendly) {
    badges.add(ToolboxBadge.stateful);
  }
  final asyncHint = _containsAny(name, _asyncKeywords) ||
      metadata.properties.values.any(
        (prop) {
          final type = prop.type.toLowerCase();
          return _asyncTypeHints.any(type.contains);
        },
      );
  if (asyncHint) {
    badges.add(ToolboxBadge.async);
  }
  final dataHint = category == ToolboxCategoryKind.data ||
      _containsAny(name, _dataBadgesKeywords) ||
      metadata.properties.values.any(
        (prop) {
          final lower = prop.name.toLowerCase();
          return lower.contains('items') ||
              lower.contains('data') ||
              prop.type.toLowerCase().contains('list') ||
              prop.type.toLowerCase().contains('iterable');
        },
      );
  if (dataHint) {
    badges.add(ToolboxBadge.dataBound);
  }
  return badges;
}

ToolboxCategoryKind _categorizeWidget(dart2xaml.WidgetMetadata metadata) {
  final name = metadata.tagName.toLowerCase();
  if (_containsAny(name, _layoutKeywords)) {
    return ToolboxCategoryKind.layout;
  }
  if (_containsAny(name, _mediaKeywords)) {
    return ToolboxCategoryKind.media;
  }
  if (_containsAny(name, _dataKeywords)) {
    return ToolboxCategoryKind.data;
  }
  return ToolboxCategoryKind.controls;
}

bool _containsAny(String source, Iterable<String> keywords) {
  for (final keyword in keywords) {
    if (source.contains(keyword)) {
      return true;
    }
  }
  return false;
}

String _qualifiedTagName(
  dart2xaml.WidgetRegistry registry,
  String namespaceUri,
  String tag,
) {
  final namespace = registry.namespaces.firstWhere(
    (ns) => ns.uri == namespaceUri,
    orElse: () => const dart2xaml.WidgetNamespace(
      prefix: '',
      uri: '',
      importUri: '',
    ),
  );
  if (namespace.prefix.isEmpty) {
    return tag;
  }
  return '${namespace.prefix}:$tag';
}

const _layoutKeywords = <String>{
  'column',
  'row',
  'stack',
  'stackpanel',
  'grid',
  'wrap',
  'flex',
  'layout',
  'scaffold',
  'listbody',
  'sliver',
  'scroll',
  'container',
  'box',
  'padding',
  'align',
  'center',
  'expanded',
  'flexible',
  'positioned',
  'pageview',
  'tab',
  'constrainedbox',
  'sizedbox',
};

const _mediaKeywords = <String>{
  'image',
  'icon',
  'video',
  'audio',
  'picture',
  'photo',
  'avatar',
  'camera',
  'color',
  'gradient',
  'clip',
  'hero',
};

const _dataKeywords = <String>{
  'list',
  'grid',
  'table',
  'data',
  'form',
  'sliver',
  'builder',
  'future',
  'stream',
  'async',
  'graph',
  'chart',
  'refresh',
  'autocomplete',
  'dropdown',
};

const _dataBadgesKeywords = <String>{
  'source',
  'items',
  'data',
};

const _asyncKeywords = <String>{
  'future',
  'stream',
  'async',
};

const _asyncTypeHints = <String>{
  'future',
  'stream',
  'async',
};

const List<ToolboxItem> _defaultToolboxItems = <ToolboxItem>[
  ToolboxItem(
    id: 'column',
    displayName: 'Column',
    description: 'Vertical stack layout with spacing and alignment controls.',
    icon: Icons.view_column,
    category: ToolboxCategoryKind.layout,
    tags: ['layout', 'stack', 'vertical'],
    badges: <ToolboxBadge>[ToolboxBadge.stateful],
    snippet: '<Column Spacing="12"/>\n',
  ),
  ToolboxItem(
    id: 'row',
    displayName: 'Row',
    description: 'Horizontal arrangement for buttons or badges.',
    icon: Icons.view_stream_outlined,
    category: ToolboxCategoryKind.layout,
    tags: ['layout', 'horizontal', 'flex'],
    snippet: '<Row Spacing="8"/>\n',
  ),
  ToolboxItem(
    id: 'stack',
    displayName: 'Stack',
    description: 'Absolute overlay layout for badges or hero images.',
    icon: Icons.layers_outlined,
    category: ToolboxCategoryKind.layout,
    tags: ['layout', 'overlay'],
    snippet: '<Stack/>\n',
  ),
  ToolboxItem(
    id: 'grid',
    displayName: 'Grid',
    description: 'Responsive grid with columns, rows, and gap controls.',
    icon: Icons.grid_view,
    category: ToolboxCategoryKind.layout,
    badges: <ToolboxBadge>[ToolboxBadge.dataBound],
    tags: ['layout', 'grid'],
    snippet: '<Grid ColumnSpacing="12" RowSpacing="12"/>\n',
  ),
  ToolboxItem(
    id: 'list-view',
    displayName: 'ListView',
    description: 'Scrollable list bound to sample data or runtime collections.',
    icon: Icons.list,
    category: ToolboxCategoryKind.data,
    badges: <ToolboxBadge>[ToolboxBadge.async, ToolboxBadge.dataBound],
    tags: ['data', 'scroll', 'async'],
    snippet:
        '<ListView ItemsSource="{Binding Items}" IsAsync="True" Padding="12"/>\n',
    origin: ToolboxItemOrigin.dataSource,
  ),
  ToolboxItem(
    id: 'future-builder',
    displayName: 'FutureBuilder',
    description:
        'Bridge async ViewModel commands to loading/success/error templates.',
    icon: Icons.hourglass_bottom_outlined,
    category: ToolboxCategoryKind.data,
    badges: <ToolboxBadge>[ToolboxBadge.async],
    tags: ['async', 'future', 'loading'],
    snippet: '<FutureBuilder Command="LoadProducts"/>\n',
    origin: ToolboxItemOrigin.dataSource,
  ),
  ToolboxItem(
    id: 'button',
    displayName: 'Button',
    description: 'Primary call-to-action with icon/label and command binding.',
    icon: Icons.smart_button_outlined,
    category: ToolboxCategoryKind.controls,
    tags: ['button', 'cta'],
    badges: <ToolboxBadge>[ToolboxBadge.dataBound],
    snippet:
        '<Button Content="Action" Command="{Binding Submit}" Width="160"/>\n',
  ),
  ToolboxItem(
    id: 'text-box',
    displayName: 'TextBox',
    description: 'Single-line text input with validation state.',
    icon: Icons.input,
    category: ToolboxCategoryKind.controls,
    tags: ['text', 'input', 'validation'],
    badges: <ToolboxBadge>[ToolboxBadge.dataBound, ToolboxBadge.stateful],
    snippet:
        '<TextBox Header="Name" Text="{Binding CustomerName}" PlaceholderText="Jane Doe"/>\n',
  ),
  ToolboxItem(
    id: 'toggle-switch',
    displayName: 'ToggleSwitch',
    description: 'Binary state switch with animation + accessible semantics.',
    icon: Icons.toggle_on_outlined,
    category: ToolboxCategoryKind.controls,
    badges: <ToolboxBadge>[ToolboxBadge.stateful],
    tags: ['toggle', 'switch', 'input'],
    snippet: '<ToggleSwitch IsOn="{Binding IsEnabled}"/>\n',
  ),
  ToolboxItem(
    id: 'slider',
    displayName: 'Slider',
    description: 'Continuous slider with value binding and tick marks.',
    icon: Icons.linear_scale,
    category: ToolboxCategoryKind.controls,
    badges: <ToolboxBadge>[ToolboxBadge.stateful],
    tags: ['input', 'slider'],
    snippet: '<Slider Minimum="0" Maximum="100" Value="{Binding Progress}"/>\n',
  ),
  ToolboxItem(
    id: 'image',
    displayName: 'Image',
    description: 'Raster or vector image with fit, alignment, and overlays.',
    icon: Icons.image,
    category: ToolboxCategoryKind.media,
    tags: ['media', 'image'],
    snippet: '<Image Source="assets/banner.png" Stretch="UniformToFill"/>\n',
  ),
  ToolboxItem(
    id: 'icon',
    displayName: 'Icon',
    description: 'Material icon glyph with configurable size and color.',
    icon: Icons.star_outline,
    category: ToolboxCategoryKind.media,
    tags: ['icon', 'glyph'],
    snippet: '<Icon Data="FluentIcons.Star" Size="20"/>\n',
  ),
  ToolboxItem(
    id: 'video',
    displayName: 'VideoPlayer',
    description: 'Embedded looping video for hero sections.',
    icon: Icons.smart_display_outlined,
    category: ToolboxCategoryKind.media,
    tags: ['video', 'media'],
    badges: <ToolboxBadge>[ToolboxBadge.async],
    snippet: '<VideoPlayer Source="assets/promo.mp4" AutoPlay="True"/>\n',
  ),
  ToolboxItem(
    id: 'custom-primary-cta',
    displayName: 'Primary CTA',
    description: 'Custom button with gradient background and icon.',
    icon: Icons.rocket_launch_outlined,
    category: ToolboxCategoryKind.customComponents,
    tags: ['custom', 'cta'],
    snippet: '<Custom:PrimaryCta Text="Start Trial"/>\n',
    origin: ToolboxItemOrigin.customComponent,
  ),
  ToolboxItem(
    id: 'custom-product-card',
    displayName: 'Product Card',
    description: 'Templated layout that binds image, title, price, and badge.',
    icon: Icons.shopping_bag_outlined,
    category: ToolboxCategoryKind.customComponents,
    tags: ['custom', 'commerce'],
    badges: <ToolboxBadge>[ToolboxBadge.dataBound],
    snippet: '<Custom:ProductCard Source="{Binding FeaturedProduct}"/>\n',
    origin: ToolboxItemOrigin.customComponent,
  ),
];
