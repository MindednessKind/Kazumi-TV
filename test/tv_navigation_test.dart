import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kazumi/tv_navigation.dart';
import 'package:kazumi/tv_playback.dart';
import 'package:kazumi/tv_pause_bar.dart';
import 'package:kazumi/tv_sources.dart';
import 'package:kazumi/tv_controls.dart';
import 'package:kazumi/pages/search/tv_search.dart';

void main() {
  testWidgets(
    'Pause keeps controls visible and Down enters settings instead of changing episode',
    (tester) async {
      final menu = TvPauseMenu();
      final actions = <TvPlayerAction>[];
      var paused = true;
      final page = GlobalKey();
      double speed = 1;
      final keys = TvPlaybackKeys(
        active: () => ModalRoute.of(page.currentContext!)!.isCurrent,
        pauseMenu: () => paused ? menu : null,
        dispatch: (action) async {
          actions.add(action);
          if (action == TvPlayerAction.speed) {
            speed =
                await showTvPlaybackChoices<double>(
                  page.currentContext!,
                  title: '播放倍速',
                  values: const [
                    .25,
                    .5,
                    .75,
                    1,
                    1.25,
                    1.5,
                    1.75,
                    2,
                    2.25,
                    2.5,
                    2.75,
                    3,
                  ],
                  selected: speed,
                  label: (value) => '$value×',
                ) ??
                speed;
          }
        },
      );
      TvNavigation.playback = keys.handle;
      addTearDown(() {
        TvNavigation.playback = null;
        keys.cancel();
        menu.dispose();
      });
      await tester.pumpWidget(
        MaterialApp(
          builder: (_, child) => TvNavigation(child: child!),
          home: Scaffold(
            key: page,
            body: Align(
              alignment: Alignment.bottomCenter,
              child: ExcludeSemantics(
                child: TvPauseBar(
                  title: '第 4 集',
                  menu: menu,
                  position: const Duration(minutes: 4),
                  duration: const Duration(minutes: 24),
                  speed: speed,
                  danmaku: true,
                  choose: actions.add,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      Future<void> press(LogicalKeyboardKey key) async {
        await tester.sendKeyEvent(key);
        await tester.pumpAndSettle();
      }

      const down = LogicalKeyboardKey.arrowDown;
      const ok = LogicalKeyboardKey.select;
      const right = LogicalKeyboardKey.arrowRight;
      await tester.pump(const Duration(seconds: 10));
      expect(find.text('04:00 / 24:00'), findsOneWidget);
      await press(down);
      expect(menu.value, TvPlayerAction.resolution);
      await press(ok);
      expect(actions, [TvPlayerAction.resolution]);
      await press(right);
      await press(ok);
      expect(find.text('播放倍速'), findsOneWidget);
      await press(down);
      await press(ok);
      expect(speed, 2.5);
      expect(menu.value, TvPlayerAction.speed);
      await press(LogicalKeyboardKey.arrowUp);
      expect(menu.value, isNull);
      await press(ok);
      paused = false;
      await press(down);
      expect(actions, [
        TvPlayerAction.resolution,
        TvPlayerAction.speed,
        TvPlayerAction.toggle,
        TvPlayerAction.next,
      ]);
      await tester.pump(const Duration(milliseconds: 400));
    },
  );

  testWidgets('Back leaves pause controls before double-back to exit', (
    tester,
  ) async {
    final menu = TvPauseMenu()..value = TvPlayerAction.speed;
    addTearDown(menu.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: TvPlaybackBackScope(
          enabled: true,
          closePanel: menu.leave,
          beforeExit: () => fail('unexpected exit'),
          child: const Scaffold(body: Text('暂停')),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(menu.value, isNull);
    expect(find.text('再按一次返回键退出播放'), findsNothing);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('再按一次返回键退出播放'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets(
    'Detail tabs switch immediately and OK enters the current section',
    (tester) async {
      final controller = TabController(length: 5, vsync: tester);
      addTearDown(controller.dispose);
      final opened = <int>[];
      const tabs = ['概览', '吐槽', '角色', '关联', '制作人员'];
      await tester.pumpWidget(
        MaterialApp(
          builder: (_, child) => TvNavigation(child: child!),
          home: Scaffold(
            body: Column(
              children: [
                TvInfoTabs(controller: controller, labels: tabs),
                ListenableBuilder(
                  listenable: controller,
                  builder: (_, child) {
                    final index = controller.index;
                    return Align(
                      alignment: Alignment.centerLeft,
                      child: Semantics(
                        key: ValueKey(index),
                        container: true,
                        button: true,
                        identifier: index == 0
                            ? 'watch-primary'
                            : 'section-$index',
                        onTap: () => opened.add(index),
                        child: SizedBox(
                          width: 192,
                          height: 54,
                          child: Text('内容 $index'),
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      Future<void> press(LogicalKeyboardKey key) async {
        await tester.sendKeyEvent(key);
        await tester.pumpAndSettle();
      }

      const ok = LogicalKeyboardKey.select;
      const up = LogicalKeyboardKey.arrowUp;
      const right = LogicalKeyboardKey.arrowRight;
      await press(ok);
      expect(opened, [0]);
      await press(up);
      for (final i in [1, 2, 3, 4]) {
        await press(right);
        expect(find.text('内容 $i'), findsOneWidget);
        expect(find.text('内容 0'), findsNothing);
      }
      await press(ok);
      await press(ok);
      expect(opened, [0, 4]);
      await press(up);
      await press(right);
      expect(controller.index, 0);
      await press(LogicalKeyboardKey.arrowLeft);
      expect(controller.index, 4);
      await press(right);
      await press(LogicalKeyboardKey.arrowDown);
      await press(ok);
      expect(opened, [0, 4, 0]);
      await tester.pump(const Duration(milliseconds: 400));
    },
  );

  testWidgets('Panel back, dialog back and timed double back are independent', (
    tester,
  ) async {
    final nav = GlobalKey<NavigatorState>();
    final scope = GlobalKey<TvPlaybackBackScopeState>();
    var panel = true;
    var exits = 0;
    final fullscreen = LocalHistoryEntry();
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: nav,
        home: const Scaffold(body: Text('首页')),
      ),
    );
    nav.currentState!.push(
      MaterialPageRoute<void>(
        builder: (context) => TvPlaybackBackScope(
          key: scope,
          enabled: true,
          closePanel: () {
            final open = panel;
            panel = false;
            return open;
          },
          beforeExit: () {
            exits++;
            fullscreen.remove();
          },
          child: const Scaffold(body: Text('播放中')),
        ),
      ),
    );
    await tester.pumpAndSettle();
    ModalRoute.of(scope.currentContext!)!.addLocalHistoryEntry(fullscreen);
    await tester.pumpAndSettle();
    Future<void> back() async {
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
    }

    final hint = find.text('再按一次返回键退出播放');
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(panel, isFalse);
    expect(hint, findsNothing);
    expect(find.text('播放中'), findsOneWidget);
    showDialog<void>(
      context: scope.currentContext!,
      builder: (_) => const AlertDialog(title: Text('播放设置')),
    );
    await tester.pumpAndSettle();
    await back();
    expect(find.text('播放设置'), findsNothing);
    expect(hint, findsNothing);
    await back();
    expect(hint, findsOneWidget);
    expect(exits, 0);
    await tester.pump(const Duration(seconds: 3));
    expect(hint, findsNothing);
    await back();
    expect(hint, findsOneWidget);
    scope.currentState!.reset();
    await tester.pump();
    expect(hint, findsNothing);
    await back();
    expect(hint, findsOneWidget);
    await back();
    expect(exits, 1);
    expect(find.text('首页'), findsOneWidget);
  });

  testWidgets('D-pad stays in episode selection until closed', (tester) async {
    var panel = true;
    final events = <TvPlayerAction>[];
    final selected = <int>[];
    final keys = TvPlaybackKeys(active: () => !panel, dispatch: events.add);
    TvNavigation.playback = keys.handle;
    addTearDown(() {
      TvNavigation.playback = null;
      keys.cancel();
    });
    await tester.pumpWidget(
      MaterialApp(
        builder: (_, child) => TvNavigation(child: child!),
        home: Scaffold(
          body: TvRow(
            group: 'episodes',
            labels: const ['1', '2'],
            active: 0,
            choose: selected.add,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.sendKeyEvent(LogicalKeyboardKey.select);
    expect(selected, [1]);
    expect(events, isEmpty);
    panel = false;
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.sendKeyEvent(LogicalKeyboardKey.select);
    await tester.sendKeyEvent(
      LogicalKeyboardKey.tvContentsMenu,
      physicalKey: PhysicalKeyboardKey.contextMenu,
    );
    expect(events, [
      TvPlayerAction.forward,
      TvPlayerAction.toggle,
      TvPlayerAction.settings,
    ]);
    await tester.pump(const Duration(milliseconds: 400));
  });

  testWidgets('Rapid separate taps travel while repeat bursts are limited', (
    tester,
  ) async {
    final picked = <int>[];
    await tester.pumpWidget(
      MaterialApp(
        builder: (_, child) => TvNavigation(child: child!),
        home: Scaffold(
          body: TvRow(
            group: 'speed',
            active: 1,
            labels: const ['A', 'B', 'C', 'D', 'E'],
            choose: picked.add,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    const right = LogicalKeyboardKey.arrowRight;
    await tester.sendKeyDownEvent(right);
    await tester.sendKeyRepeatEvent(right);
    await tester.sendKeyUpEvent(right);
    await tester.sendKeyEvent(right);
    await tester.sendKeyEvent(LogicalKeyboardKey.select);
    await tester.pump(const Duration(milliseconds: 400));
    expect(picked, [3]);
  });

  testWidgets(
    'Page keys retain the source column and reach a partial last row',
    (tester) async {
      final selected = <int>[];
      await tester.pumpWidget(
        MaterialApp(
          builder: (_, child) => TvNavigation(child: child!),
          home: Scaffold(
            body: SizedBox(
              height: 200,
              child: TvSourceGrid(
                sources: List.generate(
                  10,
                  (i) => (name: '来源$i', status: '可播放', ready: true),
                ),
                choose: selected.add,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      for (final key in [
        LogicalKeyboardKey.arrowRight,
        LogicalKeyboardKey.arrowRight,
        LogicalKeyboardKey.channelDown,
        LogicalKeyboardKey.select,
        LogicalKeyboardKey.arrowDown,
        LogicalKeyboardKey.arrowRight,
        LogicalKeyboardKey.select,
        LogicalKeyboardKey.pageUp,
        LogicalKeyboardKey.select,
      ]) {
        await tester.sendKeyEvent(key);
        await tester.pumpAndSettle();
      }
      expect(selected, [8, 9, 3]);
      await tester.pump(const Duration(milliseconds: 400));
    },
  );

  testWidgets(
    'Media keys dispatch once and track keys request episode changes',
    (tester) async {
      final actions = <TvPlayerAction>[];
      final keys = TvPlaybackKeys(active: () => true, dispatch: actions.add);
      TvNavigation.playback = keys.handle;
      addTearDown(() {
        keys.cancel();
        TvNavigation.playback = null;
      });
      await tester.pumpWidget(
        const MaterialApp(home: TvNavigation(child: SizedBox())),
      );
      await tester.sendKeyDownEvent(LogicalKeyboardKey.mediaPlayPause);
      await tester.sendKeyRepeatEvent(LogicalKeyboardKey.mediaPlayPause);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.mediaPlayPause);
      for (final key in [
        LogicalKeyboardKey.mediaPlay,
        LogicalKeyboardKey.mediaPause,
        LogicalKeyboardKey.mediaTrackPrevious,
        LogicalKeyboardKey.mediaTrackNext,
        LogicalKeyboardKey.mediaRewind,
        LogicalKeyboardKey.mediaFastForward,
      ]) {
        await tester.sendKeyEvent(key);
      }
      expect(actions, [
        TvPlayerAction.toggle,
        TvPlayerAction.play,
        TvPlayerAction.pause,
        TvPlayerAction.previous,
        TvPlayerAction.next,
        TvPlayerAction.rewind,
        TvPlayerAction.forward,
      ]);
    },
  );

  testWidgets('Sources use three columns and scroll to the last row', (
    tester,
  ) async {
    final selected = <int>[];
    await tester.pumpWidget(
      MaterialApp(
        builder: (_, child) => TvNavigation(child: child!),
        home: Scaffold(
          body: SizedBox(
            height: 300,
            child: TvSourceGrid(
              sources: List.generate(
                18,
                (index) => (name: '来源$index', status: '检索中', ready: false),
              ),
              choose: selected.add,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    for (final key in [
      LogicalKeyboardKey.arrowRight,
      LogicalKeyboardKey.arrowRight,
      ...List.filled(5, LogicalKeyboardKey.arrowDown),
      LogicalKeyboardKey.select,
    ]) {
      await tester.sendKeyEvent(key);
      await tester.pumpAndSettle();
    }
    expect(selected, [17]);
    await tester.pump(const Duration(milliseconds: 400));
  });

  testWidgets('Code keyboard accepts D-pad input without the system keyboard', (
    tester,
  ) async {
    final input = TextEditingController();
    addTearDown(input.dispose);
    String? submitted;
    await tester.pumpWidget(
      MaterialApp(
        builder: (_, child) => TvNavigation(child: child!),
        home: Scaffold(
          body: TvCodeKeyboard(
            controller: input,
            submit: () => submitted = input.text,
            reload: input.clear,
            cancel: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    const ok = LogicalKeyboardKey.select;
    const right = LogicalKeyboardKey.arrowRight;
    const down = LogicalKeyboardKey.arrowDown;
    for (final key in [
      ok,
      right,
      ok,
      down,
      ok,
      ...List.filled(6, down),
      right,
      right,
      ok,
    ]) {
      await tester.sendKeyEvent(key);
      await tester.pumpAndSettle();
    }
    expect(submitted, '128');
    expect(tester.testTextInput.isVisible, isFalse);
    await tester.pump(const Duration(milliseconds: 400));
  });
  testWidgets('Short OK, long OK, menu and seek are distinct', (tester) async {
    final actions = <TvPlayerAction>[];
    final keys = TvPlaybackKeys(active: () => true, dispatch: actions.add);
    TvNavigation.playback = keys.handle;
    addTearDown(() {
      keys.cancel();
      TvNavigation.playback = null;
    });
    await tester.pumpWidget(
      const MaterialApp(home: TvNavigation(child: SizedBox())),
    );
    await tester.pumpAndSettle();
    const ok = LogicalKeyboardKey.select;
    await tester.sendKeyDownEvent(ok);
    await tester.pump(const Duration(milliseconds: 300));
    expect(actions, isEmpty);
    await tester.sendKeyUpEvent(ok);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyDownEvent(ok);
    await tester.pump(const Duration(milliseconds: 650));
    await tester.sendKeyRepeatEvent(ok);
    await tester.sendKeyUpEvent(ok);
    await tester.sendKeyEvent(LogicalKeyboardKey.contextMenu);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    expect(actions, [
      TvPlayerAction.toggle,
      TvPlayerAction.toggle,
      TvPlayerAction.settings,
      TvPlayerAction.settings,
      TvPlayerAction.rewind,
      TvPlayerAction.forward,
    ]);
  });

  testWidgets('Episode changes require explicit approval and Back cancels', (
    tester,
  ) async {
    final results = <bool>[];
    final page = GlobalKey();
    final keys = TvPlaybackKeys(
      active: () => ModalRoute.of(page.currentContext!)!.isCurrent,
      dispatch: (action) async {
        final next = action == TvPlayerAction.next;
        results.add(
          await confirmTvEpisode(
            page.currentContext!,
            next: next,
            title: next ? '第 3 集' : '第 1 集',
          ),
        );
      },
    );
    TvNavigation.playback = keys.handle;
    addTearDown(() {
      keys.cancel();
      TvNavigation.playback = null;
    });
    await tester.pumpWidget(
      MaterialApp(
        builder: (_, child) => TvNavigation(child: child!),
        home: Scaffold(key: page),
      ),
    );
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.pumpAndSettle();
    expect(find.text('第 1 集'), findsOneWidget);
    expect(results, isEmpty);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(results, [false]);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    expect(find.text('第 3 集'), findsOneWidget);
    expect(results, [false]);
    await tester.sendKeyEvent(LogicalKeyboardKey.select);
    await tester.pumpAndSettle();
    expect(results, [false, true]);
    await tester.pump(const Duration(milliseconds: 400));
  });
  testWidgets('Up keeps the poster column and Back resets scroll and focus', (
    tester,
  ) async {
    final controller = ScrollController();
    final opened = <int>[];
    TvNavigation.grid = (
      controller: controller,
      columns: 4,
      count: 80,
      stride: 200.0,
    );
    addTearDown(() {
      TvNavigation.grid = null;
      controller.dispose();
    });
    await tester.pumpWidget(
      MaterialApp(
        builder: (_, child) => TvNavigation(child: child!),
        home: Scaffold(
          body: Column(
            children: [
              TvHeader(active: 0, choose: (_) {}),
              Expanded(
                child: KeyedSubtree(
                  key: TvNavigation.contentKey,
                  child: Column(
                    children: [
                      for (final start in [0, 8])
                        TvRow(
                          group: 'tags$start',
                          active: -start,
                          labels: List.generate(8, (index) => '分类$index'),
                          choose: (_) {},
                        ),
                      Expanded(
                        child: GridView.builder(
                          controller: controller,
                          itemCount: 80,
                          gridDelegate:
                              const SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: 4,
                              ),
                          itemBuilder: (_, index) => Semantics(
                            container: true,
                            identifier: 'tv-poster-$index',
                            onTap: () => opened.add(index),
                            child: Text('番剧$index'),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    Future<void> press(LogicalKeyboardKey key) async {
      await tester.sendKeyEvent(key);
      await tester.pumpAndSettle();
    }

    const down = LogicalKeyboardKey.arrowDown;
    const up = LogicalKeyboardKey.arrowUp;
    for (int turn = 0; turn < 7; turn++) {
      await press(down);
    }
    await press(LogicalKeyboardKey.arrowRight);
    await press(up);
    await press(LogicalKeyboardKey.select);
    expect(opened, [13]);
    expect(controller.offset, 600);
    for (int turn = 0; turn < 5; turn++) {
      await press(up);
      expect(TvNavigation.header!.position, isNull);
    }
    expect(controller.offset, 0);
    await press(up);
    expect(TvNavigation.header!.position, 0);
    for (int turn = 0; turn < 9; turn++) {
      await press(down);
    }
    expect(controller.offset, greaterThan(0));
    expect(TvNavigation.returnToHeader(), isTrue);
    await tester.pumpAndSettle();
    expect(controller.offset, 0);
    expect(TvNavigation.header!.position, 0);
    expect(TvNavigation.returnToHeader(), isFalse);
    await tester.pump(const Duration(milliseconds: 400));
  });
  testWidgets('Header, categories, search and title index', (tester) async {
    final actions = <int>[];
    await tester.pumpWidget(
      MaterialApp(
        builder: (_, child) => TvNavigation(child: child!),
        home: Scaffold(
          body: Column(
            children: [
              TvHeader(active: 0, choose: actions.add),
              for (final start in [0, 8])
                TvRow(
                  group: 'tags$start',
                  active: -start,
                  labels: List.generate(8, (index) => '分类$index'),
                  choose: (index) => actions.add(start + index),
                ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    const down = LogicalKeyboardKey.arrowDown;
    const up = LogicalKeyboardKey.arrowUp;
    const right = LogicalKeyboardKey.arrowRight;
    const ok = LogicalKeyboardKey.select;
    for (final key in [
      down,
      right,
      ok,
      down,
      ok,
      up,
      up,
      right,
      right,
      right,
      right,
      right,
      LogicalKeyboardKey.arrowLeft,
      LogicalKeyboardKey.arrowLeft,
    ]) {
      await tester.sendKeyEvent(key);
      await tester.pumpAndSettle();
    }
    expect(actions, [1, 9, 1, 2, 3, 4, 0, 4, 3]);
    await tester.pump(const Duration(milliseconds: 400));
    final text = await tester.runAsync(
      () => rootBundle.loadString('assets/tv_titles.txt'),
    );
    expect(
      suggestions(const LineSplitter().convert(text!), 'gmzr'),
      contains('鬼灭之刃'),
    );
  });
  testWidgets('D-pad selects an episode and confirms a dialog', (tester) async {
    final selected = <int>[];
    await tester.pumpWidget(
      MaterialApp(
        builder: (_, child) => TvNavigation(child: child!),
        home: Scaffold(
          body: GridView.count(
            crossAxisCount: 4,
            children: List.generate(
              20,
              (index) => Builder(
                builder: (context) {
                  return FilledButton(
                    onPressed: () {
                      selected.add(index);
                      showDialog<void>(
                        context: context,
                        builder: (dialog) => AlertDialog(
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(dialog),
                              child: const Text('关闭'),
                            ),
                          ],
                        ),
                      );
                    },
                    child: Text('第${index + 1}集'),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    for (final key in [
      LogicalKeyboardKey.arrowRight,
      LogicalKeyboardKey.arrowDown,
      LogicalKeyboardKey.select,
    ]) {
      await tester.sendKeyEvent(key);
      await tester.pumpAndSettle();
    }
    expect(selected, [5]);
    expect(find.text('关闭'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.select);
    await tester.pumpAndSettle();
    expect(find.text('关闭'), findsNothing);
    expect(selected, [5]);
    await tester.sendKeyEvent(LogicalKeyboardKey.select);
    await tester.pumpAndSettle();
    expect(selected, [5, 5]);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 400));
  });
}
