import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:xaml_editor/xaml_editor.dart';

class XamlTextEditorPanel extends ConsumerStatefulWidget {
  const XamlTextEditorPanel({super.key});

  @override
  ConsumerState<XamlTextEditorPanel> createState() =>
      _XamlTextEditorPanelState();
}

class _XamlTextEditorPanelState extends ConsumerState<XamlTextEditorPanel> {
  late final TextEditingController _controller;
  ProviderSubscription<DocumentSnapshot?>? _snapshotSubscription;
  bool _suppressChange = false;
  bool _isApplyingEdit = false;
  bool _pendingChange = false;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController();
    _controller.addListener(_handleTextChanged);
    _snapshotSubscription = ref.listenManual<DocumentSnapshot?>(
      documentSnapshotProvider,
      (previous, next) => _syncFromSnapshot(next),
      fireImmediately: true,
    );
  }

  @override
  void dispose() {
    _snapshotSubscription?.close();
    _controller.dispose();
    super.dispose();
  }

  void _syncFromSnapshot(DocumentSnapshot? snapshot) {
    final source = snapshot?.source ?? '';
    if (_controller.text == source) {
      return;
    }
    _suppressChange = true;
    final selection = _controller.selection;
    final baseOffset = selection.baseOffset.clamp(0, source.length);
    _controller.value = TextEditingValue(
      text: source,
      selection: TextSelection.collapsed(offset: baseOffset),
    );
    _suppressChange = false;
  }

  void _handleTextChanged() {
    if (_suppressChange) {
      return;
    }
    _pendingChange = true;
    unawaited(_processPendingChanges());
  }

  Future<void> _processPendingChanges() async {
    if (_isApplyingEdit || !_pendingChange) {
      return;
    }
    _pendingChange = false;
    final snapshot = ref.read(documentSnapshotProvider);
    final original = snapshot?.source ?? '';
    final updated = _controller.text;
    if (original == updated) {
      return;
    }
    final edit = _computeTextEdit(original, updated);
    _isApplyingEdit = true;
    try {
      await ref.read(documentServiceProvider.notifier).applyTextEdit(edit);
    } catch (error, stackTrace) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stackTrace,
          library: 'xaml_text_editor',
          informationCollector: () sync* {
            yield DiagnosticsNode.message(
              'while applying XAML text edit.',
            );
          },
        ),
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to apply edit: $error')),
        );
      }
    } finally {
      _isApplyingEdit = false;
      if (_pendingChange) {
        await _processPendingChanges();
      }
    }
  }

  DocumentTextEdit _computeTextEdit(String original, String updated) {
    var start = 0;
    final sharedLength = math.min(original.length, updated.length);
    while (start < sharedLength &&
        original.codeUnitAt(start) == updated.codeUnitAt(start)) {
      start++;
    }
    var endOriginal = original.length;
    var endUpdated = updated.length;
    while (endOriginal > start &&
        endUpdated > start &&
        original.codeUnitAt(endOriginal - 1) ==
            updated.codeUnitAt(endUpdated - 1)) {
      endOriginal--;
      endUpdated--;
    }
    final safeEnd = math.max(
      start,
      math.min(endUpdated, updated.length),
    );
    final replacement = updated.substring(start, safeEnd);
    return DocumentTextEdit(
      start: start,
      end: endOriginal,
      replacement: replacement,
    );
  }

  Future<void> _copyToClipboard() async {
    await Clipboard.setData(ClipboardData(text: _controller.text));
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('XAML copied to clipboard.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final codeStyle = theme.textTheme.bodySmall?.copyWith(
      fontFamily: 'monospace',
      height: 1.4,
    );
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ListTile(
            dense: true,
            title: const Text('XAML'),
            subtitle: const Text('Live-synced with the document'),
            trailing: IconButton(
              tooltip: 'Copy XAML',
              icon: const Icon(Icons.copy_all),
              onPressed: _copyToClipboard,
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: Scrollbar(
              thumbVisibility: true,
              child: TextField(
                controller: _controller,
                expands: true,
                maxLines: null,
                minLines: null,
                keyboardType: TextInputType.multiline,
                style: codeStyle,
                decoration: const InputDecoration(
                  border: InputBorder.none,
                  contentPadding: EdgeInsets.all(12),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
