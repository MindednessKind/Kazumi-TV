import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

enum TvPlayerAction {
  rewind,
  forward,
  previous,
  next,
  play,
  pause,
  toggle,
  settings,
  resolution,
  speed,
  aspect,
  danmaku,
  episodes,
}

class TvPauseMenu extends ValueNotifier<TvPlayerAction?> {
  TvPauseMenu() : super(null);

  static const actions = [
    TvPlayerAction.resolution,
    TvPlayerAction.speed,
    TvPlayerAction.aspect,
    TvPlayerAction.danmaku,
    TvPlayerAction.episodes,
    TvPlayerAction.settings,
  ];

  bool leave() {
    if (value == null) return false;
    value = null;
    return true;
  }

  bool handleDirection(KeyEvent event) {
    final key = event.logicalKey;
    if (value == null) {
      if (key != LogicalKeyboardKey.arrowDown) return false;
      if (event is KeyDownEvent) value = actions.first;
      return true;
    }
    if (key == LogicalKeyboardKey.arrowUp) {
      if (event is KeyDownEvent) leave();
      return true;
    }
    if (key == LogicalKeyboardKey.arrowDown) return true;
    if (key != LogicalKeyboardKey.arrowLeft &&
        key != LogicalKeyboardKey.arrowRight)
      return false;
    if (event is KeyDownEvent || event is KeyRepeatEvent) {
      final delta = key == LogicalKeyboardKey.arrowRight ? 1 : -1;
      value =
          actions[(actions.indexOf(value!) + delta).clamp(
            0,
            actions.length - 1,
          )];
    }
    return true;
  }
}

class TvPlaybackKeys {
  TvPlaybackKeys({
    required this.active,
    required this.dispatch,
    this.pauseMenu,
  });

  final TvPauseMenu? Function()? pauseMenu;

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
        if (short && active()) {
          dispatch(pauseMenu?.call()?.value ?? TvPlayerAction.toggle);
        }
      }
      return true;
    }
    if (!active()) return false;
    if (pauseMenu?.call()?.handleDirection(event) == true) {
      if (event is KeyDownEvent) cancel();
      return true;
    }
    if (key == LogicalKeyboardKey.select ||
        key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.gameButtonA ||
        key == LogicalKeyboardKey.numpadEnter) {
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
      LogicalKeyboardKey.mediaPlay => TvPlayerAction.play,
      LogicalKeyboardKey.mediaPause => TvPlayerAction.pause,
      LogicalKeyboardKey.mediaPlayPause => TvPlayerAction.toggle,
      LogicalKeyboardKey.mediaTrackNext => TvPlayerAction.next,
      LogicalKeyboardKey.mediaTrackPrevious => TvPlayerAction.previous,
      LogicalKeyboardKey.mediaRewind ||
      LogicalKeyboardKey.arrowLeft => TvPlayerAction.rewind,
      LogicalKeyboardKey.mediaFastForward ||
      LogicalKeyboardKey.arrowRight => TvPlayerAction.forward,
      LogicalKeyboardKey.arrowUp => TvPlayerAction.previous,
      LogicalKeyboardKey.arrowDown => TvPlayerAction.next,
      LogicalKeyboardKey.mediaTopMenu ||
      LogicalKeyboardKey.tvContentsMenu ||
      LogicalKeyboardKey.contextMenu => TvPlayerAction.settings,
      _ => null,
    };
    if (action == null) return false;
    final seek =
        action == TvPlayerAction.rewind || action == TvPlayerAction.forward;
    if (event is KeyDownEvent || (seek && event is KeyRepeatEvent)) {
      cancel();
      dispatch(action);
    }
    return true;
  }
}

/// Only a second Back on the video itself leaves playback. Dialog routes
/// consume their own Back events before this scope is consulted.
class TvPlaybackBackScope extends StatefulWidget {
  const TvPlaybackBackScope({
    super.key,
    required this.enabled,
    required this.closePanel,
    required this.beforeExit,
    required this.child,
  });

  final bool enabled;
  final bool Function() closePanel;
  final VoidCallback beforeExit;
  final Widget child;

  @override
  State<TvPlaybackBackScope> createState() => TvPlaybackBackScopeState();
}

class TvPlaybackBackScopeState extends State<TvPlaybackBackScope> {
  Timer? _timeout;

  @override
  void initState() {
    super.initState();
    FocusManager.instance.addEarlyKeyEventHandler(_handleExitKey);
  }

  KeyEventResult _handleExitKey(KeyEvent event) {
    if (!widget.enabled ||
        (event.logicalKey != LogicalKeyboardKey.escape &&
            event.logicalKey != LogicalKeyboardKey.goBack) ||
        ModalRoute.of(context)?.isCurrent != true) {
      return KeyEventResult.ignored;
    }
    if (event is KeyDownEvent) unawaited(Navigator.of(context).maybePop());
    return KeyEventResult.handled;
  }

  void reset() {
    if (_timeout == null) return;
    _timeout!.cancel();
    setState(() => _timeout = null);
  }

  @override
  void didUpdateWidget(TvPlaybackBackScope oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.enabled) {
      _timeout?.cancel();
      _timeout = null;
    }
  }

  @override
  void dispose() {
    FocusManager.instance.removeEarlyKeyEventHandler(_handleExitKey);
    _timeout?.cancel();
    super.dispose();
  }

  void _back(bool didPop, Object? result) {
    if (didPop || !widget.enabled || ModalRoute.of(context)?.isCurrent != true)
      return;
    if (widget.closePanel()) {
      reset();
      return;
    }
    if (_timeout?.isActive == true) {
      reset();
      widget.beforeExit();
      Navigator.of(context).pop();
      return;
    }
    setState(() => _timeout = Timer(const Duration(seconds: 2), reset));
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !widget.enabled,
    onPopInvokedWithResult: _back,
    child: Stack(
      fit: StackFit.expand,
      children: [
        widget.child,
        if (_timeout != null)
          const Positioned(
            left: 0,
            right: 0,
            bottom: 72,
            child: IgnorePointer(
              child: Center(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: Color(0xE6101622),
                    borderRadius: BorderRadius.all(Radius.circular(12)),
                  ),
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: 26, vertical: 12),
                    child: Text(
                      '再按一次返回键退出播放',
                      style: TextStyle(
                        inherit: false,
                        color: Colors.white,
                        fontSize: 19,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

Future<bool> confirmTvEpisode(
  BuildContext context, {
  required bool next,
  required String title,
}) async {
  return await showDialog<bool>(
        context: context,
        builder: (dialog) => AlertDialog(
          title: Text(next ? '切换到下一集？' : '切换到上一集？'),
          content: Text(title, maxLines: 2, overflow: TextOverflow.ellipsis),
          actions: [
            FilledButton(
              onPressed: () => Navigator.pop(dialog, true),
              child: const Text('确认切换'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(dialog, false),
              child: const Text('取消'),
            ),
          ],
        ),
      ) ??
      false;
}
