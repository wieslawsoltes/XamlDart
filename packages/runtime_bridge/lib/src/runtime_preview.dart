import 'package:flutter/widgets.dart';
import 'package:xaml_editor/xaml_editor.dart';

/// Minimal runtime host that renders a placeholder widget tree for the
/// currently selected XAML document.
class RuntimePreview extends StatelessWidget {
  const RuntimePreview({super.key, required this.snapshot});

  final DocumentSnapshot? snapshot;

  @override
  Widget build(BuildContext context) {
    if (snapshot == null) {
      return const Center(child: Text('Preview unavailable.'));
    }
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        color: const Color(0xFF0F172A),
      ),
      child: Text(
        'Render widget tree for ${snapshot!.document.root.qualifiedName}',
        style: const TextStyle(color: Color(0xFFE2E8F0)),
      ),
    );
  }
}
