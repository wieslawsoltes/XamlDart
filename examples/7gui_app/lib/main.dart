import 'package:flutter/material.dart';
import 'package:xaml_runtime/runtime.dart';

import 'viewmodels/counter_vm.dart';
import 'ui/counter.xaml.dart';

void main() {
  runApp(const CounterApp());
}

class CounterApp extends StatefulWidget {
  const CounterApp({super.key});

  @override
  State<CounterApp> createState() => _CounterAppState();
}

class _CounterAppState extends State<CounterApp> {
  late final CounterVM vm = CounterVM();

  @override
  void dispose() {
    vm.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      home: BindingScope<CounterVM>(
        vm: vm,
        adapter: const BindingProviderAdapter<CounterVM>(),
        child: Scaffold(
          appBar: AppBar(title: const Text('7GUIs Counter')),
          body: Builder(
            builder: (innerContext) => buildCounter(innerContext, vm),
          ),
        ),
      ),
    );
  }
}
