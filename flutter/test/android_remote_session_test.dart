import 'package:flutter/material.dart';
import 'package:flutter_hbb/mobile/widgets/android_remote_session.dart';
import 'package:flutter_hbb/mobile/widgets/android_remote_toolbar.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final width in [280.0, 384.0, 720.0]) {
    testWidgets('Android toolbar separates the menu and arrow at width $width',
        (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width, 640);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);

      var menuTaps = 0;
      var expanded = true;
      await tester.pumpWidget(MaterialApp(
        theme: ThemeData(useMaterial3: false),
        home: StatefulBuilder(builder: (context, setState) {
          return Scaffold(
            bottomNavigationBar: Stack(
              alignment: Alignment.bottomCenter,
              children: [
                AndroidRemoteToolbar(
                  expanded: expanded,
                  controls: [
                    for (final icon in [
                      Icons.clear,
                      Icons.tv,
                      Icons.keyboard,
                      Icons.mouse,
                      Icons.more_vert,
                    ])
                      IconButton(
                        icon: Icon(icon),
                        onPressed:
                            icon == Icons.more_vert ? () => menuTaps++ : null,
                      ),
                  ],
                  toggle: IconButton(
                    icon:
                        Icon(expanded ? Icons.expand_more : Icons.expand_less),
                    onPressed: () => setState(() => expanded = !expanded),
                  ),
                ),
              ],
            ),
          );
        }),
      ));

      final viewport = tester.getRect(find.byType(Scaffold));
      final first =
          tester.getRect(find.widgetWithIcon(IconButton, Icons.clear));
      final menu = find.widgetWithIcon(IconButton, Icons.more_vert);
      final last = tester.getRect(menu);
      final collapse = find.widgetWithIcon(IconButton, Icons.expand_more);
      final arrow = tester.getRect(collapse);
      expect(last.right, lessThan(arrow.left));
      expect((first.left + last.right) / 2, closeTo(viewport.center.dx, 0.01));
      expect(arrow.center.dx, closeTo((last.right + viewport.right) / 2, 0.01));

      await tester.tap(menu);
      expect(menuTaps, 1);
      expect(expanded, isTrue);
      await tester.tap(collapse);
      await tester.pump();
      expect(menu, findsNothing);
      final expand = find.widgetWithIcon(IconButton, Icons.expand_less);
      expect(tester.getCenter(expand), arrow.center);

      await tester.tap(expand);
      await tester.pump();
      expect(menu, findsOneWidget);
    });
  }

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
