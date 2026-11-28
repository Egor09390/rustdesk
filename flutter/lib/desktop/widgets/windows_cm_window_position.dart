import 'package:flutter/material.dart';
import 'package:window_manager/window_manager.dart';
import 'package:window_size/window_size.dart' as window_size;

Future<void> setWindowsCmWindowBounds(
  Size size, {
  Alignment alignment = Alignment.topRight,
}) async {
  try {
    final window = await window_size.getWindowInfo();
    final screen = window.screen;
    if (screen != null) {
      // Keep monitor coordinates and window dimensions in physical pixels.
      final scaledSize = size * window.scaleFactor;
      await windowManager.setBounds(
        alignment.inscribe(scaledSize, screen.visibleFrame),
        ignoreDevicePixelRatio: true,
      );
      return;
    }
  } catch (e) {
    debugPrint('Failed to set the CM window bounds for its screen: $e');
  }
  await windowManager.setSizeAlignment(size, alignment);
}
