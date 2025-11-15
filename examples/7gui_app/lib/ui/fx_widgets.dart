import 'package:flutter/material.dart';

class FxText extends StatelessWidget {
  const FxText({super.key, required this.data, this.style});

  final Object? data;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    return Text('$data', style: style);
  }
}
