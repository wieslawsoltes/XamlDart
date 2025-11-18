import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

@immutable
class RuntimeStateSnapshot {
  const RuntimeStateSnapshot({
    this.isSyncing = false,
    this.runtimeValues = const <String, dynamic>{},
    this.designValues = const <String, dynamic>{},
    this.lastError,
  });

  final bool isSyncing;
  final Map<String, dynamic> runtimeValues;
  final Map<String, dynamic> designValues;
  final String? lastError;

  bool get hasRuntimeState => runtimeValues.isNotEmpty;

  RuntimeStateSnapshot copyWith({
    bool? isSyncing,
    Map<String, dynamic>? runtimeValues,
    Map<String, dynamic>? designValues,
    String? lastError,
  }) {
    return RuntimeStateSnapshot(
      isSyncing: isSyncing ?? this.isSyncing,
      runtimeValues: runtimeValues ?? this.runtimeValues,
      designValues: designValues ?? this.designValues,
      lastError: lastError,
    );
  }
}

class RuntimeStateSynchronizer extends StateNotifier<RuntimeStateSnapshot> {
  RuntimeStateSynchronizer() : super(const RuntimeStateSnapshot());

  void startSync() {
    state = state.copyWith(
      isSyncing: true,
      lastError: null,
    );
  }

  void completeSync(Map<String, dynamic> runtimeValues) {
    final runtime = Map<String, dynamic>.from(runtimeValues);
    state = RuntimeStateSnapshot(
      isSyncing: false,
      runtimeValues: runtime,
      designValues: runtime,
    );
  }

  void mirrorRuntimeToDesign() {
    state = state.copyWith(
      designValues: Map<String, dynamic>.from(state.runtimeValues),
    );
  }

  void failSync(String message) {
    state = state.copyWith(
      isSyncing: false,
      lastError: message,
    );
  }
}

final runtimeStateSynchronizerProvider =
    StateNotifierProvider<RuntimeStateSynchronizer, RuntimeStateSnapshot>(
  (ref) => RuntimeStateSynchronizer(),
);
