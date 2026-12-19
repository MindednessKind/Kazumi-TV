import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:kazumi/tv_controls.dart';
import 'package:qr/qr.dart';

class TvSearchTools extends StatelessWidget {
  const TvSearchTools({super.key, required this.submit});
  final ValueChanged<String> submit;

  @override
  Widget build(BuildContext context) => TvRow(
    group: 'tools',
    labels: const ['拼音首字母', '手机扫码搜索'],
    icons: const [Icons.keyboard_rounded, Icons.qr_code_rounded],
    active: -1,
    height: 50,
    choose: (index) async {
      FocusScope.of(context).unfocus();
      final query = await showDialog<String>(
        context: context,
        builder: (_) =>
            index == 0 ? const InitialsDialog() : const PhoneDialog(),
      );
      if (context.mounted && query != null) submit(query);
    },
  );
}

List<String> suggestions(List<String> titles, String prefix) {
  if (prefix.isEmpty) return [];
  final matches = titles
      .where((line) => line.startsWith(prefix.toUpperCase()))
      .toList();
  matches.sort(
    (first, second) => first.indexOf('\t').compareTo(second.indexOf('\t')),
  );
  return matches.map((line) => line.split('\t').last).toList();
}

class InitialsDialog extends StatefulWidget {
  const InitialsDialog({super.key});
  @override
  State<InitialsDialog> createState() => _InitialsState();
}

class _InitialsState extends State<InitialsDialog> {
  String input = '';
  List<String> titles = [];
  final results = ScrollController();
  @override
  void initState() {
    super.initState();
    rootBundle.loadString('assets/tv_titles.txt').then((text) {
      if (mounted) setState(() => titles = const LineSplitter().convert(text));
    });
  }

  @override
  void dispose() {
    results.dispose();
    super.dispose();
  }

  void update(String value) {
    if (results.hasClients) results.jumpTo(0);
    setState(() => input = value);
  }

  @override
  Widget build(BuildContext context) {
    const keys = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';
    final matches = suggestions(titles, input);
    return Dialog(
      insetPadding: const EdgeInsets.all(12),
      child: SizedBox(
        width: 940,
        height: 474,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      input.isEmpty ? '拼音首字母  ·  例如 GMZR' : input,
                      style: Theme.of(context).textTheme.titleLarge,
                      maxLines: 1,
                    ),
                  ),
                  Text('${matches.length} 个候选'),
                ],
              ),
              const SizedBox(height: 10),
              Expanded(
                child: Row(
                  children: [
                    Expanded(
                      flex: 6,
                      child: Column(
                        children: [
                          for (int start = 0; start < keys.length; start += 6)
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 2,
                                ),
                                child: TvRow(
                                  group: 'letters$start',
                                  labels: keys
                                      .substring(start, start + 6)
                                      .split(''),
                                  active: -1,
                                  choose: (index) {
                                    if (input.length < 24)
                                      update(input + keys[start + index]);
                                  },
                                ),
                              ),
                            ),
                          Expanded(
                            child: TvRow(
                              group: 'edit',
                              labels: const ['删除', '清空', '直接搜索'],
                              active: -1,
                              choose: (index) {
                                if (input.isEmpty) return;
                                if (index == 2) {
                                  Navigator.pop(context, input);
                                  return;
                                }
                                update(
                                  index == 0
                                      ? input.substring(0, input.length - 1)
                                      : '',
                                );
                              },
                            ),
                          ),
                        ],
                      ),
                    ),
                    const VerticalDivider(width: 24),
                    Expanded(
                      flex: 5,
                      child: matches.isEmpty
                          ? Center(
                              child: Text(
                                input.isEmpty ? '选择字母后，向右选择片名' : '暂无匹配，可尝试直接搜索',
                              ),
                            )
                          : ListView.builder(
                              controller: results,
                              itemCount: matches.length,
                              itemBuilder: (context, index) {
                                void choose() =>
                                    Navigator.pop(context, matches[index]);
                                return Semantics(
                                  container: true,
                                  identifier: 'candidate-$index',
                                  button: true,
                                  label: matches[index],
                                  excludeSemantics: true,
                                  onTap: choose,
                                  child: ListTile(
                                    title: Text(
                                      matches[index],
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    onTap: choose,
                                  ),
                                );
                              },
                            ),
                    ),
                  ],
                ),
              ),
              const Text(
                '片名索引源自 bangumi-data · CC BY 4.0',
                style: TextStyle(fontSize: 12),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class PhoneSession {
  final HttpServer server;
  final String token;
  bool consumed = false;
  PhoneSession._(this.server, this.token);
  String get url => 'http://${server.address.address}:${server.port}/$token';
  static Future<PhoneSession> start(
    InternetAddress address,
    ValueChanged<String> submit,
  ) async {
    final random = Random.secure();
    final token = base64Url.encode(
      List.generate(18, (_) => random.nextInt(256)),
    );
    final server = await HttpServer.bind(address, 0);
    final session = PhoneSession._(server, token);
    server.listen((request) => session.respond(request, submit));
    return session;
  }

  Future<void> respond(HttpRequest request, ValueChanged<String> submit) async {
    final response = request.response;
    response.headers.contentType = ContentType.html;
    response.headers.set('Cache-Control', 'no-store');
    response.headers.set('Referrer-Policy', 'no-referrer');
    response.headers.set(
      'Content-Security-Policy',
      "default-src 'none'; style-src 'unsafe-inline'; form-action 'self'; frame-ancestors 'none'",
    );
    String? query;
    try {
      if (request.uri.path != '/$token' || consumed) {
        response.statusCode = 404;
      } else if (request.method == 'GET') {
        response.write(
          '''<!doctype html><html lang="zh"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
        <title>Kazumi TV</title><style>body{font:17px system-ui;background:#f4f8f2;color:#15372b;margin:12vh auto;padding:22px;max-width:440px}input,button{box-sizing:border-box;font:inherit;width:100%;border:0;border-radius:16px;padding:18px;margin-top:16px}button{background:#225a43;color:white}</style>
        <h1>Kazumi TV</h1><form method="post"><label>在电视上搜索<input type="search" name="title" placeholder="请输入番剧名称" maxlength="80" required autofocus></label><button>发送到电视</button></form></html>''',
        );
      } else if (request.method == 'POST' &&
          request.contentLength > 0 &&
          request.contentLength <= 2048) {
        final body = await utf8.decoder
            .bind(request)
            .join()
            .timeout(const Duration(seconds: 5));
        final title = Uri.splitQueryString(body)['title']?.trim() ?? '';
        if (title.isEmpty || title.length > 80 || consumed) {
          response.statusCode = 400;
        } else {
          consumed = true;
          query = title;
          response.write(
            '<meta charset="utf-8"><meta name="viewport" content="width=device-width"><h2>已发送，请查看电视</h2>',
          );
        }
      } else {
        response.statusCode = 400;
      }
    } catch (_) {
      response.statusCode = 400;
    } finally {
      await response.close();
    }
    if (query != null) submit(query);
  }

  Future<void> close() async {
    consumed = true;
    await server.close(force: true);
  }
}

class PhoneDialog extends StatefulWidget {
  const PhoneDialog({super.key});
  @override
  State<PhoneDialog> createState() => _PhoneState();
}

class _PhoneState extends State<PhoneDialog> {
  PhoneSession? session;
  Timer? expiry;
  String status = '正在连接局域网…';
  @override
  void initState() {
    super.initState();
    open();
  }

  Future<void> open() async {
    try {
      final networks = await NetworkInterface.list(
        type: InternetAddressType.IPv4,
      );
      final addresses = networks
          .where((network) => !network.name.startsWith('tun'))
          .expand((network) => network.addresses);
      final address = addresses.firstWhere((address) {
        final bytes = address.rawAddress;
        return bytes[0] == 10 ||
            (bytes[0] == 192 && bytes[1] == 168) ||
            (bytes[0] == 172 && bytes[1] >= 16 && bytes[1] <= 31);
      });
      final started = await PhoneSession.start(address, (query) {
        if (mounted && ModalRoute.of(context)?.isCurrent == true)
          Navigator.pop(context, query);
      });
      if (!mounted) {
        await started.close();
        return;
      }
      setState(() => session = started);
      expiry = Timer(const Duration(minutes: 2), () {
        started.close();
        if (mounted)
          setState(() {
            session = null;
            status = '二维码已过期，请重新打开';
          });
      });
    } catch (_) {
      if (mounted) setState(() => status = '无法开启扫码，请检查电视的局域网连接');
    }
  }

  @override
  void dispose() {
    expiry?.cancel();
    session?.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('手机扫码搜索'),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (session == null)
          Text(status)
        else ...[
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: CustomPaint(
                painter: _Code(session!.url),
                size: const Size.square(240),
              ),
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            '手机与电视连接同一局域网，扫码输入片名\n两分钟内有效，发送一次后关闭',
            textAlign: TextAlign.center,
          ),
        ],
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('关闭'),
      ),
    ],
  );
}

class _Code extends CustomPainter {
  final String value;
  _Code(this.value);
  @override
  void paint(Canvas canvas, Size size) {
    final code = QrImage(
      QrCode.fromData(data: value, errorCorrectLevel: QrErrorCorrectLevel.M),
    );
    final unit = size.width / (code.moduleCount + 8);
    canvas.drawRect(Offset.zero & size, Paint()..color = Colors.white);
    final ink = Paint()
      ..color = Colors.black
      ..isAntiAlias = false;
    for (int row = 0; row < code.moduleCount; row++) {
      for (int column = 0; column < code.moduleCount; column++) {
        if (code.isDark(row, column))
          canvas.drawRect(
            Rect.fromLTWH((column + 4) * unit, (row + 4) * unit, unit, unit),
            ink,
          );
      }
    }
  }

  @override
  bool shouldRepaint(_Code oldDelegate) => value != oldDelegate.value;
}
