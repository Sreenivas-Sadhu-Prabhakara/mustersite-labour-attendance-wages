/// Hands the store and the camera down the widget tree.
library;

import 'package:flutter/material.dart';

import '../data/photo_capture.dart';
import '../data/site_store.dart';

class SiteScope extends InheritedNotifier<SiteStore> {
  const SiteScope({
    required SiteStore super.notifier,
    required super.child,
    super.key,
  });

  static SiteStore of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<SiteScope>();
    assert(scope?.notifier != null, 'SiteScope is missing above this widget');
    return scope!.notifier!;
  }
}

class CameraScope extends InheritedWidget {
  const CameraScope({required this.camera, required super.child, super.key});

  final PhotoCapture camera;

  static PhotoCapture of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<CameraScope>();
    assert(scope != null, 'CameraScope is missing above this widget');
    return scope!.camera;
  }

  @override
  bool updateShouldNotify(CameraScope oldWidget) => camera != oldWidget.camera;
}
