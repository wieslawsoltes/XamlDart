import 'package:editor_shell/src/canvas/drop_intent.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xaml_editor/xaml_editor.dart';

void main() {
  const summaries = [
    DocumentNodeSummary(
      id: 'root',
      displayName: 'Root',
      depth: 0,
      kind: DocumentNodeKind.element,
    ),
    DocumentNodeSummary(
      id: 'childA',
      displayName: 'Child A',
      depth: 1,
      kind: DocumentNodeKind.element,
    ),
    DocumentNodeSummary(
      id: 'childB',
      displayName: 'Child B',
      depth: 1,
      kind: DocumentNodeKind.element,
    ),
  ];

  test('insertBefore when hovering near top of item', () {
    final result = computeDropIntent(
      outline: summaries,
      localDy: 20,
      surfaceHeight: 300,
    );
    expect(result.target?.id, 'root');
    expect(result.operation, DropIntentOperation.insertBefore);
  });

  test('insertAfter near bottom of item', () {
    final result =
        computeDropIntent(outline: summaries, localDy: 185, surfaceHeight: 300);
    expect(result.target?.id, 'childA');
    expect(result.operation, DropIntentOperation.insertAfter);
  });

  test('addChild in the middle of item', () {
    final result = computeDropIntent(
      outline: summaries,
      localDy: 250,
      surfaceHeight: 300,
    );
    expect(result.target?.id, 'childB');
    expect(result.operation, DropIntentOperation.addChild);
  });

  test('root intent when outline empty', () {
    final result = computeDropIntent(
      outline: const [],
      localDy: 10,
      surfaceHeight: 200,
    );
    expect(result.target, isNull);
    expect(result.operation, DropIntentOperation.addChild);
  });
}
