import 'package:flutter/material.dart';
import 'package:kazumi/tv_controls.dart';
import 'package:kazumi/tv_playback.dart';
import 'package:kazumi/utils/format.dart';

class TvPauseBar extends StatelessWidget {
  const TvPauseBar({
    super.key,
    required this.menu,
    required this.title,
    required this.position,
    required this.duration,
    required this.speed,
    required this.danmaku,
    required this.choose,
  });

  final TvPauseMenu menu;
  final String title;
  final Duration position;
  final Duration duration;
  final double speed;
  final bool danmaku;
  final ValueChanged<TvPlayerAction> choose;

  String _label(TvPlayerAction action) => switch (action) {
    TvPlayerAction.resolution => '超分辨率',
    TvPlayerAction.speed => '倍速 $speed×',
    TvPlayerAction.aspect => '画面比例',
    TvPlayerAction.danmaku => danmaku ? '关闭弹幕' : '开启弹幕',
    TvPlayerAction.episodes => '选集',
    TvPlayerAction.settings => '播放设置',
    _ => throw ArgumentError.value(action),
  };

  @override
  Widget build(BuildContext context) {
    final progress = duration.inMilliseconds > 0
        ? (position.inMilliseconds / duration.inMilliseconds).clamp(0.0, 1.0)
        : 0.0;
    return ValueListenableBuilder<TvPlayerAction?>(
      valueListenable: menu,
      builder: (context, focused, _) => DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            stops: [0, .38, 1],
            colors: [Colors.transparent, Color(0xCC071120), Color(0xFA071120)],
          ),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(32, 52, 32, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.pause_circle_filled_rounded,
                      color: Colors.white,
                      size: 32,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 22,
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      '${durationToString(position)} / ${durationToString(duration)}',
                      style: const TextStyle(
                        fontSize: 17,
                        color: Colors.white,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                LinearProgressIndicator(
                  value: progress,
                  minHeight: 5,
                  borderRadius: BorderRadius.circular(4),
                  color: const Color(0xFF95D4FF),
                  backgroundColor: Colors.white30,
                ),
                const SizedBox(height: 18),
                TvRow(
                  group: 'pause',
                  active: -1,
                  focused: focused == null
                      ? null
                      : TvPauseMenu.actions.indexOf(focused),
                  height: 52,
                  labels: TvPauseMenu.actions.map(_label).toList(),
                  choose: (i) => choose(TvPauseMenu.actions[i]),
                ),
                const SizedBox(height: 12),
                Text(
                  focused == null
                      ? 'OK  继续播放      ↓  进入设置栏'
                      : '← →  选择      OK  确认      ↑  返回暂停画面',
                  style: const TextStyle(color: Colors.white, fontSize: 16),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

Future<T?> showTvPlaybackChoices<T>(
  BuildContext context, {
  required String title,
  required List<T> values,
  required T selected,
  required String Function(T) label,
}) {
  const columns = 6;
  final current = values.indexOf(selected);
  return showDialog<T>(
    context: context,
    builder: (dialog) => AlertDialog(
      title: Text(title),
      content: SizedBox(
        width: 660,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (int start = 0; start < values.length; start += columns)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: TvRow(
                    group: 'choice$start',
                    active: current - start,
                    height: 48,
                    labels: values
                        .skip(start)
                        .take(columns)
                        .map(label)
                        .toList(),
                    choose: (i) => Navigator.pop(dialog, values[start + i]),
                  ),
                ),
            ],
          ),
        ),
      ),
    ),
  );
}
