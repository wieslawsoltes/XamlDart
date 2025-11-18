import 'package:flutter/material.dart';
import 'package:xaml_editor/xaml_editor.dart';

class BindingPanel extends StatefulWidget {
  const BindingPanel({
    super.key,
    required this.documentState,
    required this.selection,
  });

  final DocumentState documentState;
  final SelectionState selection;

  @override
  State<BindingPanel> createState() => _BindingPanelState();
}

class _BindingPanelState extends State<BindingPanel> {
  Map<String, bool> _sampleDataToggles = <String, bool>{};
  String? _trackedNodeId;

  @override
  void didUpdateWidget(covariant BindingPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_trackedNodeId != widget.selection.primaryId) {
      _initializeBindings();
    }
  }

  @override
  void initState() {
    super.initState();
    _initializeBindings();
  }

  void _initializeBindings() {
    final selectedId = widget.selection.primaryId;
    _trackedNodeId = selectedId;
    if (selectedId == null) {
      _sampleDataToggles = <String, bool>{};
      return;
    }
    final inspection = widget.documentState.inspect(selectedId);
    if (inspection == null) {
      _sampleDataToggles = <String, bool>{};
      return;
    }
    final bindingEntries = inspection.properties.entries
        .where((entry) => entry.value.trim().startsWith('{Binding'))
        .toList();
    _sampleDataToggles = {
      for (final entry in bindingEntries) entry.key: false,
    };
  }

  @override
  Widget build(BuildContext context) {
    final selectedId = widget.selection.primaryId;
    if (selectedId == null) {
      return const Center(
        child: Text('Select a node to inspect bindings.'),
      );
    }
    final inspection = widget.documentState.inspect(selectedId);
    if (inspection == null) {
      return const Center(
        child: Text('No inspection data available.'),
      );
    }
    final bindingEntries = inspection.properties.entries
        .where((entry) => entry.value.trim().startsWith('{Binding'))
        .toList();
    if (bindingEntries.isEmpty) {
      return const Center(
        child: Text('This node has no binding expressions.'),
      );
    }

    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        Card(
          child: ListTile(
            leading: const Icon(Icons.visibility),
            title: const Text('Live binding preview'),
            subtitle: const Text(
              'Toggle sample data to simulate ViewModel values without running the app.',
            ),
          ),
        ),
        const SizedBox(height: 12),
        ...bindingEntries.map((entry) {
          final bindingValue = entry.value.trim();
          final isSampleActive = _sampleDataToggles[entry.key] ?? false;
          final status = isSampleActive ? 'Sample data' : 'Runtime data';

          return Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          entry.key,
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                      ),
                      Chip(
                        label: Text(status),
                        avatar: Icon(
                          isSampleActive ? Icons.science : Icons.play_arrow,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  SelectableText(
                    bindingValue,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          isSampleActive
                              ? 'Using mock data defined in the workspace.'
                              : 'Using live ViewModel data.',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                      Switch.adaptive(
                        value: isSampleActive,
                        onChanged: (value) {
                          setState(() {
                            _sampleDataToggles = Map<String, bool>.from(
                              _sampleDataToggles,
                            )..[entry.key] = value;
                          });
                        },
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }
}
