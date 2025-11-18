import 'package:meta/meta.dart';

import 'document_diff.dart';
import 'document_edit.dart';
import 'document_snapshot.dart';

@immutable
class DocumentPatch {
  const DocumentPatch({
    required this.before,
    required this.after,
    required this.forwardEdit,
    required this.reverseEdit,
    required this.diff,
  });

  final DocumentSnapshot before;
  final DocumentSnapshot after;
  final DocumentTextEdit forwardEdit;
  final DocumentTextEdit reverseEdit;
  final DocumentDiff diff;

  DocumentPatch invert() => DocumentPatch(
        before: after,
        after: before,
        forwardEdit: reverseEdit,
        reverseEdit: forwardEdit,
        diff: diff.invert(),
      );
}
