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

  test('a tall remote display fits a landscape viewport', () {
    const viewport = Size(800, 600);
    const display = Size(500, 1000);
    final scale = androidRemoteMinScale(viewport, display);
    expect(scale, 0.6);
    expect(clampAndroidRemoteOffset(const Offset(-200, 70), viewport,
        display * scale), const Offset(250, 0));
  });

  test('zooming out fits the entire remote desktop in either orientation', () {
    const display = Size(1920, 1080);
    const portrait = Size(432, 816);
    const landscape = Size(816, 432);

    final portraitFrame = display * androidRemoteMinScale(portrait, display);
    final landscapeFrame = display * androidRemoteMinScale(landscape, display);
    expect(portraitFrame, const Size(432, 243));
    expect(landscapeFrame, const Size(768, 432));
    const dragOffset = Offset(-250, 100);
    expect(clampAndroidRemoteOffset(dragOffset, portrait, portraitFrame),
        const Offset(0, 286.5));
    expect(clampAndroidRemoteOffset(dragOffset, landscape, landscapeFrame),
        const Offset(24, 0));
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
