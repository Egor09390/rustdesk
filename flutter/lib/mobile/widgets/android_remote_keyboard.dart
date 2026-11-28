import 'package:flutter/widgets.dart';

class AndroidRemoteKeyboard {
  AndroidRemoteKeyboard({
    required this.editor,
    required this.remote,
    required this.allowInput,
  });

  final FocusNode editor;
  final FocusNode remote;
  final Future<bool> Function() allowInput;

  Object? _pendingShow;

  bool get isOpening => _pendingShow != null;

  Future<void> show({required VoidCallback beforeFocus}) async {
    if (isOpening || editor.hasFocus) return;
    final request = Object();
    _pendingShow = request;
    try {
      final allowed = await allowInput();
      if (!allowed || _pendingShow != request || editor.context == null) return;
      beforeFocus();
      editor.requestFocus();
    } finally {
      if (_pendingShow == request) _pendingShow = null;
    }
  }

  void cancelPendingShow() => _pendingShow = null;

  void dismiss() {
    cancelPendingShow();
    final editorHadFocus = editor.hasFocus;
    editor.unfocus(disposition: UnfocusDisposition.previouslyFocusedChild);
    if (editorHadFocus) remote.requestFocus();
  }
}
