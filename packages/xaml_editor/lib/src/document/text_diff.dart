import 'document_edit.dart';

DocumentTextEdit computeTextEdit(String original, String updated) {
  if (original == updated) {
    return DocumentTextEdit(
        start: 0, end: original.length, replacement: updated);
  }
  final minLength =
      original.length < updated.length ? original.length : updated.length;
  var prefix = 0;
  while (prefix < minLength &&
      original.codeUnitAt(prefix) == updated.codeUnitAt(prefix)) {
    prefix++;
  }
  var suffix = 0;
  while (suffix < (original.length - prefix) &&
      suffix < (updated.length - prefix) &&
      original.codeUnitAt(original.length - 1 - suffix) ==
          updated.codeUnitAt(updated.length - 1 - suffix)) {
    suffix++;
  }
  final start = prefix;
  final end = original.length - suffix;
  final replacement = updated.substring(start, updated.length - suffix);
  return DocumentTextEdit(start: start, end: end, replacement: replacement);
}
