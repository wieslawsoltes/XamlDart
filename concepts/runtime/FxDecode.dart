import 'package:flutter/material.dart';

class FxDecode {
  static EdgeInsets? edgeInsets(String s) {
    // "16" | "16,8" | "8,16,8,16"
    final parts = s.split(',').map((p) => p.trim()).toList();
    if (parts.length == 1) {
      final v = double.parse(parts[0]);
      return EdgeInsets.all(v);
    } else if (parts.length == 2) {
      final v = parts.map(double.parse).toList();
      return EdgeInsets.symmetric(vertical: v[0], horizontal: v[1]);
    } else if (parts.length == 4) {
      final v = parts.map(double.parse).toList();
      return EdgeInsets.fromLTRB(v[0], v[1], v[2], v[3]);
    }
    return null;
  }

  static Color? color(String s) {
    // "#RRGGBB" or "#AARRGGBB"
    if (!s.startsWith('#')) return null;
    final hex = s.substring(1);
    final v = int.parse(hex.length == 6 ? 'FF$hex' : hex, radix: 16);
    return Color(v);
  }

  static Duration? duration(String s) {
    s = s.trim().toLowerCase();
    if (s.endsWith('ms')) return Duration(milliseconds: int.parse(s.replaceAll('ms','')));
    if (s.endsWith('s'))  return Duration(milliseconds: (double.parse(s.replaceAll('s','')) * 1000).round());
    return null;
  }
}

/// Very small markup extension model
sealed class FxExpr {}
class FxConst extends FxExpr { final String raw; FxConst(this.raw); }
class FxBind extends FxExpr { FxBind(this.path, {this.twoWay = false}); final String path; final bool twoWay; }
class FxWire extends FxExpr { FxWire(this.method); final String method; }

FxExpr parseExpr(String raw) {
  raw = raw.trim();
  if (!raw.startsWith('{') || !raw.endsWith('}')) return FxConst(raw);
  final inner = raw.substring(1, raw.length - 1).trim();

  if (inner.startsWith('bind')) {
    // forms: "bind path=foo" or "bind foo" or "bind path=foo mode=TwoWay"
    final parts = inner.split(RegExp(r'\s+'));
    String? path;
    bool twoWay = false;
    for (var i = 1; i < parts.length; i++) {
      final p = parts[i];
      if (p.startsWith('path=')) path = p.substring(5);
      if (p.startsWith('mode=')) twoWay = p.substring(5).toLowerCase() == 'twoway'.toLowerCase();
      if (path == null && i == 1) path = p; // "bind foo"
    }
    if (path == null) throw ArgumentError('bind requires path');
    return FxBind(path, twoWay: twoWay);
  }

  if (inner.startsWith('wire')) {
    // forms: "wire method=increment" or "wire increment"
    final parts = inner.split(RegExp(r'\s+'));
    String? method;
    for (var i = 1; i < parts.length; i++) {
      final p = parts[i];
      if (p.startsWith('method=')) method = p.substring(7);
      if (method == null && i == 1) method = p;
    }
    if (method == null) throw ArgumentError('wire requires method');
    return FxWire(method);
  }

  // Fallback constant (could extend with {val ...} later)
  return FxConst(inner);
}
