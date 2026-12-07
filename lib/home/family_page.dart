// 【負責人：張芷瑜】
// 家人／照顧者看的頁面（長者不用看），分三頁：練習紀錄／週報／設定與管理
// - 最近 14 天練習了幾個遊戲、這週練了幾天（建議一週 2–3 天，C13）
// - 每個遊戲：玩過幾次、最近一次是哪天、進步或退步、現在的難度
// - 週報：系統先用規則寫一段；有 AI 金鑰時，可以請 AI 寫得更口語（只傳數字，不傳照片和真名）
// - 懷舊拼圖驗證：看最久的照片，長者說「很特別」的比例（驗證「看最久＝有感觸」準不準）
// - 研究資料：顯示這位長者的完整紀錄（只有編號），可以複製出來分析
// - 回憶短片：看了幾次、看完幾次、隔天有沒有回來練習（獎勵有沒有用，要靠這個實測）
// - 設定與管理：聲音、唸題目、AI 金鑰、回憶照片（AI 先寫好旁白）、管理長者（刪除）、全部重設
import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mystore/main_game.dart';
import 'package:mystore/core/ai.dart';
import 'package:mystore/core/hub_store.dart';
import 'package:mystore/core/ui.dart';
import 'package:mystore/core/voice.dart';
import 'package:mystore/core/device_input.dart';
import 'package:mystore/home/memory_short.dart';

const _games = [
  ['number', '數字記憶'],
  ['store', '巷口柑仔店'],
  ['mole', '節奏打地鼠'],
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
  int tab = 0; // 0 練習紀錄、1 週報、2 設定與管理

  @override
  void initState() {
    super.initState();
    AiHelper.load().then((_) => mounted ? setState(() {}) : null);
    MemoryStore.load().then((_) => mounted ? setState(() {}) : null);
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

  Widget tabBtn(String label, int i) {
    final g = widget.game;
    final on = tab == i;
    return GestureDetector(
      onTap: () => setState(() => tab = i),
      child: Container(
        width: 200,
        height: 56,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: on ? C.accent : C.card,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: on ? C.accent : C.border, width: 3),
        ),
        child: Text(label, style: ts(g, 24, w: FontWeight.w800, color: on ? C.card : C.text)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final g = widget.game;
    return Scene(
      bg: null,
      veil: 0,
      child: Stack(children: [
        Positioned(
          left: 24,
          right: 24,
          top: 12,
          child: Row(children: [
            Image.asset(HubStore.profileFace ?? 'lib/assets/images/grandma_0.png', height: 60),
            const SizedBox(width: 8),
            Text('${HubStore.profileName}（編號 ${HubStore.profileId}）', style: ts(g, 26, w: FontWeight.w800, serif: true)),
            const Spacer(),
            BigBtn(g, '回首頁', width: 160, height: 60, size: 26, onTap: close),
          ]),
        ),
        Positioned(
          left: 24,
          top: 86,
          child: Row(children: [
            tabBtn('練習紀錄', 0),
            const SizedBox(width: 12),
            tabBtn('週報', 1),
            const SizedBox(width: 12),
            tabBtn('設定與管理', 2),
          ]),
        ),
        Positioned(left: 24, right: 24, top: 158, bottom: 18, child: [records, report, manage][tab](context)),
      ]),
    );
  }

  // ===== 第 1 頁：練習紀錄 =====
  Widget records(BuildContext context) {
    final g = widget.game;
    final days14 = HubStore.dailyCounts(14);
    final maxC = days14.fold<int>(1, (a, b) => b > a ? b : a);
    // 懷舊拼圖驗證：只算「真的靠停留時間選出來、不是示範照片」的那幾次
    final checks = HubStore.plays('puzzle').where((e) => e['byDwell'] == true && e['demo'] != true && e['special'] != null).toList();
    final hit = checks.where((e) => e['special'] == true).length;
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SizedBox(
        width: 440,
        child: Column(children: [
          Panel(
            padding: const EdgeInsets.fromLTRB(18, 10, 18, 12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              // 先用一句話說重點，圖只是輔助（長者和家屬不一定看得懂圖：Reading Turchioe 2020）
              Text('最近 14 天，有 ${days14.where((c) => c > 0).length} 天有練習', style: ts(g, 24, w: FontWeight.w900, color: C.accent)),
              Text('每天玩了幾個遊戲：', style: ts(g, 18, color: C.muted)),
              const SizedBox(height: 8),
              SizedBox(
                height: 150,
                child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  for (int i = 0; i < 14; i++)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 3),
                        child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                          if (days14[i] > 0) Text('${days14[i]}', style: ts(g, 14, color: C.muted)),
                          Container(height: days14[i] == 0 ? 3 : 115 * days14[i] / maxC, decoration: BoxDecoration(color: i == 13 ? C.accent : C.good, borderRadius: BorderRadius.circular(4))),
                        ]),
                      ),
                    ),
                ]),
              ),
              Row(children: [Text('14 天前', style: ts(g, 15, color: C.muted)), const Spacer(), Text('今天', style: ts(g, 15, color: C.muted))]),
            ]),
          ),
          const SizedBox(height: 12),
          Panel(
            padding: const EdgeInsets.fromLTRB(18, 10, 18, 10),
            child: SizedBox(
              width: double.infinity,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('懷舊拼圖：「看最久的照片」準不準？', style: ts(g, 19, w: FontWeight.w800)),
                Text(checks.isEmpty ? '還沒有資料（用自己的照片玩才算）' : '長者說「很特別」：$hit／${checks.length} 次（${(hit * 100 / checks.length).round()}%）',
                    style: ts(g, 20, w: FontWeight.w700, color: C.accent)),
                const SizedBox(height: 8),
                // 回憶短片有沒有用：沒有直接文獻，所以用觀看紀錄實測
                Text('回憶短片：有沒有吸引長者？', style: ts(g, 19, w: FontWeight.w800)),
                Builder(builder: (_) {
                  final v = MemoryStore.views();
                  final done = v.where((e) => e['done'] == true).length;
                  final (back, total) = MemoryStore.nextDayReturn();
                  return Text(
                      v.isEmpty ? '還沒看過' : '看了 ${v.length} 次、看完 $done 次${total == 0 ? '' : '；看完隔天回來練 $back／$total 天'}',
                      style: ts(g, 20, w: FontWeight.w700, color: C.accent));
                }),
              ]),
            ),
          ),
        ]),
      ),
      const SizedBox(width: 16),
      Expanded(
        child: Panel(
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 10),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Row(children: [
              Expanded(flex: 4, child: Text('遊戲', style: ts(g, 18, color: C.muted))),
              Expanded(flex: 2, child: Text('次數', style: ts(g, 18, color: C.muted))),
              Expanded(flex: 3, child: Text('最近', style: ts(g, 18, color: C.muted))),
              Expanded(flex: 3, child: Text('上次比前次', style: ts(g, 18, color: C.muted))),
            ]),
            for (final gm in _games)
              Padding(
                padding: const EdgeInsets.only(top: 9),
                child: Row(children: [
                  Expanded(flex: 4, child: Text(gm[1], style: ts(g, 22, w: FontWeight.w700))),
                  Expanded(flex: 2, child: Text('${HubStore.plays(gm[0]).length}', style: ts(g, 22))),
                  Expanded(flex: 3, child: Text(_ago(HubStore.daysSince(gm[0])), style: ts(g, 22))),
                  Expanded(
                    flex: 3,
                    child: Builder(builder: (_) {
                      final t = HubStore.trend(gm[0]);
                      final n = HubStore.plays(gm[0]).length;
                      return Text(n < 2 ? '—' : (t > 0 ? '↑ 進步' : (t < 0 ? '↓ 多練一下' : '→ 差不多')), style: ts(g, 22, w: FontWeight.w700, color: t > 0 ? C.good : (t < 0 ? C.accent : C.muted)));
                    }),
                  ),
                ]),
              ),
          ]),
        ),
      ),
    ]);
  }

  // ===== 第 2 頁：週報 =====
  Widget report(BuildContext context) {
    final g = widget.game;
    return Panel(
      color: C.goodBg,
      border: C.good,
      padding: const EdgeInsets.fromLTRB(26, 14, 26, 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Text(aiText == null ? '這週的週報（系統整理）' : '這週的週報（AI 寫的）', style: ts(g, 28, w: FontWeight.w900, serif: true)),
          const Spacer(),
          BigBtn(g, asking ? 'AI 寫作中…' : '請 AI 寫得更口語', width: 250, height: 56, size: 22, onTap: AiHelper.key.isEmpty || asking ? null : askAi),
        ]),
        const SizedBox(height: 10),
        Expanded(child: SingleChildScrollView(child: Text(aiText ?? ruleReport(), style: ts(g, 26).copyWith(height: 1.6)))),
        Text(AiHelper.key.isEmpty ? '要用 AI 寫週報，先到「設定與管理」填 AI 金鑰。' : 'AI 只收到練習次數和進步退步，不會收到照片和名字；內容是練習建議，不是醫療建議。', style: ts(g, 17, color: C.muted)),
      ]),
    );
  }

  // ===== 第 3 頁：設定與管理 =====
  Widget manage(BuildContext context) {
    final g = widget.game;
    Widget toggle(String label, bool on, ValueChanged<bool> set) => Row(children: [
          Expanded(child: Text(label, style: ts(g, 24, w: FontWeight.w700))),
          BigBtn(g, '開', primary: on, width: 90, height: 54, size: 22, onTap: () => set(true)),
          const SizedBox(width: 8),
          BigBtn(g, '關', primary: !on, width: 90, height: 54, size: 22, onTap: () => set(false)),
        ]);
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Expanded(child: ManageElders(g: g, onChanged: () => setState(() {}))),
      const SizedBox(width: 16),
      SizedBox(
        width: 430,
        child: Panel(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 14),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            toggle('音效', g.isSoundOn, (v) => setState(() {
                  g.isSoundOn = v;
                  g.saveProgress();
                })),
            const SizedBox(height: 10),
            toggle('幫我唸出題目', g.isReadAloudOn, (v) => setState(() {
                  g.isReadAloudOn = v;
                  g.saveProgress();
                })),
            const SizedBox(height: 4),
            Text('字一律是大字，長者不用調。', style: ts(g, 16, color: C.muted)),
            const SizedBox(height: 12),
            Row(children: [
              BigBtn(g, 'AI 金鑰', width: 185, height: 60, size: 22, onTap: () => canvasDialog(context, _KeyDialog(g: g)).then((_) => setState(() {}))),
              const SizedBox(width: 12),
              BigBtn(g, '研究資料', width: 185, height: 60, size: 22, onTap: () => canvasDialog(context, _DataDialog(g: g))),
            ]),
            const SizedBox(height: 12),
            BigBtn(g, '回憶短片的照片', width: 382, height: 60, size: 22, onTap: () => canvasDialog(context, _MemoryPhotosDialog(g: g))),
            const SizedBox(height: 12),
            // 長者在懷舊拼圖按「我想說給家人聽」錄的話
            BigBtn(g, '長輩說給您聽的話', width: 382, height: 60, size: 22, onTap: () => canvasDialog(context, _ToldDialog(g: g))),
          ]),
        ),
      ),
    ]);
  }
}

/// 管理長者：列出所有長者，可以刪除；也可以全部重設。家人頁和選人畫面都會用到。
class ManageElders extends StatefulWidget {
  final MyStoreGame g;
  final VoidCallback? onChanged;
  final bool inDialog;
  const ManageElders({super.key, required this.g, this.onChanged, this.inDialog = false});
  @override
  State<ManageElders> createState() => _ManageEldersState();
}

class _ManageEldersState extends State<ManageElders> {
  String? confirm; // 等待再按一次確認的長者編號；'ALL' 是全部重設

  Future<void> _afterDelete() async {
    final g = widget.g;
    widget.onChanged?.call();
    if (HubStore.profileId == null) {
      // 刪掉的是現在這位，或全部重設：回到選人／第一次設定
      if (widget.inDialog && mounted) Navigator.pop(context);
      g.overlays.clear();
      g.overlays.add('LoginPage');
    } else {
      setState(() => confirm = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final g = widget.g;
    final list = HubStore.profiles;
    return Panel(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 14),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('長者名單（${list.length} 位）', style: ts(g, 24, w: FontWeight.w900)),
        const SizedBox(height: 6),
        SizedBox(
          height: 228,
          child: ListView(children: [
            for (final p in list)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(children: [
                  Image.asset(p['face'] ?? 'lib/assets/images/grandma_0.png', height: 50),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text('${p['name']}（${p['id']}）${p['id'] == HubStore.profileId ? '・現在' : ''}', maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(g, 22, w: FontWeight.w700)),
                  ),
                  BigBtn(g, confirm == p['id'] ? '確定刪除？' : '刪除', primary: confirm == p['id'], width: 150, height: 50, size: 20, onTap: () async {
                    if (confirm != p['id']) return setState(() => confirm = p['id']);
                    await HubStore.removeProfile(p['id']);
                    await _afterDelete();
                  }),
                ]),
              ),
          ]),
        ),
        Text(confirm == null ? '刪除會一起刪掉這位長者的所有紀錄和照片。' : '再按一次「確定刪除？」才會真的刪掉。', style: ts(g, 16, color: confirm == null ? C.muted : C.accent)),
        const SizedBox(height: 8),
        Row(children: [
          BigBtn(g, confirm == 'ALL' ? '確定全部清除？' : '全部重設', primary: confirm == 'ALL', width: 230, height: 54, size: 20, onTap: () async {
            if (confirm != 'ALL') return setState(() => confirm = 'ALL');
            await HubStore.resetAll();
            await _afterDelete();
          }),
          const SizedBox(width: 10),
          Expanded(child: Text('回到剛安裝的樣子（所有長者、紀錄、設定都會清掉）', style: ts(g, 15, color: C.muted))),
        ]),
        if (widget.inDialog) ...[
          const SizedBox(height: 10),
          Center(child: BigBtn(g, '關閉', width: 180, height: 56, size: 22, onTap: () => Navigator.pop(context))),
        ],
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

/// 回憶短片的照片：家人加照片，AI 在背景先寫好旁白和聊天問題（長者看短片時不用等）
class _MemoryPhotosDialog extends StatefulWidget {
  final MyStoreGame g;
  const _MemoryPhotosDialog({required this.g});
  @override
  State<_MemoryPhotosDialog> createState() => _MemoryPhotosDialogState();
}

class _MemoryPhotosDialogState extends State<_MemoryPhotosDialog> {
  bool working = false;
  String? recording; // 正在錄哪一張的代號
  int recSec = 0;
  Timer? _recTimer;
  String? note;

  @override
  void dispose() {
    _recTimer?.cancel();
    if (recording != null) Voice.cancelRecord();
    Voice.stop();
    super.dispose();
  }

  Future<void> startRec(ShortPhoto p) async {
    if (recording != null) return;
    Voice.stop();
    final ok = await Voice.startRecord();
    if (!mounted) return;
    if (!ok) {
      setState(() => note = '沒辦法用麥克風，請允許這個網頁／App 使用麥克風');
      return;
    }
    setState(() {
      recording = p.key;
      recSec = 0;
      note = null;
    });
    _recTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() => recSec++);
      if (recSec >= Voice.maxSec) stopRec(); // 最多 30 秒
    });
  }

  Future<void> stopRec() async {
    final key = recording;
    _recTimer?.cancel();
    if (key == null) return;
    setState(() => recording = null);
    final v = await Voice.stopRecord();
    if (!mounted) return;
    if (v == null) {
      setState(() => note = '錄音太短或沒錄到，請再試一次');
      return;
    }
    await MemoryStore.setVoice(key, v);
    if (mounted) setState(() => note = '錄好了！短片播到這張照片時會放出來');
  }

  Widget voiceRow(ShortPhoto p) {
    final g = widget.g;
    final has = MemoryStore.voices.containsKey(p.key);
    if (recording == p.key) {
      return BigBtn(g, '停止（$recSec 秒）', primary: true, width: 180, height: 46, size: 18, onTap: stopRec);
    }
    if (!has) return BigBtn(g, '錄一段話', width: 180, height: 46, size: 18, onTap: recording == null ? () => startRec(p) : null);
    return Row(mainAxisSize: MainAxisSize.min, children: [
      BigBtn(g, '聽', width: 56, height: 46, size: 18, onTap: () => Voice.play(MemoryStore.voices[p.key]!)),
      const SizedBox(width: 6),
      BigBtn(g, '重錄', width: 70, height: 46, size: 18, onTap: recording == null ? () => startRec(p) : null),
      const SizedBox(width: 6),
      BigBtn(g, '刪', quiet: true, width: 42, height: 46, size: 18, onTap: () async {
        Voice.stop();
        await MemoryStore.setVoice(p.key, null);
        if (mounted) setState(() {});
      }),
    ]);
  }

  @override
  void initState() {
    super.initState();
    MemoryStore.load().then((_) => mounted ? setState(() {}) : null);
  }

  Future<void> writeAi() async {
    if (AiHelper.key.isEmpty) return;
    setState(() => working = true);
    final mine = [for (final b in MemoryStore.photos) MemoryStore.pool().firstWhere((p) => p.b64 == b)];
    await MemoryStore.prepare(only: mine, onEach: () => mounted ? setState(() {}) : null);
    if (mounted) setState(() => working = false);
  }

  @override
  Widget build(BuildContext context) {
    final g = widget.g;
    final n = MemoryStore.photos.length;
    final left = MemoryStore.maxPhotos - n;
    return SizedBox(
      width: 820,
      child: Panel(
        padding: const EdgeInsets.all(22),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text('回憶短片的照片（$n／${MemoryStore.maxPhotos} 張）', style: ts(g, 26, w: FontWeight.w900)),
          Text('長者每天練習完，會看到 3 張照片做成的短片。每天換一組。\n沒有加照片的話，會用懷舊拼圖的照片或示範照片。', textAlign: TextAlign.center, style: ts(g, 18, color: C.muted)),
          const SizedBox(height: 10),
          SizedBox(
            height: 196,
            // 家人沒加照片時，這裡是短片會用的拼圖照片或示範照片，一樣可以錄一段話
            child: ListView(scrollDirection: Axis.horizontal, children: [
              for (final p in MemoryStore.pool())
                Padding(
                  padding: const EdgeInsets.only(right: 10),
                  child: Column(children: [
                    Stack(children: [
                      ClipRRect(borderRadius: BorderRadius.circular(12), child: SizedBox(width: 180, height: 140, child: p.image())),
                      Positioned(
                        left: 6,
                        bottom: 6,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(color: MemoryStore.ai.containsKey(p.key) ? C.good : C.muted, borderRadius: BorderRadius.circular(10)),
                          child: Text(p.asset != null ? '示範照片' : (MemoryStore.ai.containsKey(p.key) ? 'AI 旁白好了' : '規則旁白'), style: ts(g, 14, w: FontWeight.w700, color: C.card)),
                        ),
                      ),
                      if (MemoryStore.voices.containsKey(p.key))
                        Positioned(
                          right: 6,
                          top: 6,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(color: C.accent, borderRadius: BorderRadius.circular(10)),
                            child: Text('有家人錄音', style: ts(g, 14, w: FontWeight.w700, color: C.card)),
                          ),
                        ),
                    ]),
                    const SizedBox(height: 6),
                    voiceRow(p),
                  ]),
                ),
            ]),
          ),
          Text(note ?? '每張照片可以錄一段話（30 秒內），例如「媽，這是我們在巷口拍的」。短片播到那張照片時，會放家人的聲音。',
              textAlign: TextAlign.center, style: ts(g, 17, w: FontWeight.w700, color: note == null ? C.text : C.accent)),
          const SizedBox(height: 8),
          Text(
              AiHelper.key.isEmpty
                  ? '沒有 AI 金鑰：旁白用固定的句子。填了金鑰，AI 會看照片寫專屬的旁白和問題。'
                  : 'AI 旁白已寫好 ${MemoryStore.readyCount}／$n 張。AI 只看照片、寫字，不改照片、不合成人臉或聲音。',
              textAlign: TextAlign.center,
              style: ts(g, 17, color: C.muted)),
          Text('提醒：已過世親人的照片可能讓長者難過，請挑的時候留意（N7）。', style: ts(g, 16, color: C.accent)),
          const SizedBox(height: 12),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            BigBtn(g, '加照片', primary: true, width: 170, height: 60, size: 24, onTap: left <= 0
                ? null
                : () async {
                    final add = await DeviceInput.pickPhotos(max: left);
                    if (!mounted || add.isEmpty) return;
                    await MemoryStore.addPhotos(add);
                    if (!mounted) return;
                    setState(() {});
                    writeAi(); // 加好就在背景請 AI 寫旁白
                  }),
            const SizedBox(width: 12),
            BigBtn(g, working ? 'AI 寫作中…' : '請 AI 寫旁白', width: 210, height: 60, size: 22, onTap: AiHelper.key.isEmpty || working || n == 0 || MemoryStore.readyCount == n ? null : writeAi),
            const SizedBox(width: 12),
            BigBtn(g, '全部清除', quiet: true, width: 160, height: 60, size: 22, onTap: n == 0
                ? null
                : () async {
                    await MemoryStore.clearPhotos();
                    if (mounted) setState(() {});
                  }),
            const SizedBox(width: 12),
            BigBtn(g, '關閉', width: 130, height: 60, size: 22, onTap: () => Navigator.pop(context)),
          ]),
        ]),
      ),
    );
  }
}

/// 長者在懷舊拼圖說給家人聽的話：家人在這裡聽（只存在這支手機）
class _ToldDialog extends StatefulWidget {
  final MyStoreGame g;
  const _ToldDialog({required this.g});
  @override
  State<_ToldDialog> createState() => _ToldDialogState();
}

class _ToldDialogState extends State<_ToldDialog> {
  @override
  void initState() {
    super.initState();
    MemoryStore.load().then((_) => mounted ? setState(() {}) : null);
  }

  @override
  void dispose() {
    Voice.stop();
    super.dispose();
  }

  String _when(String iso) {
    final t = DateTime.tryParse(iso);
    if (t == null) return '';
    return '${t.month}/${t.day} ${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final g = widget.g;
    final list = MemoryStore.told;
    return SizedBox(
      width: 820,
      child: Panel(
        padding: const EdgeInsets.all(22),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text('長輩說給您聽的話（${list.length} 段）', style: ts(g, 26, w: FontWeight.w900)),
          Text('長輩在懷舊拼圖看到照片時，按「我想說給家人聽」錄下的話。只存在這支手機，最多留最近 ${MemoryStore.maxTold} 段。', textAlign: TextAlign.center, style: ts(g, 17, color: C.muted)),
          const SizedBox(height: 12),
          SizedBox(
            height: 300,
            child: list.isEmpty
                ? Center(child: Text('還沒有錄音。長輩玩懷舊拼圖時，答題那一頁可以按「我想說給家人聽」。', textAlign: TextAlign.center, style: ts(g, 20, color: C.muted)))
                : ListView(children: [
                    for (int i = 0; i < list.length; i++)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Row(children: [
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text('${_when(list[i]['time'] ?? '')}・${list[i]['photo'] ?? ''}', style: ts(g, 20, w: FontWeight.w800)),
                              Text('問題：${list[i]['q'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(g, 17, color: C.muted)),
                            ]),
                          ),
                          BigBtn(g, '聽', primary: true, width: 90, height: 54, size: 22, onTap: () => Voice.play(list[i])),
                          const SizedBox(width: 8),
                          BigBtn(g, '刪', quiet: true, width: 70, height: 54, size: 22, onTap: () async {
                            Voice.stop();
                            await MemoryStore.removeTold(i);
                            if (mounted) setState(() {});
                          }),
                        ]),
                      ),
                  ]),
          ),
          const SizedBox(height: 10),
          BigBtn(g, '關閉', width: 160, height: 60, size: 22, onTap: () => Navigator.pop(context)),
        ]),
      ),
    );
  }
}
