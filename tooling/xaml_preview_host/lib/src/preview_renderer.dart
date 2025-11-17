import 'package:flutter/material.dart';
import 'package:xaml_runtime/runtime.dart';

import 'preview_controller.dart';

class PreviewRenderer extends StatelessWidget {
  const PreviewRenderer({
    super.key,
    required this.controller,
  });

  final PreviewController controller;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final error = controller.errorMessage;
        if (error != null) {
          return _ErrorPane(
            message: error,
            diagnostics: controller.diagnostics,
          );
        }
        final document = controller.document;
        if (document == null) {
          return const _EmptyState();
        }
        final child = BindingScope(
          vm: controller.viewModel,
          adapter: controller.bindingAdapter,
          child: controller.widgetFactory.build(
            document.root,
            context,
            controller.viewModel,
            controller.bindingAdapter,
          ),
        );
        return Stack(
          children: [
            Positioned.fill(
              child: DecoratedBox(
                decoration: const BoxDecoration(color: Colors.black12),
                child: child,
              ),
            ),
            Positioned(
              left: 16,
              bottom: 16,
              child: _StatusChip(controller: controller),
            ),
          ],
        );
      },
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.preview, size: 48),
          const SizedBox(height: 12),
          Text(
            'Waiting for XAML document...',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          Text(
            'Save a .xaml file in your workspace to refresh the preview.',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ],
      ),
    );
  }
}

class _ErrorPane extends StatelessWidget {
  const _ErrorPane({
    required this.message,
    required this.diagnostics,
  });

  final String message;
  final List<Map<String, Object?>> diagnostics;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 600),
        child: Card(
          elevation: 4,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Preview error',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 8),
                Text(
                  message,
                  style: Theme.of(context)
                      .textTheme
                      .bodyLarge
                      ?.copyWith(color: Theme.of(context).colorScheme.error),
                ),
                if (diagnostics.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text(
                    'Diagnostics',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 4),
                  ...diagnostics.map(
                    (entry) => Text(
                      '- ${entry['message'] ?? entry['code'] ?? entry.toString()}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.controller});

  final PreviewController controller;

  @override
  Widget build(BuildContext context) {
    final duration = controller.lastRenderDuration;
    final label = controller.documentLabel ?? 'Live preview';
    final durationText =
        duration == null ? '' : ' • ${duration.inMilliseconds}ms';
    final chipColor = Theme.of(context)
        .colorScheme
        .surface
        .withValues(alpha: 0.9);
    return Chip(
      label: Text('$label$durationText'),
      backgroundColor: chipColor,
    );
  }
}
