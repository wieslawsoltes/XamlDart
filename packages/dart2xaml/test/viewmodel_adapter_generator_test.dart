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
      wireCommands: [
        ViewModelWireDescriptor(name: 'reset'),
      ],
    );

    final generator = ViewModelAdapterGenerator();
    final code = generator.generate(descriptor);

    expect(
      code,
      contains(
        "class CounterVMAdapter extends BindingAdapter<CounterVM>",
      ),
    );
    expect(code, contains('bindingHandshake'));
    expect(code, contains('runtimeHandshake => bindingHandshake'));
    expect(code, contains("ValueListenable<T>? bindingListenable"));
    expect(code, contains("case 'title': return vm.title as T?;"));
    expect(code, contains("vm.name = value as String"));
    expect(code, contains("Command? command(CounterVM vm, String name)"));
    expect(code, contains("case 'reset': return Command.parameterized"));
    expect(code, contains('Function.apply(vm.reset'));
    expect(code, contains('List<Object?> _commandArgs'));
  });
}
