import 'package:meta/meta.dart';

import 'document_tree.dart';

/// Describes an in-memory text edit against a XAML document.
@immutable
class DocumentTextEdit {
  const DocumentTextEdit({
    required this.start,
    required this.end,
    required this.replacement,
  })  : assert(start >= 0),
        assert(end >= start);

  final int start;
  final int end;
  final String replacement;

  DocumentRange get deletedRange => DocumentRange(start: start, end: end);

  DocumentRange get insertedRange =>
      DocumentRange(start: start, end: start + replacement.length);

  int get delta => replacement.length - (end - start);

  String apply(String source) {
    if (start > source.length || end > source.length) {
      throw RangeError.range(end, 0, source.length, 'end');
    }
    return source.replaceRange(start, end, replacement);
  }
}
