import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_hbb/mobile/widgets/android_remote_keyboard.dart';
import 'package:flutter_hbb/mobile/widgets/android_remote_session.dart';
import 'package:flutter_hbb/mobile/widgets/android_remote_toolbar.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Android opens the keyboard once and returns focus when closed',
      (tester) async {
    final editor = FocusNode();
    final remote = FocusNode();
    final text = TextEditingController();
    addTearDown(editor.dispose);
    addTearDown(remote.dispose);
    addTearDown(text.dispose);

    final allowed = Completer<bool>();
    var enableRequests = 0;
    var focusRequests = 0;
    final keyboard = AndroidRemoteKeyboard(
      editor: editor,
      remote: remote,
      allowInput: () {
        enableRequests++;
        return allowed.future;
      },
    );
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Column(children: [
          Focus(focusNode: remote, child: const SizedBox()),
          SizedBox(
            width: 0,
            height: 0,
            child: TextField(focusNode: editor, controller: text),
          ),
        ]),
      ),
    ));
    remote.requestFocus();
    await tester.pump();
    tester.testTextInput.log.clear();

    final first = keyboard.show(beforeFocus: () {
      focusRequests++;
      text.value = const TextEditingValue(
        text: 'seed',
        selection: TextSelection.collapsed(offset: 4),
      );
    });
    await keyboard.show(beforeFocus: () => focusRequests++);
    expect(enableRequests, 1);
    expect(remote.hasPrimaryFocus, isTrue);
    expect(tester.testTextInput.log, isEmpty);

    allowed.complete(true);
    await first;
    await tester.pump();
    final connectionRequests = tester.testTextInput.log.where((call) =>
        call.method == 'TextInput.setClient' ||
        call.method == 'TextInput.show' ||
        call.method == 'TextInput.hide' ||
        call.method == 'TextInput.clearClient');
    final initialRequests = connectionRequests.length;
    await keyboard.show(beforeFocus: () => focusRequests++);
    await tester.pump();
    expect(focusRequests, 1);
    expect(editor.hasPrimaryFocus, isTrue);
    expect(connectionRequests, hasLength(initialRequests));
    expect(
      tester.testTextInput.log
          .where((call) => call.method == 'TextInput.setClient'),
      hasLength(1),
    );
    expect(
      tester.testTextInput.log.where((call) => call.method == 'TextInput.show'),
      isNotEmpty,
    );
    expect(
      tester.testTextInput.log.where((call) => call.method == 'TextInput.hide'),
      isEmpty,
    );

    keyboard.dismiss();
    await tester.pump();
    expect(remote.hasPrimaryFocus, isTrue);
    expect(
      tester.testTextInput.log.where((call) => call.method == 'TextInput.hide'),
      hasLength(1),
    );
  });

  testWidgets('dismissing a pending Android keyboard does not reopen it',
      (tester) async {
    final editor = FocusNode();
    final remote = FocusNode();
    addTearDown(editor.dispose);
    addTearDown(remote.dispose);
    final allowed = Completer<bool>();
    final keyboard = AndroidRemoteKeyboard(
      editor: editor,
      remote: remote,
      allowInput: () => allowed.future,
    );
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: TextField(focusNode: editor)),
    ));

    final show = keyboard.show(beforeFocus: () => fail('Unexpected reopen'));
    keyboard.dismiss();
    allowed.complete(true);
    await show;
    await tester.pump();
    expect(editor.hasFocus, isFalse);
  });

  for (final width in [280.0, 384.0, 720.0]) {
    testWidgets('Android toolbar spaces the controls at width $width',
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
      final display = tester.getRect(find.widgetWithIcon(IconButton, Icons.tv));
      final keyboard =
          tester.getRect(find.widgetWithIcon(IconButton, Icons.keyboard));
      final mouse = tester.getRect(find.widgetWithIcon(IconButton, Icons.mouse));
      final menu = find.widgetWithIcon(IconButton, Icons.more_vert);
      final last = tester.getRect(menu);
      final collapse = find.widgetWithIcon(IconButton, Icons.expand_more);
      final arrow = tester.getRect(collapse);
      final centerGap = keyboard.left - display.right;
      expect(display.left - first.right, closeTo(first.width / 8, 0.01));
      expect(centerGap, greaterThanOrEqualTo(5));
      expect(mouse.left - keyboard.right, closeTo(centerGap, 0.01));
      expect(keyboard.center.dx, closeTo(viewport.center.dx, 0.01));
      expect(last.left - mouse.right, closeTo(last.width / 8, 0.01));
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
