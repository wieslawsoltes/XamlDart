import 'package:flutter/material.dart';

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
      home: AnimatedBuilder(
        animation: vm,
        builder: (context, _) => Scaffold(
          appBar: AppBar(title: const Text('7GUIs Counter')),
          body: buildCounter(context, vm),
        ),
      ),
    );
  }
}
