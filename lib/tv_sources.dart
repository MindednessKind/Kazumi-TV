import 'package:flutter/material.dart';
import 'package:kazumi/tv_controls.dart';
import 'package:kazumi/tv_navigation.dart';

class TvSourceGrid extends StatefulWidget {
  const TvSourceGrid({super.key, required this.sources, required this.choose});
  final List<({String name, String status, bool ready})> sources;
  final ValueChanged<int> choose;

  @override
  State<TvSourceGrid> createState() => _TvSourceGridState();
}

class _TvSourceGridState extends State<TvSourceGrid> {
  final controller = ScrollController();

  @override
  void dispose() {
    if (TvNavigation.sourceGrid?.controller == controller)
      TvNavigation.sourceGrid = null;
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    TvNavigation.sourceGrid = (
      prefix: 'source-',
      controller: controller,
      columns: 3,
      count: widget.sources.length,
      stride: 88,
    );
    return GridView.builder(
      controller: controller,
      key: const PageStorageKey('tv-source-grid'),
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        mainAxisExtent: 80,
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
      ),
      itemCount: widget.sources.length,
      itemBuilder: (context, index) {
        final source = widget.sources[index];
        return Semantics(
          identifier: 'source-$index',
          label: '${source.name}，${source.status}',
          container: true,
          button: true,
          excludeSemantics: true,
          onTap: () => widget.choose(index),
          child: Material(
            color: source.ready
                ? colors.primaryContainer
                : colors.surfaceContainer,
            borderRadius: BorderRadius.circular(14),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => widget.choose(index),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Row(
                  children: [
                    Icon(
                      source.ready
                          ? Icons.play_circle_fill_rounded
                          : Icons.live_tv_rounded,
                      size: 26,
                      color: source.ready
                          ? colors.onPrimaryContainer
                          : colors.onSurfaceVariant,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            source.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: source.ready
                                  ? colors.onPrimaryContainer
                                  : colors.onSurface,
                              fontSize: 18,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            source.status,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: source.ready
                                  ? colors.onPrimaryContainer
                                  : colors.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class TvCodeKeyboard extends StatefulWidget {
  const TvCodeKeyboard({
    super.key,
    required this.controller,
    required this.submit,
    required this.reload,
    required this.cancel,
  });
  final TextEditingController controller;
  final VoidCallback submit, reload, cancel;
  @override
  State<TvCodeKeyboard> createState() => _TvCodeKeyboardState();
}

class _TvCodeKeyboardState extends State<TvCodeKeyboard> {
  bool upper = false;

  @override
  Widget build(BuildContext context) {
    final keys = upper
        ? '1234567890ABCDEFGHIJKLMNOPQRSTUVWXYZ'
        : '1234567890abcdefghijklmnopqrstuvwxyz';
    final controller = widget.controller;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (int start = 0; start < keys.length; start += 6)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: TvRow(
              group: 'code$start',
              height: 38,
              active: -1,
              labels: keys.substring(start, start + 6).split(''),
              choose: (index) => controller.text += keys[start + index],
            ),
          ),
        TvRow(
          group: 'codeEdit',
          height: 40,
          active: -1,
          labels: [upper ? '小写' : '大写', '删除', '清空'],
          choose: (index) {
            if (index == 0) setState(() => upper = !upper);
            if (index == 1 && controller.text.isNotEmpty) {
              controller.text = controller.text.substring(
                0,
                controller.text.length - 1,
              );
            }
            if (index == 2) controller.clear();
          },
        ),
        const SizedBox(height: 5),
        TvRow(
          group: 'codeAction',
          height: 42,
          active: 2,
          labels: const ['返回', '换一张', '验证'],
          choose: (index) =>
              [widget.cancel, widget.reload, widget.submit][index](),
        ),
      ],
    );
  }
}
