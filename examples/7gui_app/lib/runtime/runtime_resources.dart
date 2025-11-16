import 'package:flutter/material.dart';
import 'package:xaml_runtime/runtime.dart';

ResourceDictionary buildRuntimeResourceDictionary() {
  return ResourceDictionary()
    ..set(
      'RuntimeTitleStyle',
      const TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
    )
    ..set(
      'RuntimeSubtitleStyle',
      const TextStyle(color: Colors.grey),
    )
    ..set(
      'RuntimeLabelStyle',
      const TextStyle(color: Colors.grey),
    )
    ..set(
      'RuntimeCounterValueStyle',
      const TextStyle(fontSize: 48, fontWeight: FontWeight.bold, color: Colors.black87),
    )
    ..set(
      'RuntimeCounterPositiveStyle',
      const TextStyle(fontSize: 48, fontWeight: FontWeight.bold, color: Colors.teal),
    )
    ..set(
      'RuntimePositiveBannerColor',
      const Color(0xFFE0F2F1),
    )
    ..set(
      'RuntimeNeutralBannerColor',
      const Color(0xFFFFF3E0),
    )
    ..set(
      'RuntimePositiveBannerText',
      const TextStyle(color: Colors.teal, fontWeight: FontWeight.w500),
    )
    ..set(
      'RuntimeNeutralBannerText',
      const TextStyle(color: Colors.deepOrange),
    )
    ..set(
      'RuntimeHistoryTitleStyle',
      const TextStyle(fontWeight: FontWeight.w600),
    )
    ..set(
      'RuntimeHistoryEntryStyle',
      const TextStyle(color: Colors.black87),
    )
    ..set(
      'RuntimeHistoryPlaceholderStyle',
      const TextStyle(color: Colors.grey),
    );
}
