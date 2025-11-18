import 'package:editor_shell/src/state/runtime_state_synchronizer.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('mirrors runtime values to design after complete sync', () {
    final synchronizer = RuntimeStateSynchronizer();
    synchronizer.startSync();
    synchronizer.completeSync({'SelectionId': 'NodeA', 'Value': 42});

    expect(synchronizer.state.isSyncing, isFalse);
    expect(synchronizer.state.runtimeValues['Value'], 42);
    expect(synchronizer.state.designValues['Value'], 42);
  });

  test('failSync records error message', () {
    final synchronizer = RuntimeStateSynchronizer();
    synchronizer.startSync();
    synchronizer.failSync('Network error');

    expect(synchronizer.state.isSyncing, isFalse);
    expect(synchronizer.state.lastError, 'Network error');
  });
}
