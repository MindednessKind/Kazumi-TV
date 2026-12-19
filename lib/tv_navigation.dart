import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show SemanticsAction, Tristate;
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';

typedef _Target = ({SemanticsNode node, Rect rect});

abstract interface class HeaderTarget {
  int get active;
  int? get position;
  bool get visible;
  void focusAt(int? index);
  void choose(int index);
}

class TvNavigation extends StatefulWidget {
  const TvNavigation({super.key, required this.child});
  final Widget child;
  static bool Function(KeyEvent)? playback;
  static _TvNavigationState? _instance;
  static HeaderTarget? header;
  static bool returnToHeader() => _instance?.goHome(reset: true) ?? false;
  static final contentKey = GlobalKey();
  static ({ScrollController controller, int columns, int count, double stride})?
  grid;
  static ({
    String prefix,
    ScrollController controller,
    int columns,
    int count,
    double stride,
  })?
  sourceGrid;

  @override
  State<TvNavigation> createState() => _TvNavigationState();
}

class _TvNavigationState extends State<TvNavigation> {
  late final SemanticsHandle handle;
  final highlight = ValueNotifier<Rect?>(null);
  final controls = <_Target>[];
  final scrollAreas = <_Target>[];
  SemanticsOwner? owner;
  int? selected;
  Timer? refresh;
  bool queued = false;
  bool playing = false;
  // Keep the opening control across routes and modal sheets.
  final _anchors = <({int id, String identifier})>[];
  LogicalKeyboardKey? _repeatKey;
  Duration? _lastMove;
  int? pendingCard;
  int? pendingSourceIndex;

  List<ScrollPosition> get positions {
    final result = <ScrollPosition>[];
    void visit(Element element) {
      final widget = element.widget;
      if (widget is Offstage && widget.offstage) return;
      if (element is StatefulElement && element.state is ScrollableState) {
        final position = (element.state as ScrollableState).position;
        if (position.axis == Axis.vertical && position.hasContentDimensions) {
          result.add(position);
        }
      }
      element.visitChildren(visit);
    }

    TvNavigation.contentKey.currentContext?.visitChildElements(visit);
    return result;
  }

  static final directions = {
    LogicalKeyboardKey.arrowLeft: Offset(-1, 0),
    LogicalKeyboardKey.arrowRight: Offset(1, 0),
    LogicalKeyboardKey.arrowUp: Offset(0, -1),
    LogicalKeyboardKey.arrowDown: Offset(0, 1),
  };

  @override
  void initState() {
    super.initState();
    TvNavigation._instance = this;
    handle = SemanticsBinding.instance.ensureSemantics();
    FocusManager.instance.addEarlyKeyEventHandler(onKey);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      owner = context.findRenderObject()?.owner?.semanticsOwner;
      owner?.addListener(schedule);
      scan();
    });
  }

  void schedule() {
    if (queued || !mounted) return;
    queued = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      queued = false;
      if (mounted) scan();
    });
  }

  @override
  void dispose() {
    if (TvNavigation._instance == this) TvNavigation._instance = null;
    refresh?.cancel();
    FocusManager.instance.removeEarlyKeyEventHandler(onKey);
    owner?.removeListener(schedule);
    handle.dispose();
    highlight.dispose();
    super.dispose();
  }

  void scan() {
    final root = owner?.rootSemanticsNode;
    if (root == null) return;
    final view = View.of(context);
    final screen = Offset.zero & (view.physicalSize / view.devicePixelRatio);
    controls.clear();
    scrollAreas.clear();
    void visit(SemanticsNode node, Matrix4 parent, Rect clip) {
      if (node.isInvisible || node.isMergedIntoParent) return;
      final data = node.getSemanticsData();
      final flags = data.flagsCollection;
      if (flags.isHidden || flags.isAccessibilityFocusBlocked) return;
      final transform = parent.clone();
      if (node.transform != null) transform.multiply(node.transform!);
      final bounds = MatrixUtils.transformRect(transform, node.rect);
      final rect = bounds.intersect(clip);
      final area = (node: node, rect: rect);
      final scrollable =
          data.hasAction(SemanticsAction.scrollUp) ||
          data.hasAction(SemanticsAction.scrollDown) ||
          data.hasAction(SemanticsAction.scrollLeft) ||
          data.hasAction(SemanticsAction.scrollRight);
      if (scrollable && !rect.isEmpty) scrollAreas.add(area);
      if (!rect.isEmpty &&
          rect.shortestSide >= 8 &&
          flags.isEnabled != Tristate.isFalse &&
          (data.hasAction(SemanticsAction.tap) ||
              data.hasAction(SemanticsAction.increase)) &&
          rect.size.width * rect.size.height <
              screen.width * screen.height * .92) {
        controls.add(area);
      }
      node.visitChildren((child) {
        visit(child, transform, scrollable ? rect : clip);
        return true;
      });
    }

    visit(
      root,
      Matrix4.diagonal3Values(
        1 / view.devicePixelRatio,
        1 / view.devicePixelRatio,
        1,
      ),
      screen,
    );
    if (playing && TvNavigation.playback == null) playing = false;
    final current = controls
        .where((item) => item.node.id == selected)
        .firstOrNull;
    final primary = controls
        .where(
          (item) =>
              item.node.label.contains('同意并继续') ||
              const {
                'watch-primary',
                'result-0',
                'source-0',
                'tv-code0-0',
              }.contains(item.node.identifier),
        )
        .firstOrNull;
    controls.removeWhere((item) => groupOf(item) == 'top');
    if (pendingCard != null) {
      final card = controls
          .where((item) => item.node.identifier == 'tv-poster-$pendingCard')
          .firstOrNull;
      if (card != null) {
        pendingCard = null;
        select(card);
        return;
      }
    }
    if (pendingSourceIndex != null) {
      final source = controls
          .where((item) => item.node.identifier == 'source-$pendingSourceIndex')
          .firstOrNull;
      if (source != null) {
        pendingSourceIndex = null;
        select(source);
        return;
      }
    }
    if (current == null) {
      for (int i = _anchors.length - 1; i >= 0; i--) {
        final anchor = _anchors[i];
        final restored = controls
            .where(
              (item) =>
                  item.node.id == anchor.id ||
                  (anchor.identifier.isNotEmpty &&
                      item.node.identifier == anchor.identifier),
            )
            .firstOrNull;
        if (restored != null) {
          _anchors.removeRange(i, _anchors.length);
          select(restored);
          return;
        }
      }
    }
    final speed = active(
      controls.where(
        (item) =>
            groupOf(item) == 'speed' || groupOf(item).startsWith('choice'),
      ),
    );
    select(current ?? primary ?? speed ?? controls.firstOrNull);
  }

  String groupOf(_Target target) {
    final id = target.node.identifier;
    return id.startsWith('tv-') ? id.split('-')[1] : '';
  }

  _Target? active(Iterable<_Target> items) => items
      .where(
        (item) =>
            item.node.getSemanticsData().flagsCollection.isSelected ==
            Tristate.isTrue,
      )
      .firstOrNull;

  bool goHome({bool reset = false}) {
    final header = TvNavigation.header;
    if (header == null || !header.visible) return false;
    final scrolled = positions.reversed
        .where((position) => position.extentBefore > 0.5)
        .toList();
    if (reset) {
      _anchors.clear();
      pendingCard = null;
      for (final position in scrolled) {
        position.jumpTo(position.minScrollExtent);
      }
    } else if (scrolled.isNotEmpty) {
      final position = scrolled.first;
      position.jumpTo(
        math.max(
          position.minScrollExtent,
          position.pixels - position.viewportDimension * .65,
        ),
      );
      return true;
    }
    if (header.position == header.active && scrolled.isEmpty) return false;
    playing = false;
    header.focusAt(header.active);
    highlight.value = null;
    return true;
  }

  void _reveal(ScrollPosition position, double offset) {
    if ((position.pixels - offset).abs() <= .5) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      position.jumpTo(offset);
    } else {
      position.animateTo(
        offset,
        duration: const Duration(milliseconds: 115),
        curve: Curves.easeOutCubic,
      );
    }
  }

  bool movePoster(_Target current, Offset direction, {bool page = false}) {
    final sourceGrid = TvNavigation.sourceGrid;
    if (sourceGrid != null &&
        current.node.identifier.startsWith(sourceGrid.prefix)) {
      final index = int.tryParse(
        current.node.identifier.substring(sourceGrid.prefix.length),
      );
      if (index == null ||
          !sourceGrid.controller.hasClients ||
          sourceGrid.count == 0)
        return true;
      final position = sourceGrid.controller.position;
      final columns = sourceGrid.columns;
      final rows = page
          ? math.max(
              1,
              (position.viewportDimension / sourceGrid.stride).floor(),
            )
          : 1;
      final column = index % columns + direction.dx.toInt();
      if (column < 0 || column >= columns) return true;
      final row = (index ~/ columns + rows * direction.dy.toInt()).clamp(
        0,
        (sourceGrid.count - 1) ~/ columns,
      );
      final target = math.min(row * columns + column, sourceGrid.count - 1);
      if (target == index) return true;
      // Scroll only when the next row would be clipped.
      final top = row * sourceGrid.stride;
      final offset = position.pixels
          .clamp(
            math.min(top, top + sourceGrid.stride - position.viewportDimension),
            top,
          )
          .clamp(position.minScrollExtent, position.maxScrollExtent);
      pendingSourceIndex = target;
      _reveal(position, offset.toDouble());
      schedule();
      WidgetsBinding.instance.scheduleFrame();
      return true;
    }
    final grid = TvNavigation.grid;
    if (grid == null || !grid.controller.hasClients || grid.count == 0)
      return false;
    final group = groupOf(current);
    if (group != 'poster' && !(group == 'tags8' && direction.dy > 0))
      return false;
    final index = int.parse(current.node.identifier.split('-').last);
    final position = grid.controller.position;
    int target;
    if (group == 'tags8') {
      target =
          (current.rect.center.dx /
                  View.of(context).physicalSize.width *
                  View.of(context).devicePixelRatio *
                  grid.columns)
              .floor()
              .clamp(0, grid.columns - 1);
    } else {
      final column = index % grid.columns;
      if (direction.dx != 0 &&
          (column + direction.dx < 0 || column + direction.dx >= grid.columns))
        return true;
      final rows = page
          ? math.max(1, (position.viewportDimension / grid.stride).floor())
          : 1;
      target =
          index +
          direction.dx.toInt() +
          grid.columns * direction.dy.toInt() * rows;
      if (page) {
        final row = (target ~/ grid.columns).clamp(
          0,
          (grid.count - 1) ~/ grid.columns,
        );
        target = row * grid.columns + column;
      }
      if (target < 0) {
        if (position.extentBefore > .5) {
          position.jumpTo(position.minScrollExtent);
          return true;
        }
        final tags = controls
            .where((item) => groupOf(item) == 'tags8')
            .toList();
        tags.sort(
          (first, second) =>
              (first.rect.center.dx - current.rect.center.dx).abs().compareTo(
                (second.rect.center.dx - current.rect.center.dx).abs(),
              ),
        );
        if (tags.isNotEmpty) select(tags.first);
        return tags.isNotEmpty;
      }
    }
    if (target >= grid.count &&
        target ~/ grid.columns > (grid.count - 1) ~/ grid.columns)
      return true;
    target = math.min(target, grid.count - 1);
    final offset = ((target ~/ grid.columns) * grid.stride).clamp(
      position.minScrollExtent,
      position.maxScrollExtent,
    );
    pendingCard = target;
    _reveal(position, offset);
    schedule();
    WidgetsBinding.instance.scheduleFrame();
    return true;
  }

  bool moveRow(Offset direction) {
    final current = controls
        .where((item) => item.node.id == selected)
        .firstOrNull;
    if (current == null) return false;
    if (movePoster(current, direction)) return true;
    final group = groupOf(current);
    if (group.isEmpty) return false;
    if (group == 'info') {
      if (direction.dy < 0) return true;
      if (direction.dy > 0) {
        final watch = controls
            .where((item) => item.node.identifier == 'watch-primary')
            .firstOrNull;
        if (watch == null) return false;
        select(watch);
        owner?.performAction(watch.node.id, SemanticsAction.showOnScreen);
        return true;
      }
    }
    if (direction.dx != 0) {
      final row = controls.where((item) => groupOf(item) == group).toList()
        ..sort((first, second) => first.rect.left.compareTo(second.rect.left));
      final index = row.indexOf(current) + direction.dx.toInt();
      if (group == 'info') {
        final tab = row[index % row.length];
        select(tab);
        owner?.performAction(tab.node.id, SemanticsAction.tap);
        return true;
      }
      if (index == row.length && group == 'tools') return false;
      if (index == row.length &&
          (group.startsWith('letters') || group == 'edit')) {
        final candidates =
            controls
                .where((item) => item.node.identifier.startsWith('candidate-'))
                .toList()
              ..sort(
                (a, b) =>
                    (a.rect.center.dy - current.rect.center.dy).abs().compareTo(
                      (b.rect.center.dy - current.rect.center.dy).abs(),
                    ),
              );
        if (candidates.isNotEmpty) select(candidates.first);
        return true;
      }
      if (index >= 0 && index < row.length) select(row[index]);
      return true;
    }
    if (direction.dy < 0 &&
        const {
          'tags0',
          'tools',
          'personal0',
          'days',
          'library',
        }.contains(group))
      return goHome();
    if ((group == 'tags0' && direction.dy > 0) ||
        (group == 'tags8' && direction.dy < 0)) {
      final other = group == 'tags0' ? 'tags8' : 'tags0';
      final id = current.node.identifier.replaceFirst(group, other);
      final target = controls
          .where((item) => item.node.identifier == id)
          .firstOrNull;
      if (target != null) select(target);
      return true;
    }
    return false;
  }

  void select(_Target? target) {
    selected = target?.node.id;
    final header = TvNavigation.header;
    highlight.value = playing || (header?.position != null && header!.visible)
        ? null
        : target?.rect;
  }

  void move(Offset direction) {
    if (moveRow(direction)) return;
    final origin = highlight.value;
    if (origin == null) return;
    final horizontal = direction.dx != 0;
    double best = double.infinity;
    _Target? next;
    for (final item in controls) {
      final rect = item.rect;
      final delta = rect.center - origin.center;
      final advance = delta.dx * direction.dx + delta.dy * direction.dy;
      if (advance <= 3 || item.node.id == selected) continue;
      final cross = (horizontal ? delta.dy : delta.dx).abs();
      final overlap = horizontal
          ? (origin.height + rect.height) / 2
          : (origin.width + rect.width) / 2;
      // Avoid jumping diagonally into an unrelated row at a horizontal edge.
      if (horizontal && cross >= overlap) continue;
      final score = advance + cross * .65 + math.max(0, cross - overlap) * 4;
      if (score < best) {
        best = score;
        next = item;
      }
    }
    if (next != null) {
      if (direction.dy < 0 && groupOf(next) == 'info') {
        select(
          active(controls.where((item) => groupOf(item) == 'info')) ?? next,
        );
        return;
      }
      if (direction.dy < 0 &&
          const {'days', 'library', 'tags0', 'tags8'}.contains(groupOf(next)) &&
          positions.any((position) => position.extentBefore > .5) &&
          goHome())
        return;
      select(next);
      owner?.performAction(next.node.id, SemanticsAction.showOnScreen);
      return;
    }
    if (direction.dy < 0 && goHome()) return;
    scroll(direction);
  }

  void scroll(Offset direction) {
    final action = direction.dy > 0
        ? SemanticsAction.scrollUp
        : direction.dy < 0
        ? SemanticsAction.scrollDown
        : direction.dx > 0
        ? SemanticsAction.scrollLeft
        : SemanticsAction.scrollRight;
    final areas = scrollAreas.reversed.where(
      (area) => area.node.getSemanticsData().hasAction(action),
    );
    final local = areas.where(
      (area) => highlight.value?.overlaps(area.rect) ?? false,
    );
    final target = local.firstOrNull ?? areas.firstOrNull;
    if (target != null) owner?.performAction(target.node.id, action);
  }

  KeyEventResult onKey(KeyEvent event) {
    final key = event.logicalKey;
    final direction = directions[key];
    final confirm =
        key == LogicalKeyboardKey.select ||
        key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.gameButtonA ||
        key == LogicalKeyboardKey.numpadEnter;
    final pageUp =
        key == LogicalKeyboardKey.pageUp || key == LogicalKeyboardKey.channelUp;
    final page =
        pageUp ||
        key == LogicalKeyboardKey.pageDown ||
        key == LogicalKeyboardKey.channelDown;
    final menu = key == LogicalKeyboardKey.contextMenu;
    final editing = FocusManager.instance.primaryFocus?.context
        ?.findAncestorStateOfType<EditableTextState>();
    if (editing != null) return KeyEventResult.ignored;
    if (event is KeyRepeatEvent &&
        (direction != null ||
            page ||
            key == LogicalKeyboardKey.mediaRewind ||
            key == LogicalKeyboardKey.mediaFastForward)) {
      final elapsed = _lastMove == null ? null : event.timeStamp - _lastMove!;
      if (key == _repeatKey &&
          elapsed != null &&
          !elapsed.isNegative &&
          elapsed.inMilliseconds < (TvNavigation.playback == null ? 85 : 150)) {
        return KeyEventResult.handled;
      }
    }
    if (event is! KeyUpEvent) {
      _repeatKey = key;
      _lastMove = event.timeStamp;
    }
    if (TvNavigation.playback?.call(event) == true) {
      if (event is KeyUpEvent) return KeyEventResult.handled;
      playing =
          direction?.dy == 0 ||
          key == LogicalKeyboardKey.mediaFastForward ||
          key == LogicalKeyboardKey.mediaRewind ||
          key == LogicalKeyboardKey.mediaPlay ||
          key == LogicalKeyboardKey.mediaPause ||
          key == LogicalKeyboardKey.mediaPlayPause;
      highlight.value = null;
      return KeyEventResult.handled;
    }
    if (menu || (!page && !confirm && direction == null))
      return KeyEventResult.ignored;
    if (event is KeyUpEvent || (confirm && event is KeyRepeatEvent))
      return KeyEventResult.handled;
    playing = false;
    scan();
    if (pendingCard != null || pendingSourceIndex != null)
      return KeyEventResult.handled;
    final header = TvNavigation.header;
    if (header != null && header.visible && header.position != null) {
      final index = header.position!;
      if (confirm || direction?.dy == 1) {
        final categories = controls.where(
          (item) => const {
            'tags0',
            'tags8',
            'days',
            'library',
            'tools',
            'personal0',
          }.contains(groupOf(item)),
        );
        header.focusAt(null);
        select(
          active(categories) ?? categories.firstOrNull ?? controls.firstOrNull,
        );
      } else if (direction != null && direction.dx != 0) {
        _anchors.clear();
        header.choose((index + direction.dx.toInt()) % 5);
      }
      return KeyEventResult.handled;
    }
    if (currentHeaderMissing(direction)) return KeyEventResult.handled;
    final current = controls
        .where((item) => item.node.id == selected)
        .firstOrNull;
    if (page) {
      final step = Offset(0, pageUp ? -1 : 1);
      if (current == null || !movePoster(current, step, page: true))
        scroll(step);
    } else if (current == null) {
      if (direction != null) scroll(direction);
    } else if (confirm && groupOf(current) == 'info') {
      move(const Offset(0, 1));
    } else if (confirm) {
      _anchors.removeWhere((entry) => entry.id == current.node.id);
      _anchors.add((id: current.node.id, identifier: current.node.identifier));
      if (_anchors.length > 12) _anchors.removeAt(0);
      owner?.performAction(current.node.id, SemanticsAction.tap);
    } else if (direction != null) {
      final data = current.node.getSemanticsData();
      if (direction.dx != 0 && data.hasAction(SemanticsAction.increase)) {
        owner?.performAction(
          current.node.id,
          direction.dx > 0
              ? SemanticsAction.increase
              : SemanticsAction.decrease,
        );
      } else {
        move(direction);
      }
    }
    refresh?.cancel();
    refresh = Timer(const Duration(milliseconds: 350), () {
      pendingCard = null;
      pendingSourceIndex = null;
      scan();
    });
    return KeyEventResult.handled;
  }

  bool currentHeaderMissing(Offset? direction) =>
      controls.isEmpty && direction?.dy == -1 && goHome();

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      widget.child,
      ValueListenableBuilder<Rect?>(
        valueListenable: highlight,
        builder: (_, bounds, child) {
          if (bounds == null) return const SizedBox.shrink();
          return Positioned.fromRect(
            rect: bounds.inflate(4),
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFF0A2942), width: 2),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(2),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: Colors.white, width: 3),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    ],
  );
}
