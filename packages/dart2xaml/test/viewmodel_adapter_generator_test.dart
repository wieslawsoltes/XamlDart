import 'package:dart2xaml/dart2xaml.dart';
import 'package:test/test.dart';

void main() {
  test('generates adapter with listenable/value/command wiring', () {
    const descriptor = ViewModelDescriptor(
      className: 'CounterVM',
      adapterClassName: 'CounterVMAdapter',
      runtimeImport: 'package:xaml_runtime/runtime.dart',
      listenables: [
        ViewModelListenableDescriptor(
          path: 'count',
          expression: 'vm.count',
          valueType: 'int',
        ),
      ],
      values: [
        ViewModelValueDescriptor(
          path: 'title',
          getterExpression: 'vm.title',
          valueType: 'String',
        ),
        ViewModelValueDescriptor(
          path: 'name',
          getterExpression: 'vm.name',
          setterExpression: 'vm.name = {value}',
          valueType: 'String',
        ),
      ],
      commands: [
        ViewModelCommandDescriptor(name: 'increment', expression: 'vm.increment'),
      ],
    );

    final generator = ViewModelAdapterGenerator();
    final code = generator.generate(descriptor);

    expect(code, contains("class CounterVMAdapter extends ViewModelAdapter<CounterVM>"));
    expect(code, contains('bindingHandshake'));
    expect(code, contains('runtimeHandshake => bindingHandshake'));
    expect(code, contains("case 'count':"));
    expect(code, contains("case 'title':"));
    expect(code, contains("vm.name = value as String"));
    expect(code, contains("case 'increment':"));
  });
}
