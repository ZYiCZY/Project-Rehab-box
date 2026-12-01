// 【負責人：張芷瑜】
// 家人／照顧者看的頁面（長者不用看）
// - 最近 14 天練習了幾個遊戲、這週練了幾天（建議一週 2–3 天，C13）
// - 每個遊戲：玩過幾次、最近一次是哪天、進步或退步、現在的難度
// - 週報：系統先用規則寫一段；有 AI 金鑰時，可以請 AI 寫得更口語（只傳數字，不傳照片和真名）
// - 懷舊拼圖驗證：看最久的照片，長者說「很特別」的比例（驗證「看最久＝有感觸」準不準）
// - 研究資料：顯示這位長者的完整紀錄（只有編號），可以複製出來分析
// - 換長者、設定 AI 金鑰
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mystore/main_game.dart';
import 'package:mystore/core/ai.dart';
import 'package:mystore/core/hub_store.dart';
import 'package:mystore/core/ui.dart';

const _games = [
  ['number', '數字記憶'],
  ['mole', '記憶打地鼠'],
  ['tea', '泡茶'],
  ['puzzle', '懷舊拼圖'],
  ['breath', '三球呼吸'],
  ['balloon', '吹氣熱氣球'],
];

class FamilyPage extends StatefulWidget {
  final MyStoreGame game;
  const FamilyPage({super.key, required this.game});
  @override
  State<FamilyPage> createState() => _FamilyPageState();
}

class _FamilyPageState extends State<FamilyPage> {
  String? aiText;
  bool asking = false;

  @override
  void initState() {
    super.initState();
    AiHelper.load().then((_) => mounted ? setState(() {}) : null);
  }

  /// 這週（最近 7 天）的統計，週報和 AI 都用這份
  List<String> facts() {
    final now = DateTime.now();
    final weekAgo = now.subtract(const Duration(days: 7));
    final recent = HubStore.log.where((e) {
      final t = DateTime.tryParse(e['time'] ?? '');
      return t != null && t.isAfter(weekAgo) && HubStore.metric[e['game']] != null;
    }).toList();
    final days = HubStore.dailyCounts(7).where((c) => c > 0).length;
    final out = <String>['最近 7 天有練習的天數：$days 天（建議一週 2–3 天）', '最近 7 天玩了 ${recent.length} 個遊戲'];
    for (final gm in _games) {
      final n = recent.where((e) => e['game'] == gm[0]).length;
      if (n == 0) continue;
      final t = HubStore.trend(gm[0]);
      out.add('${gm[1]}：玩 $n 次，最近一次${t > 0 ? '比上次進步' : (t < 0 ? '比上次退步' : '跟上次差不多')}');
    }
    final none = _games.where((gm) => recent.every((e) => e['game'] != gm[0])).map((gm) => gm[1]).toList();
    if (none.isNotEmpty) out.add('這週沒玩：${none.join('、')}');
    return out;
  }

  /// 不用 AI 的週報（規則寫的），AI 連不上時也看得到
  String ruleReport() {
    final days = HubStore.dailyCounts(7).where((c) => c > 0).length;
    final up = _games.where((gm) => HubStore.trend(gm[0]) > 0).map((gm) => gm[1]).toList();
    final down = _games.where((gm) => HubStore.trend(gm[0]) < 0).map((gm) => gm[1]).toList();
    final b = StringBuffer();
    if (days == 0) {
      b.write('這週還沒有練習。可以陪長輩一起打開，先玩一個簡單的。');
    } else {
      b.write('這週練習了 $days 天${days >= 2 ? '，有達到建議的一週 2–3 天，很棒！' : '，建議一週 2–3 天。'}');
    }
    if (up.isNotEmpty) b.write('\n進步的：${up.join('、')}。');
    if (down.isNotEmpty) b.write('\n上次比較吃力的：${down.join('、')}，系統已經把難度調低，可以多陪著玩。');
    return b.toString();
  }

  Future<void> askAi() async {
    setState(() => asking = true);
    final r = await AiHelper.weeklyReport(facts().join('\n'));
    if (!mounted) return;
    setState(() {
      asking = false;
      aiText = r ?? '（AI 現在連不上，先看上面系統整理的內容）';
    });
  }

  String _ago(int? d) => d == null ? '沒玩過' : (d == 0 ? '今天' : '$d 天前');

  void close() => widget.game.overlays.remove('FamilyPage');

  @override
  Widget build(BuildContext context) {
    final g = widget.game;
    final days14 = HubStore.dailyCounts(14);
    final maxC = days14.fold<int>(1, (a, b) => b > a ? b : a);
    // 懷舊拼圖驗證：只算「真的靠停留時間選出來、不是示範照片」的那幾次
    final checks = HubStore.plays('puzzle').where((e) => e['byDwell'] == true && e['demo'] != true && e['special'] != null).toList();
    final hit = checks.where((e) => e['special'] == true).length;
    return Scene(
      bg: null,
      veil: 0,
      child: Stack(children: [
        Positioned(
          left: 24,
          right: 24,
          top: 12,
          child: Row(children: [
            Panel(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              child: Text('家人看看：${HubStore.profileName}（編號 ${HubStore.profileId}）', style: ts(g, 26, w: FontWeight.w800, serif: true)),
            ),
            const Spacer(),
            BigBtn(g, '回首頁', width: 160, height: 60, size: 26, onTap: close),
          ]),
        ),
        // 最近 14 天
        Positioned(
          left: 24,
          top: 92,
          width: 460,
          child: Panel(
            padding: const EdgeInsets.fromLTRB(18, 10, 18, 12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('最近 14 天練習了幾個遊戲', style: ts(g, 21, w: FontWeight.w800)),
              const SizedBox(height: 8),
              SizedBox(
                height: 110,
                child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  for (int i = 0; i < 14; i++)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 3),
                        child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                          if (days14[i] > 0) Text('${days14[i]}', style: ts(g, 13, color: C.muted)),
                          Container(height: days14[i] == 0 ? 3 : 80 * days14[i] / maxC, decoration: BoxDecoration(color: i == 13 ? C.accent : C.good, borderRadius: BorderRadius.circular(4))),
                        ]),
                      ),
                    ),
                ]),
              ),
              Row(children: [Text('14 天前', style: ts(g, 14, color: C.muted)), const Spacer(), Text('今天', style: ts(g, 14, color: C.muted))]),
            ]),
          ),
        ),
        // 每個遊戲
        Positioned(
          left: 24,
          top: 300,
          width: 460,
          child: Panel(
            padding: const EdgeInsets.fromLTRB(18, 10, 18, 10),
            child: Column(children: [
              Row(children: [
                Expanded(flex: 4, child: Text('遊戲', style: ts(g, 17, color: C.muted))),
                Expanded(flex: 2, child: Text('次數', style: ts(g, 17, color: C.muted))),
                Expanded(flex: 3, child: Text('最近', style: ts(g, 17, color: C.muted))),
                Expanded(flex: 3, child: Text('上次比前次', style: ts(g, 17, color: C.muted))),
              ]),
              for (final gm in _games)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Row(children: [
                    Expanded(flex: 4, child: Text(gm[1], style: ts(g, 20, w: FontWeight.w700))),
                    Expanded(flex: 2, child: Text('${HubStore.plays(gm[0]).length}', style: ts(g, 20))),
                    Expanded(flex: 3, child: Text(_ago(HubStore.daysSince(gm[0])), style: ts(g, 20))),
                    Expanded(
                      flex: 3,
                      child: Builder(builder: (_) {
                        final t = HubStore.trend(gm[0]);
                        final n = HubStore.plays(gm[0]).length;
                        return Text(n < 2 ? '—' : (t > 0 ? '↑ 進步' : (t < 0 ? '↓ 退步' : '→ 差不多')), style: ts(g, 20, w: FontWeight.w700, color: t > 0 ? C.good : (t < 0 ? C.accent : C.muted)));
                      }),
                    ),
                  ]),
                ),
            ]),
          ),
        ),
        // 週報
        Positioned(
          left: 500,
          top: 92,
          width: 476,
          child: Panel(
            color: C.goodBg,
            border: C.good,
            padding: const EdgeInsets.fromLTRB(18, 10, 18, 12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Text('這週的週報', style: ts(g, 24, w: FontWeight.w900, serif: true)),
                const Spacer(),
                BigBtn(g, asking ? 'AI 寫作中…' : '請 AI 寫週報', width: 190, height: 50, size: 20, onTap: AiHelper.key.isEmpty || asking ? null : askAi),
              ]),
              const SizedBox(height: 6),
              SizedBox(
                height: 200,
                child: SingleChildScrollView(child: Text(aiText ?? ruleReport(), style: ts(g, 20).copyWith(height: 1.5))),
              ),
              Text(AiHelper.key.isEmpty ? '要用 AI 寫週報，先在下面「AI 金鑰」填入金鑰。' : 'AI 只看上面的練習次數，不會收到照片和名字；內容是練習建議，不是醫療建議。',
                  style: ts(g, 15, color: C.muted)),
            ]),
          ),
        ),
        // 懷舊拼圖驗證
        Positioned(
          left: 500,
          top: 392,
          width: 476,
          child: Panel(
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 8),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('懷舊拼圖：「看最久的照片」準不準？', style: ts(g, 19, w: FontWeight.w800)),
              Text(checks.isEmpty ? '還沒有資料（要用自己的照片玩，示範照片不算）' : '長者說「很特別」：$hit／${checks.length} 次（${(hit * 100 / checks.length).round()}%）',
                  style: ts(g, 20, w: FontWeight.w700, color: C.accent)),
            ]),
          ),
        ),
        // 下方按鈕
        Positioned(
          left: 500,
          top: 492,
          child: Row(children: [
            BigBtn(g, '換長者', width: 150, height: 64, size: 22, onTap: () async {
              await HubStore.logout();
              g.overlays.clear();
              g.overlays.add('LoginPage');
            }),
            const SizedBox(width: 12),
            BigBtn(g, 'AI 金鑰', width: 150, height: 64, size: 22, onTap: () => canvasDialog(context, _KeyDialog(g: g)).then((_) => setState(() {}))),
            const SizedBox(width: 12),
            BigBtn(g, '研究資料', width: 150, height: 64, size: 22, onTap: () => canvasDialog(context, _DataDialog(g: g))),
          ]),
        ),
        Positioned(
          left: 500,
          top: 572,
          width: 476,
          child: Text('名字和頭像只存在這台裝置；研究資料只有編號。', style: ts(g, 15, color: C.muted)),
        ),
      ]),
    );
  }
}

class _KeyDialog extends StatefulWidget {
  final MyStoreGame g;
  const _KeyDialog({required this.g});
  @override
  State<_KeyDialog> createState() => _KeyDialogState();
}

class _KeyDialogState extends State<_KeyDialog> {
  late final ctl = TextEditingController(text: AiHelper.key);
  @override
  void dispose() {
    ctl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final g = widget.g;
    return SizedBox(
      width: 640,
      child: Panel(
        padding: const EdgeInsets.all(26),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text('AI 金鑰（Google Gemini 免費版）', style: ts(g, 28, w: FontWeight.w900)),
          const SizedBox(height: 8),
          Text('到 aistudio.google.com 用 Google 帳號申請，貼在下面。\n金鑰只存在這台裝置。', textAlign: TextAlign.center, style: ts(g, 19, color: C.muted)),
          const SizedBox(height: 14),
          TextField(controller: ctl, obscureText: true, style: ts(g, 22), decoration: const InputDecoration(border: OutlineInputBorder(), hintText: '貼上金鑰')),
          const SizedBox(height: 10),
          Text('注意：免費版 Google 可能用傳過去的內容改進產品。懷舊拼圖的照片會傳過去，正式給長者用前要先取得同意。', style: ts(g, 16, color: C.accent)),
          const SizedBox(height: 16),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            BigBtn(g, '清除', width: 160, height: 62, size: 24, onTap: () async {
              await AiHelper.setKey('');
              if (context.mounted) Navigator.pop(context);
            }),
            const SizedBox(width: 16),
            BigBtn(g, '儲存', primary: true, width: 200, height: 62, size: 24, onTap: () async {
              await AiHelper.setKey(ctl.text);
              if (context.mounted) Navigator.pop(context);
            }),
          ]),
        ]),
      ),
    );
  }
}

class _DataDialog extends StatelessWidget {
  final MyStoreGame g;
  const _DataDialog({required this.g});
  @override
  Widget build(BuildContext context) {
    // 研究用：只放編號，不放名字
    final data = const JsonEncoder.withIndent(' ').convert({'id': HubStore.profileId, 'stamps': HubStore.stamps, 'level': HubStore.level, 'log': HubStore.log});
    return SizedBox(
      width: 820,
      child: Panel(
        padding: const EdgeInsets.all(22),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text('研究資料（編號 ${HubStore.profileId}，共 ${HubStore.log.length} 筆）', style: ts(g, 24, w: FontWeight.w900)),
          const SizedBox(height: 8),
          Container(
            height: 330,
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: C.wall.withValues(alpha: .5), borderRadius: BorderRadius.circular(12)),
            child: SingleChildScrollView(child: SelectableText(data, style: const TextStyle(fontSize: 13, fontFamily: 'monospace', color: C.text))),
          ),
          const SizedBox(height: 12),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            BigBtn(g, '複製全部', primary: true, width: 220, height: 60, size: 24, onTap: () {
              Clipboard.setData(ClipboardData(text: data));
              ScaffoldMessenger.maybeOf(context)?.showSnackBar(const SnackBar(content: Text('已複製，可以貼到 Excel 或傳給組員')));
            }),
            const SizedBox(width: 16),
            BigBtn(g, '關閉', width: 160, height: 60, size: 24, onTap: () => Navigator.pop(context)),
          ]),
        ]),
      ),
    );
  }
}
