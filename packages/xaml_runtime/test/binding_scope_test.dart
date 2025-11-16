import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xaml_runtime/runtime.dart';

void main() {
  testWidgets('BindingScope listens to binding-specific ValueListenables',
      (tester) async {
    final vm = _ProbeVm();
    final adapter = _ProbeAdapter();
    var builds = 0;

    await tester.pumpWidget(
      MaterialApp(
        home: BindingScope<_ProbeVm>(
          vm: vm,
          adapter: adapter,
          child: Builder(
            builder: (context) {
              builds++;
              final value = xamlBind<int>(
                context,
                vm,
                const BindingRequest(path: 'count'),
              );
              return Text('$value');
            },
          ),
        ),
      ),
    );

    expect(builds, 1);
    expect(find.text('0'), findsOneWidget);

    vm.count.value = 1;
    await tester.pump();

    expect(builds, 2);
    expect(find.text('1'), findsOneWidget);
  });

  testWidgets('xamlUpdateBinding delegates to adapter.setValue', (tester) async {
    final vm = _ProbeVm();
    final adapter = _ProbeAdapter();

    await tester.pumpWidget(
      MaterialApp(
        home: BindingScope<_ProbeVm>(
          vm: vm,
          adapter: adapter,
          child: Builder(
            builder: (context) {
              xamlUpdateBinding(
                context,
                vm,
                const BindingRequest(path: 'count', mode: BindingMode.twoWay),
                5,
              );
              return const SizedBox.shrink();
            },
          ),
        ),
      ),
    );

    expect(adapter.lastSetValue, 5);
    expect(vm.count.value, 5);
  });
}

class _ProbeVm {
  final ValueNotifier<int> count = ValueNotifier<int>(0);
}

class _ProbeAdapter extends BindingAdapter<_ProbeVm> {
  int? lastSetValue;

  @override
  ValueListenable<T>? bindingListenable<T>(_ProbeVm vm, String path) {
    if (path == 'count') {
      return vm.count as ValueListenable<T>;
    }
    return super.bindingListenable(vm, path);
  }

  @override
  T? getValue<T>(_ProbeVm vm, String path) {
    if (path == 'count') {
      return vm.count.value as T;
    }
    return super.getValue(vm, path);
  }

  @override
  void setValue<T>(_ProbeVm vm, String path, T value) {
    if (path == 'count') {
      lastSetValue = value as int?;
      vm.count.value = lastSetValue ?? 0;
      return;
    }
    super.setValue<T>(vm, path, value);
  }
}
