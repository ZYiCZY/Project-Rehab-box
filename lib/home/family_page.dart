import 'weekly_share.dart';
import 'package:mystore/core/avatar_images.dart';
// Family overview and same-device participation summary. Team tools are opt-in.
import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:mystore/core/practice_summary.dart';
import 'package:flutter/services.dart';
import 'package:mystore/main_game.dart';
import 'package:mystore/core/ai.dart';
import 'package:mystore/core/hub_store.dart';
import 'package:mystore/core/feel.dart';
import 'package:mystore/core/ui.dart';
import 'package:mystore/core/local_video.dart';
import 'package:mystore/core/voice.dart';
import 'package:mystore/core/device_input.dart';
import 'package:mystore/home/memory_short.dart';

const _games = [
  ['number', '數字記憶'],
  ['store', '巷口柑仔店'],
  ['mole', '記憶打地鼠'],
  ['tea', '泡茶'],
  ['puzzle', '懷舊拼圖'],
  ['breath', '吐氣練習'],
  ['balloon', '吹氣熱氣球'],
];

class FamilyPage extends StatefulWidget {
  final MyStoreGame game;
  final bool personalOnly;
  const FamilyPage({super.key, required this.game, this.personalOnly = false});
  @override
  State<FamilyPage> createState() => _FamilyPageState();
}

class _FamilyPageState extends State<FamilyPage> {
  String? aiText;
  bool asking = false;
  int tab = 0; // 0 練習紀錄、1 週報、2 設定與管理
  bool showSettings = false; // 「我的紀錄」頁（使用者本人）切換到設定

  @override
  void initState() {
    super.initState();
    AiHelper.load().then((_) => mounted ? setState(() {}) : null);
    MemoryStore.load().then((_) => mounted ? setState(() {}) : null);
  }

  List<Map<String, dynamic>> get recent {
    final now = DateTime.now();
    final start = DateTime(now.year, now.month, now.day - 6);
    return HubStore.log.where((e) {
      final t = DateTime.tryParse(e['time'].toString())?.toLocal();
      return t != null && !t.isBefore(start) && !t.isAfter(now) && HubStore.metric.containsKey(e['game']);
    }).toList();
  }

  String get tip {
    final plays = recent;
    if (plays.isEmpty) return '可以先陪長輩選一個喜歡的活動，一起試一次。';
    final last = plays.last;
    final dishes = last['dishes'];
    if (dishes is List && dishes.isNotEmpty) return '一起聊聊「${dishes.last}」在家裡通常怎麼煮。';
    if (last['game'] == 'puzzle') return '可以請長輩挑一張喜歡的照片，一起聊聊。';
    return '可以問問長輩，下次想再玩${MemoryStore.names[last['game']]}嗎？';
  }

  /// 這週（最近 7 天）的統計，週報和 AI 都用這份
  List<String> facts() {
    final counts = HubStore.dailyCounts(7);
    final out = <String>['近 7 天參與 ${counts.where((n) => n > 0).length} 天'];
    for (final gm in _games) {
      final n = recent.where((e) => e['game'] == gm[0]).length;
      if (n > 0) out.add('${gm[1]}：$n 次');
    }
    return out;
  }

  /// 不用 AI 的週報（規則寫的），AI 連不上時也看得到
  String ruleReport() => "${facts().join('、')}。\n\n陪伴小建議\n$tip";

  Future<void> askAi() async {
    setState(() => asking = true);
    final r = await AiHelper.weeklyReport(facts().join('\n'));
    if (!mounted) return;
    setState(() {
      asking = false;
      aiText = r;
    });
  }

  String _ago(int? d) => d == null ? '沒玩過' : (d == 0 ? '今天' : '$d 天前');

  void close() {
    widget.game.overlays.remove(widget.personalOnly ? 'MyRecords' : 'FamilyPage');
    widget.game.overlays.add('HubMenu');
  }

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
            avatarImage(HubStore.profileFace ?? 'lib/assets/images/avatar_2.png', height: 60),
            const SizedBox(width: 8),
            Expanded(child: Text(widget.personalOnly ? '我的紀錄' : '${HubStore.profileName}（編號 ${HubStore.profileId}）', maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(g, 26, w: FontWeight.w800, serif: true))),
            const SizedBox(width: 12),
            // 報告 v25：移除家人模式後，使用者本人在「我的紀錄」頁調整設定、匯出研究資料
            if (widget.personalOnly) ...[
              BigBtn(g, showSettings ? '看紀錄' : '設定', width: 130, height: 60, size: 26, onTap: () => setState(() => showSettings = !showSettings)),
              const SizedBox(width: 12),
            ],
            BigBtn(g, '回首頁', width: 160, height: 60, size: 26, onTap: close),
          ]),
        ),
        if (!widget.personalOnly) Positioned(
          left: 24,
          top: 86,
          child: Row(children: [
          tabBtn('家人近況', 0),
            const SizedBox(width: 12),
            tabBtn('週報', 1),
            const SizedBox(width: 12),
            tabBtn('設定與管理', 2),
          const SizedBox(width: 12),
          tabBtn('據點紀錄', 3),
          ]),
        ),
        Positioned(left: 24, right: 24, top: widget.personalOnly ? 92 : 158, bottom: 18,
          child: widget.personalOnly ? (showSettings ? manage(context) : records(context)) : [records, report, manage, centerSummary][tab](context)),
      ]),
    );
  }

  void shareWeekly() {
    final plays = recent;
    canvasDialog(context, WeeklyShare(
      widget.game, HubStore.dailyCounts(7).where((n) => n > 0).length,
      [for (final game in _games) plays.where((p) => p['game'] == game.first).length],
      [for (final game in _games) game.last],
    ));
  }

  Widget centerSummary(BuildContext context) {
    final g = widget.game;
    final plays = recent.reversed.toList();
    return Panel(child: ListView(children: [
      Row(children: [
        Expanded(child: Text('近 7 天・僅此裝置的個人紀錄', style: ts(g, 24, w: FontWeight.w800))),
        BigBtn(g, '分享摘要', width: 190, height: 60, size: 24, onTap: shareWeekly),
      ]),
      Text(facts().join('　'), style: ts(g, 23)),
      if (plays.isEmpty) Text('近七天沒有完成紀錄。', style: ts(g, 24)),
      for (final p in plays)
        ListTile(
          title: Text(MemoryStore.names[p['game']] ?? '活動', style: ts(g, 24)),
          subtitle: Text(practiceSummary(p), style: ts(g, 20)),
          trailing: Text(stamp(p), style: ts(g, 20)),
        ),
    ]));
  }

  String stamp(Map<String, dynamic> row) {
    final t = DateTime.tryParse(row['time'].toString())?.toLocal();
    if (t == null) return '日期不詳';
    String two(int n) => n.toString().padLeft(2, '0');
    return '${t.month}/${t.day} ${two(t.hour)}:${two(t.minute)}';
  }

  Widget records(BuildContext context) {
    final sessions = recent.reversed.toList();
    final g = widget.game;
    final days14 = HubStore.dailyCounts(14);
    final maxC = days14.fold<int>(1, (a, b) => b > a ? b : a);
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SizedBox(
        width: 440,
        child: ListView(padding: EdgeInsets.zero, children: [
          Panel(
            padding: const EdgeInsets.fromLTRB(18, 10, 18, 12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              // 先用一句話說重點，圖只是輔助（長者和家屬不一定看得懂圖：Reading Turchioe 2020）
              Text('本週 ${days14.sublist(7).fold<int>(0,(a,b)=>a+b)} 次・上週 ${days14.sublist(0,7).fold<int>(0,(a,b)=>a+b)} 次', style: ts(g, 34, w: FontWeight.w900, color: C.accent)),
              Text('最近 14 天 ${days14.where((c) => c > 0).length} 天有訓練・累計 ${HubStore.stamps.length} 天有紀錄', style: ts(g, 20, w: FontWeight.w700)),
              Text(days14.sublist(7).fold<int>(0,(a,b)=>a+b) >= days14.sublist(0,7).fold<int>(0,(a,b)=>a+b) ? '教練一句話：本週節奏穩住或進步，下一輪可以挑戰進階難度。' : '教練一句話：本週次數少一點，先恢復固定節奏再加難度。', style: ts(g, 20)),
              const SizedBox(height: 10),
              Text('能力指標（紅黃綠）', style: ts(g, 24, w: FontWeight.w900)),
              Wrap(spacing: 12, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                Row(mainAxisSize: MainAxisSize.min, children: [
                  Container(width: 16, height: 16, decoration: const BoxDecoration(color: Color(0xFFD94A3B), shape: BoxShape.circle)),
                  Text(' 紅＝還沒練／要加強', style: ts(g, 17, w: FontWeight.w700)),
                ]),
                Row(mainAxisSize: MainAxisSize.min, children: [
                  Container(width: 16, height: 16, decoration: const BoxDecoration(color: C.gold, shape: BoxShape.circle)),
                  Text(' 黃＝穩定', style: ts(g, 17, w: FontWeight.w700)),
                ]),
                Row(mainAxisSize: MainAxisSize.min, children: [
                  Container(width: 16, height: 16, decoration: const BoxDecoration(color: C.good, shape: BoxShape.circle)),
                  Text(' 綠＝進步', style: ts(g, 17, w: FontWeight.w700)),
                ]),
              ]),
              for (final gm in _games) ...[
                const SizedBox(height: 6),
                Row(children: [
                  SizedBox(width: 130, child: Text(gm[1], style: ts(g, 19, w: FontWeight.w700))),
                  Expanded(child: Container(height: 18, decoration: BoxDecoration(color: HubStore.plays(gm[0]).isEmpty ? const Color(0xFFD94A3B) : HubStore.trend(gm[0]) > 0 ? C.good : HubStore.trend(gm[0]) < 0 ? const Color(0xFFD94A3B) : C.gold, borderRadius: BorderRadius.circular(9)))),
                  const SizedBox(width: 8),
                  SizedBox(width: 86, child: Text(HubStore.plays(gm[0]).isEmpty ? '還沒練' : HubStore.trend(gm[0]) > 0 ? '進步' : HubStore.trend(gm[0]) < 0 ? '要加強' : '穩定', style: ts(g, 18, w: FontWeight.w800))),
                ]),
              ],
              const SizedBox(height: 12),
              Text('每天完成幾次練習', style: ts(g, 18, color: C.muted)),
              const SizedBox(height: 8),
              SizedBox(
                height: 112,
                child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  for (int i = 0; i < 14; i++)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 3),
                        child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                          if (days14[i] > 0) Text('${days14[i]}', style: ts(g, 14, color: C.muted)),
                          Container(height: days14[i] == 0 ? 3 : 80 * days14[i] / maxC, decoration: BoxDecoration(color: i == 13 ? C.accent : C.good, borderRadius: BorderRadius.circular(4))),
                        ]),
                      ),
                    ),
                ]),
              ),
                    Row(children: [Text('13 天前', style: ts(g, 17)), const Spacer(), Text('今天', style: ts(g, 17))]),
            ]),
          ),
          const SizedBox(height: 12),
          Panel(
            padding: const EdgeInsets.fromLTRB(18, 10, 18, 10),
            child: SizedBox(
              width: double.infinity,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(widget.personalOnly ? '練習提醒' : '陪伴小建議', style: ts(g, 24, w: FontWeight.w800)),
                    Text(widget.personalOnly ? '這是您在此裝置上的活動紀錄，不代表健康或復健成效。' : tip, style: ts(g, 22)),
              ]),
            ),
          ),
        ]),
      ),
      const SizedBox(width: 16),
      Expanded(
        child: Panel(
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 10),
          child: ListView(padding: EdgeInsets.zero, children: [
            Text('近 7 天・共 ${sessions.length} 次', style: ts(g, 24, w: FontWeight.w800)),
            if (sessions.isEmpty) Text('完成練習後，這裡會顯示結果。', style: ts(g, 20)),
            for (final row in sessions.take(3)) ...[
              const SizedBox(height: 10),
              Row(children: [
                Expanded(child: Text(MemoryStore.names[row['game']] ?? '活動', style: ts(g, 22, w: FontWeight.w700))),
                Text(stamp(row), style: ts(g, 19, color: C.muted)),
              ]),
              Text(practiceSummary(row), style: ts(g, 20)),
            ],
            const Divider(height: 24),
            Row(children: [
              Expanded(flex: 4, child: Text('全部遊戲', style: ts(g, 18, color: C.muted))),
              Expanded(flex: 2, child: Text('累計', style: ts(g, 18, color: C.muted))),
              Expanded(flex: 3, child: Text('最近', style: ts(g, 18, color: C.muted))),
            ]),
            for (final gm in _games)
              Padding(
                padding: const EdgeInsets.only(top: 9),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Expanded(flex: 4, child: Text(gm[1], style: ts(g, 22, w: FontWeight.w700))),
                    Expanded(flex: 2, child: Text('${HubStore.plays(gm[0]).length}', style: ts(g, 22))),
                    Expanded(flex: 3, child: Text(_ago(HubStore.daysSince(gm[0])), style: ts(g, 22))),
                  ]),
                  const SizedBox(height: 4),
                  Container(height: 12, decoration: BoxDecoration(color: HubStore.plays(gm[0]).isEmpty ? const Color(0xFFD94A3B) : HubStore.trend(gm[0]) > 0 ? C.good : HubStore.trend(gm[0]) < 0 ? const Color(0xFFD94A3B) : C.gold, borderRadius: BorderRadius.circular(6))),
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
          BigBtn(g, '分享摘要', width: 166, height: 56, size: 22, onTap: shareWeekly),
          if (AiHelper.key.isNotEmpty)
          BigBtn(g, asking ? 'AI 寫作中…' : '請 AI 寫得更口語', width: 250, height: 56, size: 22, onTap: AiHelper.key.isEmpty || asking ? null : askAi),
        ]),
        const SizedBox(height: 10),
        Expanded(child: SingleChildScrollView(child: Text(aiText ?? ruleReport(), style: ts(g, 26).copyWith(height: 1.6)))),
          Text(AiHelper.key.isEmpty ? '由這台裝置的活動紀錄整理，無須連網。' : 'AI 僅使用活動次數和天數。', style: ts(g, 19, color: C.muted)),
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
    // 內容比可用高度高時（大字體／AI 按鈕出現）整頁捲動，底部按鈕不會被切掉
    final personal = widget.personalOnly;
    return SingleChildScrollView(
      child: Row(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (!personal) ...[
        Expanded(child: ManageElders(g: g, onChanged: () => setState(() {}))),
        const SizedBox(width: 16),
      ],
      SizedBox(
        width: personal ? 560 : 430,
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
            const SizedBox(height: 10),
            Text('陪練角色', style: ts(g, 24, w: FontWeight.w700)),
            const SizedBox(height: 6),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final (id, label) in [('boy','孫子'),('girl','孫女'),('son','兒子'),('daughter','女兒')])
                BigBtn(g, label, primary: HubStore.companion == id, width: 88, height: 54, size: 22, onTap: () {
                  setState(() => HubStore.companion = id);
                  HubStore.save();
                  Feel.say(g, '您好！我是$label，今天我來陪您一起練習喔！');
                }),
            ]),
            const SizedBox(height: 4),
            Text('孫子／孫女保留語音；兒子／女兒的陪練台詞先顯示字幕。', style: ts(g, 16, color: C.muted)),
            const SizedBox(height: 10),
            Row(children: [
              if (AiHelper.teamMode) ...[
                BigBtn(g, 'AI 金鑰', width: 185, height: 60, size: 22, onTap: () => canvasDialog(context, _KeyDialog(g: g)).then((_) => setState(() {}))),
                const SizedBox(width: 12),
              ],
              BigBtn(g, '匯出研究資料', width: 185, height: 60, size: 22, onTap: () => canvasDialog(context, _DataDialog(g: g))),
            ]),
            // 以下三項是家人模式的功能，使用者本人的設定頁不顯示（報告 v25：正式版移除家人模式）
            if (!personal) ...[
            const SizedBox(height: 12),
            BigBtn(g, '回憶故事的照片', width: 382, height: 60, size: 22, onTap: () => canvasDialog(context, _MemoryPhotosDialog(g: g))),
            const SizedBox(height: 12),
            BigBtn(g, '播放家人影片（本機）', width: 382, height: 60, size: 22, onTap: () => canvasDialog(context, const LocalVideoPlayer())),
            const SizedBox(height: 12),
            // 長者在懷舊拼圖按「我想說給家人聽」錄的話
            BigBtn(g, '長輩說給您聽的話', width: 382, height: 60, size: 22, onTap: () => canvasDialog(context, _ToldDialog(g: g))),
            ],
          ]),
        ),
      ),
      ]),
    );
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
                  avatarImage(p['face'] ?? 'lib/assets/images/avatar_2.png', height: 50),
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

/// 匯出研究資料：先說明內容、經使用者同意後才顯示與複製（報告表 10「經使用者同意後匯出」）
class _DataDialog extends StatefulWidget {
  final MyStoreGame g;
  const _DataDialog({required this.g});
  @override
  State<_DataDialog> createState() => _DataDialogState();
}

class _DataDialogState extends State<_DataDialog> {
  bool agreed = false;

  Widget consent(BuildContext context) {
    final g = widget.g;
    return SizedBox(
      width: 760,
      child: Panel(
        padding: const EdgeInsets.all(24),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text('匯出研究資料前，請先確認', style: ts(g, 28, w: FontWeight.w900)),
          const SizedBox(height: 12),
          Text('會匯出的內容：這台裝置上的練習日期、各遊戲的成績、難度變化與使用次數（以編號 ${HubStore.profileId} 表示）。\n'
              '不會匯出：照片、錄音與 AI 金鑰。\n'
              '匯出的資料只用於本專題的研究分析；不同意也可以照常使用所有功能。',
              style: ts(g, 23).copyWith(height: 1.5)),
          const SizedBox(height: 18),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            BigBtn(g, '我同意，匯出', primary: true, width: 240, height: 62, size: 24, onTap: () {
              HubStore.log.add({'time': DateTime.now().toIso8601String(), 'game': 'research_consent', 'agreed': true});
              HubStore.save();
              setState(() => agreed = true);
            }),
            const SizedBox(width: 16),
            BigBtn(g, '不同意', width: 180, height: 62, size: 24, onTap: () => Navigator.pop(context)),
          ]),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!agreed) return consent(context);
    final g = widget.g;
    final checks = HubStore.plays('puzzle').where((e) => e['byDwell'] == true && e['demo'] != true && e['special'] != null);
    final (back, total) = MemoryStore.nextDayReturn();
    final data = const JsonEncoder.withIndent('  ').convert({
      'id': HubStore.profileId, 'stamps': HubStore.stamps, 'level': HubStore.level,
      'special': checks.where((e) => e['special'] == true).length, 'checks': checks.length,
      'views': MemoryStore.views().length, 'completed': MemoryStore.views().where((e) => e['done'] == true).length,
      'nextDayReturns': back, 'eligibleDays': total, 'log': HubStore.log,
    });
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
    if (mounted) setState(() => note = '錄好了！回憶故事播到這張照片時會放出來');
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
          Text('回憶故事的照片（$n／${MemoryStore.maxPhotos} 張）', style: ts(g, 26, w: FontWeight.w900)),
          Text('長者每天練習完，會看到 3 張照片做成的回憶故事。每天換一組。\n沒有加照片的話，會用懷舊拼圖的照片或示範照片。', textAlign: TextAlign.center, style: ts(g, 18, color: C.muted)),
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
          Text(note ?? '每張照片可以錄一段話（30 秒內），例如「媽，這是我們在巷口拍的」。回憶故事播到那張照片時，會放家人的聲音。',
              textAlign: TextAlign.center, style: ts(g, 17, w: FontWeight.w700, color: note == null ? C.text : C.accent)),
          const SizedBox(height: 8),
          Text(
              AiHelper.key.isEmpty
                  ? '目前使用本機旁白，照片不會傳給 AI。'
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
                if (AiHelper.key.isNotEmpty)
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
