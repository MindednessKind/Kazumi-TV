# Kazumi TV 2.4.9 · TV6

详情页的开始观看位于评分图下方。播放来源每行三列，按 OK 查看结果，返回键回到来源网格。图片验证码使用应用内数字和字母键盘，方向键移动，OK 选字，选中验证后提交。

全屏播放时，左右键快退和快进，上下键选择上一集和下一集，确认后才切换，返回可取消。短按 OK 暂停或继续，按住 OK 600 毫秒或按菜单键打开播放设置。

顶部左右方向直接切换栏目，首尾循环，无需确认键；搜索在最右侧，方向切换即可打开。下键进入当前分类。分类左右移动、上下换行、OK 应用。推荐页按上键沿当前列逐行回翻，到第一行后继续向上经过分类再进入导航栏。主栏目中按一次返回键可直接将列表和焦点回到顶部。电视版关闭了上游手机版启动更新提示。

手机扫码使用同一可信局域网的 HTTP 单次链接，有效期两分钟。二维码窗口关闭即停止监听。若路由器开启客户端隔离，可用首字母键盘，右移至候选列表后按 OK。

中文片名及编号来自 [bangumi-data 0.3.240](https://github.com/bangumi-data/bangumi-data)，按 [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) 许可使用。通过 pypinyin 转为首字母，去重并保留条目编号。在项目根目录运行 `python tool/tv_titles.py bangumi-data-0.3.240.tgz` 可用该 npm 包重新生成索引。

Flutter 3.50.3，Android SDK 36，NDK 28.2.13676358。源码通用构建目标为 `flutter build apk --release --target-platform=android-arm,android-arm64,android-x64`。交付包使用 Flutter assemble 编译三种架构，复用上游 2.4.9 Android 宿主和插件，使用独立本地密钥签名。自行签名的包无法直接覆盖本次交付包。
