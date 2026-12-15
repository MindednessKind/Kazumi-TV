import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kazumi/tv_navigation.dart';
import 'package:kazumi/tv_playback.dart';
import 'package:kazumi/tv_sources.dart';
import 'package:kazumi/tv_controls.dart';
import 'package:kazumi/pages/search/tv_search.dart';

void main() {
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
    await tester.pump(const Duration(milliseconds: 400));
  });
}
