import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xaml_runtime/runtime.dart';

void main() {
  testWidgets('xamlBind resolves template locals', (tester) async {
    final vm = _DummyVm();
    await tester.pumpWidget(
      MaterialApp(
        home: BindingScope<_DummyVm>(
          vm: vm,
          adapter: const _DummyAdapter(),
          child: TemplateScope(
            bindings: const {
              'item': BindingSourceEntry(
                value: {
                  'person': {'name': 'Alice'},
                },
              ),
            },
            child: Builder(
              builder: (context) {
                final value = xamlBind<String>(
                  context,
                  vm,
                  const BindingRequest(
                    path: 'person.name',
                    source: BindingSourceDescriptor.template('item'),
                  ),
                );
                expect(value, 'Alice');
                return const SizedBox.shrink();
              },
            ),
          ),
        ),
      ),
    );
  });

  testWidgets('xamlBind reads registered element bindings', (tester) async {
    final vm = _DummyVm();
    await tester.pumpWidget(
      MaterialApp(
        home: BindingScope<_DummyVm>(
          vm: vm,
          adapter: const _DummyAdapter(),
          child: Builder(
            builder: (context) {
              xamlRegisterElement(
                context,
                'Peer',
                value: _MapProvider({'count': 42}),
              );
              final value = xamlBind<int>(
                context,
                vm,
                const BindingRequest(
                  path: 'count',
                  source: BindingSourceDescriptor.element('Peer'),
                ),
              );
              expect(value, 42);
              return const SizedBox.shrink();
            },
          ),
        ),
      ),
    );
  });

  testWidgets('XamlNamedElement auto-registers BindingProvider children',
      (tester) async {
    final vm = _DummyVm();
    await tester.pumpWidget(
      MaterialApp(
        home: BindingScope<_DummyVm>(
          vm: vm,
          adapter: const _DummyAdapter(),
          child: Column(
            children: [
              const XamlNamedElement(
                name: 'Probe',
                child: _BindingProviderWidget(
                  values: {'answer': 42},
                ),
              ),
              Builder(
                builder: (context) {
                  final value = xamlBind<int>(
                    context,
                    vm,
                    const BindingRequest(
                      path: 'answer',
                      source: BindingSourceDescriptor.element('Probe'),
                    ),
                  );
                  return Text('$value');
                },
              ),
            ],
          ),
        ),
      ),
    );

    expect(find.text('42'), findsOneWidget);
  });

  testWidgets('element bindings subscribe to ValueListenables', (tester) async {
    final vm = _DummyVm();
    final peerVm = _PeerVm();
    final adapter = _PeerAdapter();
    var registered = false;

    await tester.pumpWidget(
      MaterialApp(
        home: BindingScope<_DummyVm>(
          vm: vm,
          adapter: const _DummyAdapter(),
          child: StatefulBuilder(
            builder: (context, setState) {
              if (!registered) {
                xamlRegisterElement<_PeerVm>(
                  context,
                  'Watcher',
                  vm: peerVm,
                  adapter: adapter,
                );
                registered = true;
              }
              final value = xamlBind<int>(
                context,
                vm,
                const BindingRequest(
                  path: 'count',
                  source: BindingSourceDescriptor.element('Watcher'),
                ),
              );
              return Text('$value');
            },
          ),
        ),
      ),
    );

    expect(find.text('0'), findsOneWidget);

    peerVm.count.value = 3;
    await tester.pump();

    expect(find.text('3'), findsOneWidget);
  });
}

class _DummyVm {}

class _DummyAdapter extends BindingAdapter<_DummyVm> {
  const _DummyAdapter();
}

class _MapProvider implements BindingProvider {
  const _MapProvider(this.values);

  final Map<String, Object?> values;

  @override
  T getBinding<T>(String path) {
    return values[path] as T;
  }
}

class _PeerVm {
  final ValueNotifier<int> count = ValueNotifier<int>(0);
}

class _BindingProviderWidget extends StatelessWidget
    implements BindingProvider {
  const _BindingProviderWidget({required this.values});

  final Map<String, Object?> values;

  @override
  Widget build(BuildContext context) {
    return const SizedBox.shrink();
  }

  @override
  T getBinding<T>(String path) {
    return values[path] as T;
  }
}

class _PeerAdapter extends BindingAdapter<_PeerVm> {
  @override
  ValueListenable<T>? bindingListenable<T>(_PeerVm vm, String path) {
    if (path == 'count') {
      return vm.count as ValueListenable<T>;
    }
    return super.bindingListenable(vm, path);
  }

  @override
  T? getValue<T>(_PeerVm vm, String path) {
    if (path == 'count') {
      return vm.count.value as T;
    }
    return super.getValue(vm, path);
  }
}
