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
    return SizedBox(
      height: height,
      child: Row(
        children: [
          for (int index = 0; index < labels.length; index++)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Semantics(
                  container: true,
                  identifier: 'tv-$group-$index',
                  button: true,
                  selected: active == index,
                  label: labels[index],
                  excludeSemantics: true,
                  onTap: () => choose(index),
                  child: Material(
                    color: focused == index
                        ? colors.primary
                        : active == index
                        ? colors.primaryContainer
                        : colors.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(14),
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
                                    color: focused == index
                                        ? colors.onPrimary
                                        : colors.primary,
                                  ),
                                  const SizedBox(width: 7),
                                ],
                                Text(
                                  labels[index],
                                  style: TextStyle(
                                    fontSize: icons == null ? 16 : 18,
                                    color: focused == index
                                        ? colors.onPrimary
                                        : active == index
                                        ? colors.onPrimaryContainer
                                        : colors.onSurface,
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

class TvHeader extends StatefulWidget {
  const TvHeader({
    super.key,
    required this.active,
    required this.choose,
  });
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
        if (MediaQuery.sizeOf(context).width >= 850)
          Padding(
            padding: const EdgeInsets.only(right: 28, left: 6),
            child: Text(
              'Kazumi',
              style: TextStyle(
                color: Theme.of(context).colorScheme.primary,
                fontSize: 25,
                fontWeight: FontWeight.w800,
                letterSpacing: -.8,
              ),
            ),
          ),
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
      ],
    ),
  );
}
