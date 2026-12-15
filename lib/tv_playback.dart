import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

enum TvPlayerAction { rewind, forward, previous, next, toggle, settings }

class TvPlaybackKeys {
  TvPlaybackKeys({required this.active, required this.dispatch});

  final bool Function() active;
  final ValueChanged<TvPlayerAction> dispatch;
  Timer? _hold;
  LogicalKeyboardKey? _pressed;

  void cancel() {
    _hold?.cancel();
    _hold = null;
    _pressed = null;
  }

  bool handle(KeyEvent event) {
    final key = event.logicalKey;
    if (_pressed == key) {
      if (event is KeyUpEvent) {
        final short = _hold?.isActive == true;
        cancel();
        if (short && active()) dispatch(TvPlayerAction.toggle);
      }
      return true;
    }
    if (!active()) return false;
    if (key == LogicalKeyboardKey.select || key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.gameButtonA || key == LogicalKeyboardKey.numpadEnter) {
      if (event is KeyDownEvent) {
        cancel();
        _pressed = key;
        _hold = Timer(const Duration(milliseconds: 600), () {
          if (active()) dispatch(TvPlayerAction.settings);
        });
      }
      return true;
    }
    final action = switch (key) {
      LogicalKeyboardKey.arrowLeft => TvPlayerAction.rewind,
      LogicalKeyboardKey.arrowRight => TvPlayerAction.forward,
      LogicalKeyboardKey.arrowUp => TvPlayerAction.previous,
      LogicalKeyboardKey.arrowDown => TvPlayerAction.next,
      LogicalKeyboardKey.contextMenu => TvPlayerAction.settings,
      _ => null,
    };
    if (action == null) return false;
    final seek = action == TvPlayerAction.rewind || action == TvPlayerAction.forward;
    if (event is KeyDownEvent || (seek && event is KeyRepeatEvent)) {
      cancel();
      dispatch(action);
    }
    return true;
  }
}

Future<bool> confirmTvEpisode(BuildContext context, {required bool next, required String title}) async {
  return await showDialog<bool>(context: context, builder: (dialog) => AlertDialog(
    title: Text(next ? '切换到下一集？' : '切换到上一集？'),
    content: Text(title, maxLines: 2, overflow: TextOverflow.ellipsis),
    actions: [
      FilledButton(onPressed: () => Navigator.pop(dialog, true), child: const Text('确认切换')),
      TextButton(onPressed: () => Navigator.pop(dialog, false), child: const Text('取消')),
    ],
  )) ?? false;
}
