import 'dart:convert';

enum PreviewThemePreference { light, dark, system }

extension PreviewThemePreferenceParsing on PreviewThemePreference {
  static PreviewThemePreference fromRaw(String? raw) {
    switch (raw) {
      case 'dark':
        return PreviewThemePreference.dark;
      case 'light':
        return PreviewThemePreference.light;
      default:
        return PreviewThemePreference.system;
    }
  }
}

class PreviewRegistrySource {
  PreviewRegistrySource({
    required this.contents,
    this.uri,
  });

  final String contents;
  final Uri? uri;

  static List<PreviewRegistrySource> listFromPayload(Object? payload) {
    if (payload == null) {
      return const [];
    }
    if (payload is String && payload.trim().isEmpty) {
      return const [];
    }
    if (payload is String) {
      final decoded = jsonDecode(payload);
      if (decoded is List) {
        return listFromPayload(decoded);
      }
      if (decoded is Map<String, Object?>) {
        return listFromPayload(decoded['sources']);
      }
      return const [];
    }
    if (payload is List) {
      return payload
          .map((entry) => PreviewRegistrySource.fromJson(entry))
          .whereType<PreviewRegistrySource>()
          .toList(growable: false);
    }
    if (payload is Map<String, Object?>) {
      final sources = payload['sources'];
      return listFromPayload(sources);
    }
    return const [];
  }

  static PreviewRegistrySource? fromJson(Object? json) {
    if (json is! Map) {
      return null;
    }
    final contents = json['contents'] as String? ?? '';
    if (contents.isEmpty) {
      return null;
    }
    final uriValue = json['uri'] as String?;
    final uri = uriValue == null ? null : _safeUri(uriValue);
    return PreviewRegistrySource(
      contents: contents,
      uri: uri,
    );
  }
}

class PreviewDocumentPayload {
  const PreviewDocumentPayload({
    required this.text,
    this.uri,
    this.displayName,
  });

  final String text;
  final Uri? uri;
  final String? displayName;

  static PreviewDocumentPayload? fromJson(Object? json) {
    if (json == null) {
      return null;
    }
    if (json is String) {
      return PreviewDocumentPayload(text: json);
    }
    if (json is! Map) {
      return null;
    }
    final text = (json['text'] as String?) ?? '';
    final uri = _resolveUri(
      json['uri'] as String?,
      json['path'] as String?,
    );
    final displayName = json['displayName'] as String?;
    return PreviewDocumentPayload(
      text: text,
      uri: uri,
      displayName: displayName,
    );
  }
}

class PreviewVmData {
  const PreviewVmData({
    this.values = const {},
    this.listenables = const {},
    this.commands = const {},
  });

  final Map<String, Object?> values;
  final Map<String, Object?> listenables;
  final Map<String, PreviewCommandData> commands;

  static PreviewVmData fromJson(Object? json) {
    if (json == null) {
      return const PreviewVmData();
    }
    if (json is String) {
      try {
        final decoded = jsonDecode(json);
        return fromJson(decoded);
      } catch (_) {
        return const PreviewVmData();
      }
    }
    if (json is! Map) {
      return const PreviewVmData();
    }
    return PreviewVmData(
      values: _stringKeyedMap(json['values']),
      listenables: _stringKeyedMap(json['listenableValues'] ?? json['listenables']),
      commands: _parseCommands(json['commands']),
    );
  }

  static Map<String, Object?> _stringKeyedMap(Object? source) {
    if (source is Map) {
      return source.map(
        (key, value) => MapEntry(key.toString(), value),
      );
    }
    return const {};
  }

  static Map<String, PreviewCommandData> _parseCommands(Object? source) {
    if (source is! Map) {
      return const {};
    }
    final commands = <String, PreviewCommandData>{};
    source.forEach((key, value) {
      final commandData = PreviewCommandData.fromJson(value);
      if (commandData != null) {
        commands[key.toString()] = commandData;
      }
    });
    return commands;
  }
}

class PreviewCommandData {
  const PreviewCommandData({
    this.enabled = true,
    this.label,
    this.logInvocation = true,
  });

  final bool enabled;
  final String? label;
  final bool logInvocation;

  static PreviewCommandData? fromJson(Object? json) {
    if (json == null) {
      return const PreviewCommandData();
    }
    if (json is bool) {
      return PreviewCommandData(enabled: json);
    }
    if (json is String) {
      return PreviewCommandData(label: json);
    }
    if (json is! Map) {
      return const PreviewCommandData();
    }
    return PreviewCommandData(
      enabled: json['enabled'] as bool? ?? true,
      label: json['label'] as String?,
      logInvocation: json['logInvocation'] as bool? ?? true,
    );
  }
}

Uri? _resolveUri(String? uri, String? path) {
  if (uri != null && uri.isNotEmpty) {
    return _safeUri(uri);
  }
  if (path != null && path.isNotEmpty) {
    return Uri.file(path);
  }
  return null;
}

Uri? _safeUri(String value) {
  try {
    return Uri.parse(value);
  } catch (_) {
    return null;
  }
}
