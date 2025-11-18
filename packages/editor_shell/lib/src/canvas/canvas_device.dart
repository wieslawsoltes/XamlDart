import 'package:flutter/material.dart';

@immutable
class CanvasDeviceProfile {
  const CanvasDeviceProfile({
    required this.id,
    required this.displayName,
    required this.logicalSize,
    required this.safeArea,
    required this.devicePixelRatio,
    required this.kind,
  });

  final String id;
  final String displayName;
  final Size logicalSize;
  final EdgeInsets safeArea;
  final double devicePixelRatio;
  final DeviceKind kind;

  Size get previewSize => logicalSize / devicePixelRatio;
}

enum DeviceKind { phone, tablet, desktop }

class CanvasDeviceProfiles {
  const CanvasDeviceProfiles._();

  static const CanvasDeviceProfile phone = CanvasDeviceProfile(
    id: 'iphone14',
    displayName: 'Phone • 390×844',
    logicalSize: Size(390, 844),
    safeArea: EdgeInsets.fromLTRB(0, 47, 0, 34),
    devicePixelRatio: 3,
    kind: DeviceKind.phone,
  );

  static const CanvasDeviceProfile tablet = CanvasDeviceProfile(
    id: 'ipad_pro',
    displayName: 'Tablet • 1024×1366',
    logicalSize: Size(1024, 1366),
    safeArea: EdgeInsets.fromLTRB(0, 48, 0, 32),
    devicePixelRatio: 2,
    kind: DeviceKind.tablet,
  );

  static const CanvasDeviceProfile desktop = CanvasDeviceProfile(
    id: 'desktop',
    displayName: 'Desktop • 1280×800',
    logicalSize: Size(1280, 800),
    safeArea: EdgeInsets.all(24),
    devicePixelRatio: 1,
    kind: DeviceKind.desktop,
  );

  static const List<CanvasDeviceProfile> all = <CanvasDeviceProfile>[
    phone,
    tablet,
    desktop,
  ];
}
