import 'dart:ui';
import 'package:kazumi/bean/card/network_img_layer.dart';
import 'package:kazumi/services/storage/storage.dart';
import 'package:flutter/material.dart';
import 'package:kazumi/tv_controls.dart';
import 'package:kazumi/tv_navigation.dart';
import 'package:flutter_modular/flutter_modular.dart';
import 'package:kazumi/bean/widget/bangumi_mirror_error_widget.dart';
import 'package:kazumi/bean/widget/kazumi_menu.dart';
import 'package:kazumi/modules/bangumi/bangumi_item.dart';
import 'package:kazumi/pages/popular/popular_controller.dart';
import 'package:kazumi/bean/card/bangumi_card.dart';
import 'package:kazumi/utils/constants.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:window_manager/window_manager.dart';
import 'package:kazumi/services/logging/logger.dart';
import 'package:kazumi/services/platform/desktop_window_config.dart';
import 'package:kazumi/bean/appbar/drag_to_move_bar.dart' as dtb;
import 'package:kazumi/utils/device.dart';

class PopularPage extends StatefulWidget {
  const PopularPage({
    super.key,
    required this.controller,
  });

  final PopularController controller;

  @override
  State<PopularPage> createState() => _PopularPageState();
}

class _PopularPageState extends State<PopularPage> {
  late final ScrollController scrollController;
  PopularController get popularController => widget.controller;

  @override
  void initState() {
    super.initState();
    scrollController = ScrollController(
      initialScrollOffset: popularController.scrollOffset,
    );
    scrollController.addListener(scrollListener);
    if (popularController.trendList.isEmpty) {
      popularController.queryBangumiByTrend();
    }
  }

  @override
  void dispose() {
    if (TvNavigation.grid?.controller == scrollController) TvNavigation.grid = null;
    scrollController.removeListener(scrollListener);
    scrollController.dispose();
    super.dispose();
  }

  void scrollListener() {
    popularController.scrollOffset = scrollController.offset;
    if (scrollController.position.pixels >=
            scrollController.position.maxScrollExtent - 200 &&
        !popularController.isLoadingMore) {
      KazumiLogger()
          .i('PopularPageController: Fetching next recommendation batch');
      if (popularController.currentTag != '') {
        popularController.queryBangumiByTag();
      } else {
        popularController.queryBangumiByTrend();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: CustomScrollView(
        controller: scrollController,
        slivers: [
          buildSliverAppBar(),
          SliverToBoxAdapter(
            child: Observer(
              builder: (_) => AnimatedOpacity(
                opacity: popularController.isLoadingMore ? 1.0 : 0.0,
                duration: const Duration(milliseconds: 300),
                child: popularController.isLoadingMore
                    ? const LinearProgressIndicator(minHeight: 4)
                    : const SizedBox(height: 4),
              ),
            ),
          ),
          SliverPadding(
              padding: const EdgeInsets.fromLTRB(
                  StyleString.cardSpace, 0, StyleString.cardSpace, 0),
              sliver: Observer(builder: (_) {
                if (popularController.isTimeOut) {
                  if (TvNavigation.grid?.controller == scrollController) TvNavigation.grid = null;
                  return SliverToBoxAdapter(
                    child: SizedBox(
                      height: 400,
                      child: BangumiMirrorErrorWidget(
                        onRetry: () {
                          if (popularController.trendList.isEmpty) {
                            popularController.queryBangumiByTrend();
                          } else {
                            popularController.queryBangumiByTag();
                          }
                        },
                        onSettingsReturned: () {
                          if (mounted) {
                            setState(() {});
                          }
                        },
                      ),
                    ),
                  );
                }
                return contentGrid(
                  (popularController.currentTag == '')
                      ? popularController.trendList
                      : popularController.bangumiList,
                );
              })),
        ],
      ),
      floatingActionButton: Theme.of(context).platform == TargetPlatform.android ? null : FloatingActionButton(
        onPressed: () => scrollController.animateTo(0,
            duration: const Duration(milliseconds: 350), curve: Curves.easeOut),
        child: const Icon(Icons.arrow_upward),
      ),
    );
  }

  Widget contentGrid(List<BangumiItem> bangumiList) {
    int crossCount = 3;
    if (MediaQuery.sizeOf(context).width > LayoutBreakpoint.compact['width']!) {
      crossCount = 5;
    }
    if (MediaQuery.sizeOf(context).width > LayoutBreakpoint.medium['width']!) {
      crossCount = 6;
    }
    final extent = MediaQuery.sizeOf(context).width / crossCount / 0.65 +
        MediaQuery.textScalerOf(context).scale(32.0);
    final tv = Theme.of(context).platform == TargetPlatform.android;
    if (tv) {
      final size = MediaQuery.sizeOf(context);
      final columns = (size.width / 184).round().clamp(3, 9);
      final width = (size.width - 2 * (StyleString.cardSpace + 12) - 16 * (columns - 1)) / columns;
      final height = (width * 1.47).clamp(128.0, (size.height - 198).clamp(128.0, 480.0));
      final showRating = GStorage.getSetting(SettingsKeys.showRating);
      TvNavigation.grid = (controller: scrollController, columns: columns,
        count: bangumiList.length, stride: height + 16);
      return SliverPadding(
        padding: const EdgeInsets.all(12),
        sliver: SliverGrid.builder(
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns, mainAxisExtent: height,
            mainAxisSpacing: 16, crossAxisSpacing: 16),
          itemCount: bangumiList.length,
          itemBuilder: (_, index) => _TvPoster(item: bangumiList[index], index: index, showRating: showRating),
        ),
      );
    }
    return SliverPadding(
      padding: const EdgeInsets.all(8),
      sliver: SliverGrid(
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          // 行间距
          mainAxisSpacing: StyleString.cardSpace - 2,
          // 列间距
          crossAxisSpacing: StyleString.cardSpace,
          // 列数
          crossAxisCount: crossCount,
          mainAxisExtent: extent,
        ),
        delegate: SliverChildBuilderDelegate(
          (BuildContext context, int index) {
            if (index >= bangumiList.length) return null;
            final item = bangumiList[index];
            return BangumiCardV(bangumiItem: item);
          },
          childCount: bangumiList.isNotEmpty ? bangumiList.length : 10,
        ),
      ),
    );
  }

  Widget buildSliverAppBar() {
    final theme = Theme.of(context);
    if (theme.platform == TargetPlatform.android) {
      final tags = ['', ...defaultAnimeTags];
      return SliverAppBar(
        pinned: true, primary: false, automaticallyImplyLeading: false,
        toolbarHeight: 94, titleSpacing: 20, scrolledUnderElevation: 0,
        title: Observer(builder: (_) {
          final active = tags.indexOf(popularController.currentTag);
          return Column(children: [
            for (final start in [0,8]) Padding(padding: const EdgeInsets.symmetric(vertical: 3),
              child: TvRow(height: 38, group: 'tags$start', active: active - start,
                labels: tags.skip(start).take(8).map((tag) => tag.isEmpty ? '热门' : tag).toList(),
                choose: (index) => _selectTag(tags[start + index]))),
          ]);
        }),
        actions: const [],
      );
    }
    return SliverAppBar(
      pinned: true,
      stretch: true,
      expandedHeight: 120,
      elevation: 0,
      titleSpacing: 0,
      centerTitle: false,
      backgroundColor: Theme.of(context).colorScheme.surface,
      actions: buildActions(),
      title: null,
      flexibleSpace: SafeArea(
        child: dtb.DragToMoveArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final double maxExtent = 120 - MediaQuery.of(context).padding.top;
              final t = (1 -
                  ((constraints.maxHeight - kToolbarHeight) /
                          (maxExtent - kToolbarHeight))
                      .clamp(0.0, 1.0));
              // 字重收缩后为 w500，展开时为 w700
              final fontWeight = t < 0.5 ? FontWeight.w700 : FontWeight.w500;
              final fontSize = lerpDouble(28, 20, t)!;
              return Align(
                alignment: Alignment.centerLeft,
                child: Padding(
                  padding: const EdgeInsets.only(
                      left: 16, top: 8, bottom: 8, right: 60),
                  child: SizedBox(
                    height: 44,
                    child: Observer(
                      builder: (_) {
                        final bool isTrend = popularController.currentTag == '';
                        return KazumiMenuButton(
                          animated: true,
                          style: const MenuStyle(
                            maximumSize: WidgetStatePropertyAll(Size(240, 350)),
                          ),
                          menuChildren: [
                            for (final tag in ['', ...defaultAnimeTags])
                              KazumiMenuItem(
                                label: tag.isEmpty ? '热门番组' : tag,
                                selected: tag == popularController.currentTag,
                                onPressed: () => _selectTag(tag),
                              ),
                          ],
                          builder: (context, toggle) => InkWell(
                            borderRadius: BorderRadius.circular(8),
                            onTap: toggle,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  isTrend ? '热门番组' : popularController.currentTag,
                                  style: theme.textTheme.headlineMedium!.copyWith(
                                    fontWeight: fontWeight,
                                    fontSize: fontSize,
                                  ),
                                ),
                                const SizedBox(width: 4),
                                Icon(Icons.keyboard_arrow_down,
                                    size: fontSize, color: theme.iconTheme.color),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  List<Widget> buildActions() {
    return <Widget>[
      if (MediaQuery.of(context).orientation == Orientation.portrait)
        IconButton(
          tooltip: '搜索',
          onPressed: () => context.pushNamed('/search/'),
          icon: const Icon(Icons.search),
        ),
      IconButton(
        tooltip: '历史记录',
        onPressed: () => context.pushNamed('/settings/history/'),
        icon: const Icon(Icons.history),
      ),
      if (isDesktop() && !DesktopWindowConfig.showWindowButton)
        IconButton(
          tooltip: '退出',
          onPressed: () => windowManager.close(),
          icon: const Icon(Icons.close),
        ),
    ];
  }

  Future<void> _selectTag(String selected) async {
    if (!mounted || selected == popularController.currentTag) return;
    if (Theme.of(context).platform == TargetPlatform.android) {
      scrollController.jumpTo(0);
    } else {
      scrollController.animateTo(0, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
    }
    popularController.setCurrentTag(selected);
    if (selected.isEmpty) {
      popularController.clearBangumiList();
      if (popularController.trendList.isEmpty) {
        await popularController.queryBangumiByTrend();
      }
    } else {
      await popularController.queryBangumiByTag(type: 'init');
    }
  }
}

class _TvPoster extends StatelessWidget {
  const _TvPoster({required this.item, required this.index, required this.showRating});
  final BangumiItem item;
  final int index;
  final bool showRating;

  @override
  Widget build(BuildContext context) {
    final title = item.nameCn.isEmpty ? item.name : item.nameCn;
    void open() => context.pushNamed('/info/', arguments: item);
    return Semantics(
      identifier: 'tv-poster-$index', container: true, button: true,
      excludeSemantics: true, label: title, onTap: open,
      child: GestureDetector(
        onTap: open,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Stack(fit: StackFit.expand, children: [
            LayoutBuilder(builder: (_, box) => Hero(
              tag: item.id,
              flightShuttleBuilder: NetworkImgLayer.heroFlightShuttleBuilder,
              child: NetworkImgLayer(src: item.images['large'] ?? item.images['common'],
                width: box.maxWidth, height: box.maxHeight),
            )),
            const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(
              begin: Alignment.topCenter, end: Alignment.bottomCenter,
              colors: [Colors.transparent, Color(0x90071120), Color(0xFF071120)],
              stops: [.48, .79, 1],
            ))),
            Positioned(left: 12, right: 12, bottom: 12, child: Text(title,
              maxLines: 2, overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.white, fontSize: 18, height: 1.25, fontWeight: FontWeight.w700,
                shadows: [Shadow(blurRadius: 5, color: Colors.black)]))),
            if (showRating && item.ratingScore > 0)
              Positioned(right: 8, top: 8, child: DecoratedBox(
                decoration: BoxDecoration(color: const Color(0xD9101622), borderRadius: BorderRadius.circular(8)),
                child: Padding(padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                  child: Text('★ ${item.ratingScore.toStringAsFixed(1)}',
                    style: const TextStyle(color: Color(0xFFFFCE68), fontSize: 15, fontWeight: FontWeight.bold))),
              )),
          ]),
        ),
      ),
    );
  }
}
