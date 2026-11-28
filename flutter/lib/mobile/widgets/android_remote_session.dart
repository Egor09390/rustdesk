import 'dart:math' as math;

import 'package:flutter/widgets.dart';

const kAndroidScrollSensitivityOption = 'android-scroll-sensitivity';
const kDefaultAndroidScrollSensitivity = 1.0;
const kMinAndroidScrollSensitivity = 0.5;
const kMaxAndroidScrollSensitivity = 2.0;

double androidScrollSensitivityFromOption(String value) {
  final parsed = double.tryParse(value);
  return parsed == null || !parsed.isFinite
      ? kDefaultAndroidScrollSensitivity
      : parsed.clamp(kMinAndroidScrollSensitivity, kMaxAndroidScrollSensitivity)
          .toDouble();
}

Duration androidSecondFingerGrace(double sensitivity) =>
    Duration(milliseconds: (50 + 50 * sensitivity).round());

/// Returns null while there is too little movement to classify the gesture.
bool? isAndroidVerticalSwipe(Offset first, Offset second,
    {bool allowAnchoredPinch = false}) {
  final traveled = math.max(first.distance, second.distance);
  if (traveled < 8 ||
      (math.min(first.distance, second.distance) < 3 &&
          (!allowAnchoredPinch || traveled < 24))) {
    return null;
  }
  return first.dy * second.dy > 0 &&
      (first.dy + second.dy).abs() > (first.dx + second.dx).abs() &&
      (first - second).distance < (first + second).distance / 2;
}

double androidRemoteMinScale(Size viewport, Size display) {
  if (viewport.isEmpty || display.isEmpty) return 0;
  return math.min(
      viewport.width / display.width, viewport.height / display.height);
}

Offset clampAndroidRemoteOffset(
    Offset offset, Size viewport, Size scaledDisplay) {
  if (viewport.isEmpty || scaledDisplay.isEmpty) return offset;
  double clampAxis(double value, double gap) =>
      gap >= 0 ? gap / 2 : value.clamp(gap, 0.0).toDouble();
  return Offset(
    clampAxis(offset.dx, viewport.width - scaledDisplay.width),
    (viewport.height - scaledDisplay.height) / 2,
  );
}
