import 'package:flutter/material.dart';

class FxPage extends StatelessWidget {
  const FxPage({super.key, this.child});

  final Widget? child;

  @override
  Widget build(BuildContext context) {
    return Scaffold( body: child );
  }
}

class FxText extends StatelessWidget {
  const FxText({super.key, required this.data});

  final Object? data;

  @override
  Widget build(BuildContext context) {
    return Text('$data');
  }
}
