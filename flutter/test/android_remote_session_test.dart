import 'package:flutter/widgets.dart';
import 'package:flutter_hbb/mobile/widgets/android_remote_session.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('vertical motion scrolls and opposing motion keeps pinch zoom', () {
    expect(isAndroidVerticalSwipe(const Offset(1, 18), const Offset(2, 16)),
        isTrue);
    expect(isAndroidVerticalSwipe(const Offset(0, 18), const Offset(0, -16)),
        isFalse);
    expect(isAndroidVerticalSwipe(const Offset(18, 1), const Offset(16, 2)),
        isFalse);
    expect(isAndroidVerticalSwipe(const Offset(0, 18), Offset.zero), isNull);
  });

  test('remote image fills the vertical axis when zoomed out', () {
    const viewport = Size(800, 600);
    const display = Size(500, 1000);
    final scale = androidRemoteMinScale(viewport, display);
    expect(scale, 0.6);
    expect(clampAndroidRemoteOffset(const Offset(-200, 70), viewport,
        display * scale), const Offset(250, 0));
  });

  test('zoomed image stays vertically centered while the cursor tracks sideways', () {
    const viewport = Size(800, 600);
    const scaledDisplay = Size(1600, 900);
    expect(clampAndroidRemoteOffset(const Offset(-900, -350), viewport, scaledDisplay),
        const Offset(-800, -150));
    expect(clampAndroidRemoteOffset(const Offset(60, 50), viewport, scaledDisplay),
        const Offset(0, -150));
  });
}
