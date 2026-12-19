import 'package:flutter/material.dart';
import 'package:kazumi/tv_controls.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:flutter_modular/flutter_modular.dart';

import 'package:kazumi/bean/appbar/sys_app_bar.dart';
import 'package:kazumi/pages/menu/route_visibility.dart';
import 'package:kazumi/pages/my/my_controller.dart';
import 'package:kazumi/pages/my/my_space_view.dart';

class MyPage extends StatefulWidget {
  const MyPage({super.key, required this.controller});

  final MyController controller;

  @override
  State<MyPage> createState() => _MyPageState();
}

class _MyPageState extends State<MyPage> {
  bool _attached = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _setAttached(!RouteVisibility.isCoveredOf(context));
  }

  @override
  void didUpdateWidget(covariant MyPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_attached && oldWidget.controller != widget.controller) {
      oldWidget.controller.detach();
      widget.controller.attach();
    }
  }

  @override
  void dispose() {
    _setAttached(false);
    super.dispose();
  }

  void _setAttached(bool value) {
    if (_attached == value) return;
    _attached = value;
    if (value) {
      widget.controller.attach();
    } else {
      widget.controller.detach();
    }
  }

  void _open(MyDestination destination) =>
      context.pushNamed(switch (destination) {
        MyDestination.theme => '/settings/theme',
        MyDestination.player => '/settings/player',
        MyDestination.danmaku => '/settings/danmaku/',
        MyDestination.rules => '/settings/plugin/',
        MyDestination.history => '/settings/history/',
        MyDestination.downloads => '/settings/download/',
        MyDestination.sync => '/settings/sync',
        MyDestination.storage => '/settings/storage',
        MyDestination.about => '/settings/about/',
      });

  @override
  Widget build(BuildContext context) {
    if (Theme.of(context).platform == TargetPlatform.android) {
      return Scaffold(body: Observer(builder: (context) {
        final stats = widget.controller.watchStats;
        final rows = [
          [
            ('历史记录', Icons.history_rounded, MyDestination.history),
            ('离线下载 · ${stats.downloadTaskCount}', Icons.download_rounded, MyDestination.downloads),
            ('规则管理', Icons.extension_rounded, MyDestination.rules),
          ],
          [
            ('播放设置', Icons.live_tv_rounded, MyDestination.player),
            ('弹幕设置', Icons.subtitles_rounded, MyDestination.danmaku),
            ('主题外观', Icons.palette_rounded, MyDestination.theme),
          ],
          [
            ('同步备份', Icons.cloud_sync_rounded, MyDestination.sync),
            ('存储管理', Icons.storage_rounded, MyDestination.storage),
            ('关于', Icons.info_outline_rounded, MyDestination.about),
          ],
        ];
        return ListView(padding: const EdgeInsets.fromLTRB(28, 16, 28, 24), children: [
          Padding(padding: const EdgeInsets.fromLTRB(6, 0, 6, 22),
            child: Text('已看 ${stats.watchedBangumiCount} 部番剧，共 ${stats.watchedEpisodeCount} 集',
              style: Theme.of(context).textTheme.headlineSmall)),
          for (final (i, row) in rows.indexed)
            Padding(padding: const EdgeInsets.only(bottom: 12), child: TvRow(
              group: 'personal$i', height: 72, active: -1,
              labels: [for (final item in row) item.$1],
              icons: [for (final item in row) item.$2],
              choose: (index) => _open(row[index].$3),
            )),
          TvRow(group: 'preferences', height: 56, active: -1, labels: const ['全部设置'],
            icons: const [Icons.settings_rounded], choose: (_) => context.pushNamed('/settings/')),
        ]);
      }));
    }
    return Scaffold(
      appBar: SysAppBar(
        toolbarHeight: 72,
        title: Text(
          '我的',
          style: Theme.of(context)
              .textTheme
              .headlineSmall
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
        needTopOffset: false,
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: MySettingsButton(
              onTap: () => context.pushNamed('/settings/'),
            ),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        bottom: false,
        child: Observer(
          builder: (context) => MySpaceView(
            stats: widget.controller.watchStats,
            onOpen: _open,
          ),
        ),
      ),
    );
  }
}
