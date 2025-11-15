library xaml_runtime_loader_loader;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:dart2xaml/dart2xaml.dart';

import 'adapter_registry.dart';
import 'runtime_parser.dart';

class RuntimeXamlLoader {
  RuntimeXamlLoader({
    required this.parser,
    required this.adapterRegistry,
    CacheStore? cacheStore,
    this.assetResolver,
  }) : cacheStore = cacheStore ?? MemoryCacheStore();

  final RuntimeXamlParser parser;
  final ViewModelAdapterRegistry adapterRegistry;
  final CacheStore cacheStore;
  final AssetResolver? assetResolver;

  Future<RuntimeXamlDocument> loadFromString(
    String contents, {
    Uri? uri,
    bool cacheResult = false,
  }) async {
    final document = parser.parse(contents, uri: uri);
    if (cacheResult && uri != null) {
      await cacheStore.write(uri.toString(), contents);
    }
    return document;
  }

  Future<RuntimeXamlDocument> loadFromAsset(
    String assetPath, {
    bool useCache = true,
  }) async {
    final uriKey = 'asset://$assetPath';
    if (useCache) {
      final cached = await cacheStore.read(uriKey);
      if (cached != null) {
        return parser.parse(cached);
      }
    }
    final resolver = assetResolver ?? _defaultAssetResolver;
    final contents = await resolver(assetPath);
    final document = parser.parse(contents);
    if (useCache) {
      await cacheStore.write(uriKey, contents);
    }
    return document;
  }
}

typedef AssetResolver = Future<String> Function(String assetPath);

abstract class CacheStore {
  Future<void> write(String key, String contents);
  Future<String?> read(String key);
}

class MemoryCacheStore implements CacheStore {
  final Map<String, String> _store = {};

  @override
  Future<String?> read(String key) async => _store[key];

  @override
  Future<void> write(String key, String contents) async {
    _store[key] = contents;
  }
}

Future<String> _defaultAssetResolver(String assetPath) async {
  return rootBundle.loadString(assetPath);
}
