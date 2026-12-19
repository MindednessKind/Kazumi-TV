import 'package:flutter/material.dart';
import 'package:kazumi/tv_navigation.dart';

class TvRow extends StatelessWidget {
  const TvRow({
    super.key,
    required this.group,
    required this.labels,
    required this.active,
    required this.choose,
    this.icons,
    this.height = 42,
    this.focused,
  });
  final int? focused;
  final String group;
  final List<String> labels;
  final List<IconData>? icons;
  final int active;
  final ValueChanged<int> choose;
  final double height;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final top = group == 'top';
    final filter =
        group.startsWith('tags') || group == 'days' || group == 'library';
    Color foreground(int i) => focused == i || (group == 'info' && active == i)
        ? colors.onPrimary
        : active == i
        ? colors.primary
        : colors.onSurface;
    return SizedBox(
      height: height,
      child: Row(
        children: [
          for (int index = 0; index < labels.length; index++)
            Expanded(
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: group == 'info' ? 7 : 4,
                ),
                child: Semantics(
                  container: true,
                  identifier: 'tv-$group-$index',
                  button: true,
                  selected: active == index,
                  label: labels[index],
                  excludeSemantics: true,
                  onTap: () => choose(index),
                  child: Material(
                    color:
                        focused == index || (group == 'info' && active == index)
                        ? colors.primary
                        : active == index
                        ? colors.primary.withValues(alpha: .16)
                        : top || filter
                        ? Colors.transparent
                        : colors.surfaceContainerHigh,
                    borderRadius: BorderRadius.circular(top ? 24 : 10),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: () => choose(index),
                      child: Center(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 7),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (icons != null) ...[
                                  Icon(
                                    icons![index],
                                    size: 20,
                                    color: foreground(index),
                                  ),
                                  const SizedBox(width: 7),
                                ],
                                Text(
                                  labels[index],
                                  style: TextStyle(
                                    fontSize: top
                                        ? 19
                                        : filter
                                        ? 17
                                        : 18,
                                    color: foreground(index),
                                    fontWeight: active == index
                                        ? FontWeight.w800
                                        : FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          ),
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
}

class TvInfoTabs extends StatelessWidget {
  const TvInfoTabs({super.key, required this.controller, required this.labels});

  final TabController controller;
  final List<String> labels;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(24, 14, 24, 12),
    child: ListenableBuilder(
      listenable: controller,
      builder: (_, child) => TvRow(
        group: 'info',
        active: controller.index,
        height: 52,
        labels: labels,
        icons: const [
          Icons.movie_outlined,
          Icons.forum_outlined,
          Icons.people_outline_rounded,
          Icons.account_tree_outlined,
          Icons.badge_outlined,
        ],
        choose: (index) => controller.index = index,
      ),
    ),
  );
}

class TvHeader extends StatefulWidget {
  const TvHeader({super.key, required this.active, required this.choose});
  final int active;
  final ValueChanged<int> choose;

  @override
  State<TvHeader> createState() => _TvHeaderState();
}

class _TvHeaderState extends State<TvHeader> implements HeaderTarget {
  int? focused;
  @override
  int get active => widget.active;
  @override
  bool get visible => mounted && (ModalRoute.of(context)?.isCurrent ?? true);
  @override
  int? get position => focused;
  @override
  void focusAt(int? index) => setState(() => focused = index);
  @override
  void choose(int index) {
    focusAt(index);
    widget.choose(index);
  }

  @override
  void didUpdateWidget(covariant TvHeader oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (focused != null && oldWidget.active != active) focused = active;
  }

  @override
  void initState() {
    super.initState();
    focused = active;
    TvNavigation.header = this;
  }

  @override
  void dispose() {
    if (TvNavigation.header == this) TvNavigation.header = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 10, 20, 8),
    child: Row(
      children: [
        if (MediaQuery.sizeOf(context).width >= 760) ...[
          Icon(
            Icons.live_tv_rounded,
            size: 30,
            color: Theme.of(context).colorScheme.primary,
          ),
          const SizedBox(width: 9),
          const Text(
            'Kazumi',
            style: TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.w900,
              letterSpacing: -1,
            ),
          ),
          const SizedBox(width: 28),
        ],
        Expanded(
          child: TvRow(
            group: 'top',
            active: active,
            focused: focused,
            height: 48,
            labels: const ['推荐', '时间表', '追番', '我的', '搜索'],
            icons: const [
              Icons.home_rounded,
              Icons.calendar_month_rounded,
              Icons.favorite_rounded,
              Icons.person_rounded,
              Icons.search_rounded,
            ],
            choose: choose,
          ),
        ),
        if (MediaQuery.sizeOf(context).width >= 1040)
          Padding(
            padding: const EdgeInsets.only(left: 28, right: 6),
            child: Text(
              focused == null ? '返回键回顶部' : '↓  进入栏目',
              style: TextStyle(
                fontSize: 16,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
      ],
    ),
  );
}
