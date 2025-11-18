import 'package:flutter/material.dart';
import 'package:xaml_editor/xaml_editor.dart';

class BindingInspectorSheet extends StatelessWidget {
  const BindingInspectorSheet({
    super.key,
    required this.selection,
    required this.documentState,
  });

  final SelectionState selection;
  final DocumentState documentState;

  @override
  Widget build(BuildContext context) {
    final inspection = selection.primaryId == null
        ? null
        : documentState.inspect(selection.primaryId!);

    return DraggableScrollableSheet(
      maxChildSize: 0.9,
      initialChildSize: 0.6,
      minChildSize: 0.4,
      expand: false,
      builder: (context, controller) {
        if (inspection == null) {
          return const Center(child: Text('Select a node to inspect bindings.'));
        }
        final bindings = inspection.properties.entries
            .where((entry) => entry.value.contains('{Binding'))
            .toList();
        return Material(
          elevation: 12,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          child: Column(
            children: [
              const SizedBox(height: 12),
              Container(
                width: 80,
                height: 4,
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.outline,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                '${inspection.displayName} Bindings',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              Expanded(
                child: ListView.builder(
                  controller: controller,
                  itemCount: bindings.length,
                  itemBuilder: (context, index) {
                    final entry = bindings[index];
                    return ListTile(
                      leading: const Icon(Icons.link),
                      title: Text(entry.key),
                      subtitle: Text(entry.value),
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
