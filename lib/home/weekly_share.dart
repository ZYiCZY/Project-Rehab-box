import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:mystore/core/ui.dart';
import 'package:mystore/main_game.dart';

class WeeklyShare extends StatefulWidget {
  final MyStoreGame game;
  final int days;
  final List<int> counts;
  final List<String> titles;
  const WeeklyShare(
    this.game,
    this.days,
    this.counts,
    this.titles, {
    super.key,
  });
  @override
  State<WeeklyShare> createState() => _WeeklyShareState();
}

class _WeeklyShareState extends State<WeeklyShare> {
  static const endpoint = String.fromEnvironment('WEEKLY_RELAY');
  final token = TextEditingController();
  bool busy = false;
  String status = '';
  String summary(int days, List<int> counts) {
    final lines = [
      for (var i = 0; i < counts.length; i++)
        if (counts[i] > 0) '${widget.titles[i]} ${counts[i]} 次',
    ];
    return '巷口健仔店｜近七天參與 $days 天。\n${lines.isEmpty ? "還沒有完成紀錄。" : lines.join("、")}';
  }

  @override
  void dispose() {
    token.dispose();
    super.dispose();
  }

  Future<void> run(String action) async {
    if (busy) return;
    setState(() {
      busy = true;
      status = '處理中…';
    });
    var result = '連線失敗，請確認配對碼。原有本機紀錄不受影響。';
    try {
      if (action == 'copy') {
        result = '無法寫入剪貼簿，請選取摘要文字複製。';
        await Clipboard.setData(
          ClipboardData(text: summary(widget.days, widget.counts)),
        );
        result = '已複製摘要，請貼給您信任的家人或據點老師。';
      } else {
        final url = Uri.parse(
          '$endpoint/${action == "POST" ? "report" : "weekly"}',
        );
        if (url.scheme != 'https' || token.text.trim().length < 32) return;
        final req = http.Request(action, url)..followRedirects = false;
        req.headers['Authorization'] = 'Bearer ${token.text.trim()}';
        if (action == 'PUT' || action == 'POST') {
          req.headers['Content-Type'] = 'application/json';
          req.body = jsonEncode({'days': widget.days, 'counts': widget.counts});
        }
        final res = await req
            .send()
            .then(http.Response.fromStream)
            .timeout(const Duration(seconds: 16));
        if (res.statusCode == 204) {
          result = action == 'DELETE' ? '已刪除遠端摘要。' : '已更新遠端摘要。';
        } else if (res.statusCode == 200) {
          final data = jsonDecode(utf8.decode(res.bodyBytes));
          result = action == 'POST'
              ? 'AI 草稿，請核對：${data["text"]}'
              : '遠端摘要（${DateTime.parse(data["updated"]).toLocal().toString().substring(0, 16)}）\n${summary(data["days"], List<int>.from(data["counts"]))}';
        } else if (res.statusCode == 404) {
          result = '此配對尚無摘要。';
        } else if (action == 'POST') {
          result = 'AI 暫時無法使用，請參考本機週報。';
        }
      }
    } catch (_) {
      // No automatic retry or credential persistence.
    } finally {
      if (mounted)
        setState(() {
          status = result;
          busy = false;
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    final g = widget.game;
    Widget button(String label, String action) => BigBtn(
      g,
      label,
      width: 185,
      height: 58,
      size: 22,
      onTap: busy ? null : () => run(action),
    );
    return Panel(
      child: SizedBox(
        width: 820,
        height: 505,
        child: Column(
          children: [
            Row(
              children: [
                Text('分享近七天摘要', style: ts(g, 30, w: FontWeight.w900)),
                const Spacer(),
                BigBtn(
                  g,
                  '關閉',
                  width: 130,
                  height: 58,
                  size: 24,
                  onTap: () => Navigator.pop(context),
                ),
              ],
            ),
            Expanded(
              child: ListView(
                children: [
                  SelectableText(
                    summary(widget.days, widget.counts),
                    style: ts(g, 24),
                  ),
                  Text('僅包含參與天數與各活動次數。請先取得長者同意。', style: ts(g, 20)),
                  if (endpoint.isNotEmpty) ...[
                    Text(
                      '每組配對限一人。更新會覆蓋前次摘要。AI 草稿會將次數送往 Google。',
                      style: ts(g, 18),
                    ),
                    TextField(
                      controller: token,
                      obscureText: true,
                      enableSuggestions: false,
                      autocorrect: false,
                      decoration: const InputDecoration(
                        labelText: '配對碼（關閉後不保留）',
                      ),
                    ),
                    Wrap(
                      spacing: 8,
                      children: [
                        button('更新遠端', 'PUT'),
                        button('讀取遠端', 'GET'),
                        button('AI 草稿', 'POST'),
                      ],
                    ),
                    TextButton(
                      onPressed: busy
                          ? null
                          : () async {
                              final ok = await showDialog<bool>(
                                context: context,
                                builder: (ctx) => AlertDialog(
                                  title: const Text('刪除這組配對的遠端摘要？'),
                                  actions: [
                                    TextButton(
                                      onPressed: () =>
                                          Navigator.pop(ctx, false),
                                      child: const Text('取消'),
                                    ),
                                    TextButton(
                                      onPressed: () => Navigator.pop(ctx, true),
                                      child: const Text('確定刪除'),
                                    ),
                                  ],
                                ),
                              );
                              if (ok == true && mounted) await run('DELETE');
                            },
                      child: const Text('刪除遠端摘要'),
                    ),
                  ],
                  Semantics(
                    liveRegion: true,
                    child: Text(status, style: ts(g, 20, w: FontWeight.w700)),
                  ),
                ],
              ),
            ),
            BigBtn(
              g,
              '複製本機摘要',
              primary: true,
              width: 330,
              onTap: busy ? null : () => run('copy'),
            ),
          ],
        ),
      ),
    );
  }
}
