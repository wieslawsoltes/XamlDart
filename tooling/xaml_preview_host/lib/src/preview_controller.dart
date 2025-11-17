import 'dart:async';

import 'package:dart2xaml/dart2xaml.dart';
import 'package:flutter/material.dart';
import 'package:xaml_runtime_loader/xaml_runtime_loader.dart';

import '../runtime/generated_runtime_widget_builders.dart';
import 'preview_models.dart';
import 'preview_view_model.dart';

typedef PreviewDispatchHandler = void Function(
  String kind,
  Map<String, Object?> payload,
);

class PreviewController extends ChangeNotifier {
  PreviewController({
    required WidgetRegistry baseRegistry,
  })  : _baseRegistry = baseRegistry,
        _registry = baseRegistry,
        widgetFactory = RuntimeWidgetFactory<PreviewViewModel>(
          generatedRuntimeWidgetBuilders,
        ),
        bindingAdapter = const PreviewBindingAdapter() {
    _parser = RuntimeXamlParser(
      registry: _registry,
      coercer: PropertyValueCoercer(),
    );
  }

  final WidgetRegistry _baseRegistry;
  WidgetRegistry _registry;
  late RuntimeXamlParser _parser;

  final RuntimeWidgetFactory<PreviewViewModel> widgetFactory;
  final PreviewBindingAdapter bindingAdapter;

  PreviewViewModel _viewModel = PreviewViewModel.fromData(
    const PreviewVmData(),
  );
  RuntimeXamlDocument? _document;
  String? _documentLabel;
  String? _errorMessage;
  PreviewThemePreference _themePreference = PreviewThemePreference.system;
  List<Map<String, Object?>> _diagnostics = const [];
  Duration? _lastRenderDuration;
  String? _panelId;

  PreviewDispatchHandler? _dispatchHandler;

  RuntimeXamlDocument? get document => _document;
  PreviewViewModel get viewModel => _viewModel;
  String? get errorMessage => _errorMessage;
  String? get documentLabel => _documentLabel;
  ThemeMode get themeMode {
    switch (_themePreference) {
      case PreviewThemePreference.dark:
        return ThemeMode.dark;
      case PreviewThemePreference.light:
        return ThemeMode.light;
      case PreviewThemePreference.system:
        return ThemeMode.system;
    }
  }

  List<Map<String, Object?>> get diagnostics => _diagnostics;
  Duration? get lastRenderDuration => _lastRenderDuration;
  String? get panelId => _panelId;

  void setPanelId(String? value) {
    _panelId = value;
  }

  void setDispatchHandler(PreviewDispatchHandler? handler) {
    _dispatchHandler = handler;
  }

  Future<void> applyUpdate({
    PreviewDocumentPayload? document,
    PreviewVmData viewModel = const PreviewVmData(),
    List<PreviewRegistrySource> registryOverrides = const [],
    PreviewThemePreference? themePreference,
    List<Object?> diagnostics = const [],
  }) async {
    if (registryOverrides.isNotEmpty) {
      await _applyRegistryOverrides(registryOverrides);
    }
    if (themePreference != null) {
      _themePreference = themePreference;
    }
    _diagnostics = diagnostics
        .whereType<Map<String, Object?>>()
        .toList(growable: false);
    if (document == null) {
      notifyListeners();
      return;
    }
    _renderDocument(document, viewModel);
  }

  Future<void> _applyRegistryOverrides(
    List<PreviewRegistrySource> overrides,
  ) async {
    try {
      WidgetRegistry merged = _baseRegistry;
      for (final source in overrides) {
        final registry = WidgetRegistry.fromJson(
          source.contents,
          relativeTo: source.uri,
        );
        merged = merged.merge(registry);
      }
      _setRegistry(merged);
    } catch (error, stack) {
      final message = 'Failed to load registry overrides: $error';
      _dispatch(
        'log',
        {
          'level': 'error',
          'message': message,
          'stackTrace': stack.toString(),
        },
      );
    }
  }

  void _setRegistry(WidgetRegistry registry) {
    _registry = registry;
    _parser = RuntimeXamlParser(
      registry: _registry,
      coercer: PropertyValueCoercer(),
    );
    _dispatch(
      'registryLoaded',
      {
        'entryCount': registry.entries.length,
      },
    );
  }

  void _renderDocument(
    PreviewDocumentPayload document,
    PreviewVmData viewModel,
  ) {
    final trimmed = document.text.trim();
    if (trimmed.isEmpty) {
      _document = null;
      _errorMessage = 'Document is empty.';
      notifyListeners();
      _dispatch(
        'renderError',
        {
          'message': _errorMessage,
          'documentPath': document.uri?.toString(),
        },
      );
      return;
    }
    final stopwatch = Stopwatch()..start();
    try {
      final parsed = _parser.parse(
        document.text,
        uri: document.uri,
      );
      _document = parsed;
      _viewModel = PreviewViewModel.fromData(
        viewModel,
        logSink: (message) => _dispatch(
          'log',
          {
            'level': 'info',
            'message': message,
          },
        ),
      );
      _documentLabel =
          document.displayName ?? document.uri?.pathSegments.last;
      _errorMessage = null;
      stopwatch.stop();
      _lastRenderDuration = stopwatch.elapsed;
      notifyListeners();
      _dispatch(
        'renderComplete',
        {
          'durationMs': _lastRenderDuration?.inMilliseconds,
          'documentPath': document.uri?.toString(),
        },
      );
    } catch (error, stack) {
      stopwatch.stop();
      _document = null;
      _errorMessage = _formatError(error);
      _lastRenderDuration = stopwatch.elapsed;
      notifyListeners();
      _dispatch(
        'renderError',
        {
          'message': _errorMessage,
          'exception': error.toString(),
          'stackTrace': stack.toString(),
        },
      );
    }
  }

  void _dispatch(String kind, Map<String, Object?> payload) {
    final handler = _dispatchHandler;
    if (handler != null) {
      handler(kind, payload);
    }
  }

  String _formatError(Object error) {
    if (error is ArgumentError && error.message is String) {
      return error.message as String;
    }
    return error.toString();
  }
}
