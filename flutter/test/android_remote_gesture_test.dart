import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_hbb/common/widgets/gestures.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('a delayed second finger scrolls without emitting one-finger pan',
      (tester) async {
    final panStarts = <DragStartDetails>[];
    final panUpdates = <DragUpdateDetails>[];
    final scrollUpdates = <DragUpdateDetails>[];
    final scaleUpdates = <ScaleUpdateDetails>[];
    await _pumpAndroidGestureDetector(
      tester,
      onPanStart: panStarts.add,
      onPanUpdate: panUpdates.add,
      onScrollUpdate: scrollUpdates.add,
      onScaleUpdate: scaleUpdates.add,
    );

    final first = await tester.startGesture(const Offset(180, 200));
    await tester.pump(const Duration(milliseconds: 30));
    await first.moveBy(const Offset(0, 48),
        timeStamp: const Duration(milliseconds: 30));
    await tester.pump(const Duration(milliseconds: 40));
    final second = await tester.createGesture();
    await second.down(const Offset(260, 248),
        timeStamp: const Duration(milliseconds: 70));

    await first.moveBy(const Offset(0, 20),
        timeStamp: const Duration(milliseconds: 80));
    await second.moveBy(const Offset(0, 20),
        timeStamp: const Duration(milliseconds: 81));
    await first.moveBy(const Offset(0, 20),
        timeStamp: const Duration(milliseconds: 90));
    await second.moveBy(const Offset(0, 20),
        timeStamp: const Duration(milliseconds: 91));
    await second.up(timeStamp: const Duration(milliseconds: 100));
    await first.up(timeStamp: const Duration(milliseconds: 101));
    await tester.pump(const Duration(milliseconds: 250));

    expect(panStarts, isEmpty);
    expect(panUpdates, isEmpty);
    expect(scaleUpdates, isEmpty);
    expect(scrollUpdates.map((update) => update.delta.dy),
        contains(greaterThan(0)));
  });

  testWidgets('opposing finger movement produces pinch zoom', (tester) async {
    final scrollUpdates = <DragUpdateDetails>[];
    final scaleUpdates = <ScaleUpdateDetails>[];
    await _pumpAndroidGestureDetector(
      tester,
      onScrollUpdate: scrollUpdates.add,
      onScaleUpdate: scaleUpdates.add,
    );

    final first = await tester.startGesture(const Offset(220, 200));
    final second = await tester.startGesture(const Offset(220, 280));
    await first.moveBy(const Offset(0, -25),
        timeStamp: const Duration(milliseconds: 20));
    await second.moveBy(const Offset(0, 25),
        timeStamp: const Duration(milliseconds: 21));
    await first.moveBy(const Offset(0, -25),
        timeStamp: const Duration(milliseconds: 30));
    await second.moveBy(const Offset(0, 25),
        timeStamp: const Duration(milliseconds: 31));
    await second.up(timeStamp: const Duration(milliseconds: 40));
    await first.up(timeStamp: const Duration(milliseconds: 41));
    await tester.pump(const Duration(milliseconds: 250));

    expect(scrollUpdates, isEmpty);
    expect(scaleUpdates, isNotEmpty);
    expect(scaleUpdates.first.scale, 1.0);
    expect(
        scaleUpdates.map((update) => update.scale), contains(greaterThan(1)));
  });
}

Future<void> _pumpAndroidGestureDetector(
  WidgetTester tester, {
  GestureDragStartCallback? onPanStart,
  GestureDragUpdateCallback? onPanUpdate,
  required GestureDragUpdateCallback onScrollUpdate,
  required GestureScaleUpdateCallback onScaleUpdate,
}) async {
  await tester.pumpWidget(RawGestureDetector(
    gestures: {
      // Include the tap recognizer to exercise the gesture arena used remotely.
      TapGestureRecognizer:
          GestureRecognizerFactoryWithHandlers<TapGestureRecognizer>(
        TapGestureRecognizer.new,
        (recognizer) => recognizer.onTap = () {},
      ),
      CustomTouchGestureRecognizer:
          GestureRecognizerFactoryWithHandlers<CustomTouchGestureRecognizer>(
        CustomTouchGestureRecognizer.new,
        (recognizer) => recognizer
          ..androidTouchGestures = true
          ..onOneFingerPanStart = onPanStart
          ..onOneFingerPanUpdate = onPanUpdate
          ..onTwoFingerVerticalDragUpdate = onScrollUpdate
          ..onTwoFingerScaleUpdate = onScaleUpdate,
      ),
    },
    behavior: HitTestBehavior.opaque,
    child: const SizedBox.expand(),
  ));
}
