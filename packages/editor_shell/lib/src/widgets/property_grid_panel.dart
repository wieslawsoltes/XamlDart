import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:xaml_editor/xaml_editor.dart';

import 'binding_inspector.dart';
import '../property_grid/property_field.dart';
import '../state/runtime_state_synchronizer.dart';

class PropertyGridPanel extends ConsumerStatefulWidget {
  const PropertyGridPanel({
    super.key,
    required this.documentState,
    required this.selection,
  });

  final DocumentState documentState;
  final SelectionState selection;

  @override
  ConsumerState<PropertyGridPanel> createState() => _PropertyGridPanelState();
}

class _PropertyGridPanelState extends ConsumerState<PropertyGridPanel> {
  Map<String, _FieldEditingState> _fieldStates = <String, _FieldEditingState>{};
  String? _trackedNodeId;

  @override
  void didUpdateWidget(covariant PropertyGridPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_trackedNodeId != widget.selection.primaryId) {
      _initializeFields();
    }
  }

  @override
  void initState() {
    super.initState();
    _initializeFields();
  }

  void _initializeFields() {
    final selectedId = widget.selection.primaryId;
    _trackedNodeId = selectedId;
    final inspection =
        (selectedId == null) ? null : widget.documentState.inspect(selectedId);
    if (inspection == null) {
      _fieldStates = <String, _FieldEditingState>{};
      return;
    }
    final models = buildPropertyFields(inspection);
    _fieldStates = <String, _FieldEditingState>{
      for (final model in models)
        model.id: _FieldEditingState(
          model: model,
          value: model.originalValue,
          controller: _createControllerFor(model),
        ),
    };
  }

  TextEditingController? _createControllerFor(PropertyFieldModel model) {
    if (model.editorKind == PropertyEditorKind.enumValue ||
        model.editorKind == PropertyEditorKind.binding) {
      return null;
    }
    final controller = TextEditingController(text: model.originalValue);
    controller.addListener(() {
      _handleValueChanged(model.id, controller.text);
    });
    return controller;
  }

  void _handleDropdownChanged(String fieldId, String? value) {
    if (value == null) {
      return;
    }
    _handleValueChanged(fieldId, value);
  }

  void _handleValueChanged(String fieldId, String value) {
    final current = _fieldStates[fieldId];
    if (current == null) {
      return;
    }
    final error = _validateField(current.model, value);
    setState(() {
      _fieldStates = Map<String, _FieldEditingState>.from(_fieldStates)
        ..[fieldId] = current.copyWith(
          value: value,
          error: error,
        );
    });
  }

  void _revertField(String fieldId) {
    final current = _fieldStates[fieldId];
    if (current == null) {
      return;
    }
    current.controller?.text = current.model.originalValue;
    setState(() {
      _fieldStates = Map<String, _FieldEditingState>.from(_fieldStates)
        ..[fieldId] = current.copyWith(
          value: current.model.originalValue,
          error: null,
        );
    });
  }

  String? _validateField(PropertyFieldModel model, String value) {
    switch (model.editorKind) {
      case PropertyEditorKind.number:
        return double.tryParse(value) == null ? 'Enter a numeric value.' : null;
      case PropertyEditorKind.color:
        return _colorPattern.hasMatch(value.trim())
            ? null
            : 'Use hex format e.g. #FF3366.';
      case PropertyEditorKind.binding:
        return value.trim().startsWith('{Binding')
            ? null
            : 'Binding expressions start with {Binding ...}.';
      case PropertyEditorKind.enumValue:
        return model.enumOptions.contains(value)
            ? null
            : 'Select one of the supported values.';
      case PropertyEditorKind.text:
        return null;
    }
  }

  void _simulateBindingPicker(String fieldId) {
    final current = _fieldStates[fieldId];
    if (current == null) {
      return;
    }
    final value = '{Binding ${widget.selection.primaryId ?? 'Selection'}.Text}';
    _handleValueChanged(fieldId, value);
  }

  void _openBindingInspector() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => BindingInspectorSheet(
        selection: widget.selection,
        documentState: widget.documentState,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final runtimeState = ref.watch(runtimeStateSynchronizerProvider);
    final selectedId = widget.selection.primaryId;
    if (selectedId == null) {
      return const Center(
        child: Text('Select a node to edit its properties.'),
      );
    }

    final inspection = widget.documentState.inspect(selectedId);
    if (inspection == null) {
      return const Center(
        child: Text('Unable to inspect selection.'),
      );
    }

    final fields = buildPropertyFields(inspection);
    if (fields.isEmpty) {
      return const Center(
        child: Text('No properties available for this node.'),
      );
    }

    final sections = <PropertySection, List<PropertyFieldModel>>{};
    for (final field in fields) {
      sections
          .putIfAbsent(field.section, () => <PropertyFieldModel>[])
          .add(field);
    }

    final breadcrumbs = widget.selection.breadcrumbs;

    return ListView(
      padding: const EdgeInsets.all(8),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        inspection.displayName,
                        style: Theme.of(context)
                            .textTheme
                            .titleMedium
                            ?.copyWith(fontWeight: FontWeight.bold),
                      ),
                    ),
                    TextButton.icon(
                      onPressed: _openBindingInspector,
                      icon: const Icon(Icons.analytics_outlined),
                      label: const Text('Binding Inspector'),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: breadcrumbs
                      .map(
                        (crumb) => Chip(
                          label: Text(crumb.displayName),
                          visualDensity: VisualDensity.compact,
                        ),
                      )
                      .toList(),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Chip(
                      avatar: Icon(
                        runtimeState.isSyncing
                            ? Icons.sync
                            : runtimeState.lastError != null
                                ? Icons.error_outline
                                : Icons.data_thresholding_outlined,
                      ),
                      label: Text(
                        runtimeState.isSyncing
                            ? 'Syncing runtime state…'
                            : runtimeState.lastError != null
                                ? 'Sync failed'
                                : runtimeState.hasRuntimeState
                                    ? 'Runtime state mirrored'
                                    : 'Design sample active',
                      ),
                    ),
                    const SizedBox(width: 8),
                    if (runtimeState.lastError != null)
                      Expanded(
                        child: Text(
                          runtimeState.lastError!,
                          style:
                              Theme.of(context).textTheme.bodySmall?.copyWith(
                                    color: Theme.of(context).colorScheme.error,
                                  ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        ...sections.entries.map((entry) {
          return _PropertySectionCard(
            section: entry.key,
            fields: entry.value,
            fieldStates: _fieldStates,
            onDropdownChanged: _handleDropdownChanged,
            onBindingPick: _simulateBindingPicker,
            onRevertField: _revertField,
            onNavigateToBinding: (_) => _openBindingInspector(),
            runtimeValues: runtimeState.runtimeValues,
            designValues: runtimeState.designValues,
          );
        }),
      ],
    );
  }
}

class _PropertySectionCard extends StatelessWidget {
  const _PropertySectionCard({
    required this.section,
    required this.fields,
    required this.fieldStates,
    required this.onDropdownChanged,
    required this.onBindingPick,
    required this.onRevertField,
    required this.onNavigateToBinding,
    required this.runtimeValues,
    required this.designValues,
  });

  final PropertySection section;
  final List<PropertyFieldModel> fields;
  final Map<String, _FieldEditingState> fieldStates;
  final void Function(String fieldId, String? value) onDropdownChanged;
  final void Function(String fieldId) onBindingPick;
  final void Function(String fieldId) onRevertField;
  final void Function(PropertyFieldModel field) onNavigateToBinding;
  final Map<String, dynamic> runtimeValues;
  final Map<String, dynamic> designValues;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(section.icon, size: 18),
                const SizedBox(width: 6),
                Text(
                  section.label,
                  style: theme.textTheme.titleSmall
                      ?.copyWith(fontWeight: FontWeight.bold),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ...fields.map(
              (field) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: _PropertyFieldEditor(
                  field: field,
                  state: fieldStates[field.id],
                  onDropdownChanged: onDropdownChanged,
                  onBindingPick: onBindingPick,
                  onRevertField: onRevertField,
                  onNavigateToBinding: onNavigateToBinding,
                  runtimeValue: runtimeValues[field.id],
                  designValue: designValues[field.id],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PropertyFieldEditor extends StatelessWidget {
  const _PropertyFieldEditor({
    required this.field,
    required this.state,
    required this.onDropdownChanged,
    required this.onBindingPick,
    required this.onRevertField,
    required this.onNavigateToBinding,
    this.runtimeValue,
    this.designValue,
  });

  final PropertyFieldModel field;
  final _FieldEditingState? state;
  final void Function(String fieldId, String? value) onDropdownChanged;
  final void Function(String fieldId) onBindingPick;
  final void Function(String fieldId) onRevertField;
  final void Function(PropertyFieldModel field) onNavigateToBinding;
  final dynamic runtimeValue;
  final dynamic designValue;

  bool get _isDirty => state != null && state!.value != field.originalValue;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final state = this.state;
    final error = state?.error;
    final value = state?.value ?? field.originalValue;
    final bindingChip = field.isBinding
        ? Padding(
            padding: const EdgeInsets.only(left: 8),
            child: Chip(
              label: const Text('Binding'),
              avatar: const Icon(Icons.link),
              visualDensity: VisualDensity.compact,
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
          )
        : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Row(
                children: [
                  Text(
                    field.displayName,
                    style: theme.textTheme.labelLarge,
                  ),
                  if (_isDirty)
                    Container(
                      width: 8,
                      height: 8,
                      margin: const EdgeInsets.only(left: 6),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.primary,
                        shape: BoxShape.circle,
                      ),
                    ),
                  if (bindingChip != null) bindingChip,
                ],
              ),
            ),
            IconButton(
              tooltip: 'Revert to saved value',
              icon: const Icon(Icons.history),
              onPressed: _isDirty ? () => onRevertField(field.id) : null,
            ),
            IconButton(
              tooltip: 'Open binding inspector',
              icon: const Icon(Icons.analytics_outlined),
              onPressed: () => onNavigateToBinding(field),
            ),
          ],
        ),
        const SizedBox(height: 4),
        _buildEditor(context, value),
        if (runtimeValue != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              'Runtime: $runtimeValue (mirrored)',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.primary,
              ),
            ),
          )
        else if (designValue != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              'Design sample: $designValue',
              style: theme.textTheme.bodySmall,
            ),
          ),
        if (error != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              error,
              style: theme.textTheme.bodySmall
                  ?.copyWith(color: theme.colorScheme.error),
            ),
          ),
      ],
    );
  }

  Widget _buildEditor(BuildContext context, String value) {
    switch (field.editorKind) {
      case PropertyEditorKind.text:
      case PropertyEditorKind.number:
        return TextField(
          controller: state?.controller,
          decoration: InputDecoration(
            hintText: field.editorKind == PropertyEditorKind.number
                ? 'Enter numeric value'
                : 'Enter value',
          ),
          keyboardType: field.editorKind == PropertyEditorKind.number
              ? const TextInputType.numberWithOptions(decimal: true)
              : TextInputType.text,
        );
      case PropertyEditorKind.enumValue:
        return DropdownButton<String>(
          value: field.enumOptions.contains(value) ? value : null,
          items: field.enumOptions
              .map(
                (option) => DropdownMenuItem<String>(
                  value: option,
                  child: Text(option),
                ),
              )
              .toList(),
          onChanged: (selected) => onDropdownChanged(field.id, selected),
          hint: const Text('Select value'),
        );
      case PropertyEditorKind.color:
        return Row(
          children: [
            Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                color: _parseColor(value),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: Colors.black12),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TextField(
                controller: state?.controller,
                decoration: const InputDecoration(hintText: '#RRGGBB'),
              ),
            ),
          ],
        );
      case PropertyEditorKind.binding:
        return Row(
          children: [
            Expanded(
              child: TextField(
                controller: state?.controller,
                decoration: InputDecoration(
                  hintText: '{Binding Path}',
                  suffixIcon: IconButton(
                    icon: const Icon(Icons.analytics_outlined),
                    tooltip: 'View binding details',
                    onPressed: () => onNavigateToBinding(field),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            FilledButton.tonalIcon(
              icon: const Icon(Icons.link),
              label: const Text('Pick binding'),
              onPressed: () => onBindingPick(field.id),
            ),
          ],
        );
    }
  }

  Color _parseColor(String value) {
    final hex = value.replaceAll('#', '');
    if (hex.length != 6 && hex.length != 8) {
      return Colors.transparent;
    }
    final buffer = StringBuffer();
    if (hex.length == 6) {
      buffer.write('ff');
    }
    buffer.write(hex);
    final intColor = int.tryParse(buffer.toString(), radix: 16);
    if (intColor == null) {
      return Colors.transparent;
    }
    return Color(intColor);
  }
}

class _FieldEditingState {
  _FieldEditingState({
    required this.model,
    required this.value,
    required this.controller,
    this.error,
  });

  final PropertyFieldModel model;
  final String value;
  final TextEditingController? controller;
  final String? error;

  _FieldEditingState copyWith({
    String? value,
    String? error,
  }) =>
      _FieldEditingState(
        model: model,
        value: value ?? this.value,
        controller: controller,
        error: error,
      );
}

final RegExp _colorPattern = RegExp(r'^#(?:[0-9a-fA-F]{6}|[0-9a-fA-F]{8})$');
