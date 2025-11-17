import 'dart:async';
import 'dart:convert';
// ignore: avoid_web_libraries_in_flutter, deprecated_member_use
import 'dart:html' as html;

import 'package:flutter/foundation.dart';

import 'preview_controller.dart';
import 'preview_models.dart';

class PreviewMessenger {
  PreviewMessenger(this.controller);

  final PreviewController controller;
  StreamSubscription<html.Event>? _subscription;

  void initialize() {
    if (!kIsWeb) {
      return;
    }
    controller.setDispatchHandler(_handleDispatch);
    _subscription = html.window.onMessage.listen(_handleMessage);
  }

  void dispose() {
    _subscription?.cancel();
    controller.setDispatchHandler(null);
  }

  void _handleMessage(html.Event event) {
    if (event is! html.MessageEvent) {
      return;
    }
    final envelope = _PreviewEnvelope.tryParse(event.data);
    if (envelope == null) {
      return;
    }
    controller.setPanelId(envelope.panelId);
    switch (envelope.kind) {
      case 'bootstrap':
        _handleBootstrap(envelope);
        break;
      case 'updateDocument':
        _handleUpdate(envelope);
        break;
      case 'ping':
        _send('pong', const {});
        break;
    }
  }

  Future<void> _handleBootstrap(_PreviewEnvelope envelope) async {
    final registryPayload = envelope.payload['registry'];
    final registrySources = PreviewRegistrySource.listFromPayload(
      registryPayload,
    );
    final theme = PreviewThemePreferenceParsing.fromRaw(
      envelope.payload['theme'] as String?,
    );
    await controller.applyUpdate(
      registryOverrides: registrySources,
      themePreference: theme,
    );
    controller.setPanelId(envelope.panelId);
    _send('ready', {'theme': theme.name});
  }

  Future<void> _handleUpdate(_PreviewEnvelope envelope) async {
    final payload = envelope.payload;
    final documentPayload =
        PreviewDocumentPayload.fromJson(payload['document'] ?? payload['xaml']);
    final viewModel = PreviewVmData.fromJson(payload['viewModel']);
    final registryOverrides =
        PreviewRegistrySource.listFromPayload(payload['registry']);
    final diagnostics = (payload['diagnostics'] as List<Object?>?) ?? const [];
    final theme = PreviewThemePreferenceParsing.fromRaw(
      payload['theme'] as String?,
    );
    await controller.applyUpdate(
      document: documentPayload,
      viewModel: viewModel,
      registryOverrides: registryOverrides,
      themePreference: theme,
      diagnostics: diagnostics,
    );
  }

  void _handleDispatch(String kind, Map<String, Object?> payload) {
    _send(kind, payload);
  }

  void _send(String kind, Map<String, Object?> payload) {
    if (!kIsWeb) {
      return;
    }
    final envelope = {
      'kind': kind,
      'panelId': controller.panelId,
      'payload': payload,
    };
    html.window.parent?.postMessage(jsonEncode(envelope), '*');
  }
}

class _PreviewEnvelope {
  _PreviewEnvelope({
    required this.kind,
    required this.payload,
    this.panelId,
  });

  final String kind;
  final Map<String, Object?> payload;
  final String? panelId;

  static _PreviewEnvelope? tryParse(Object? raw) {
    if (raw is! String) {
      return null;
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) {
        return null;
      }
      final kind = decoded['kind'] as String?;
      if (kind == null) {
        return null;
      }
      final payloadMap = <String, Object?>{};
      final payload = decoded['payload'];
      if (payload is Map) {
        payload.forEach((key, value) {
          payloadMap[key.toString()] = value;
        });
      }
      return _PreviewEnvelope(
        kind: kind,
        payload: payloadMap,
        panelId: decoded['panelId'] as String?,
      );
    } catch (_) {
      return null;
    }
  }
}
