// 【負責人：張芷瑜】
// 新增：首頁（四大模組）、成果頁、孫子的信、回憶短片的入口
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:mystore/main_game.dart';
import 'package:mystore/core/hub_store.dart';
import 'package:mystore/core/ui.dart';
import 'package:mystore/core/avatar_images.dart';
import 'package:mystore/home/recommend.dart';
import 'package:mystore/core/feel.dart';
import 'package:mystore/core/ai.dart';
import 'package:mystore/home/memory_short.dart';
import 'package:mystore/games/happy_grid/game_mole.dart';

void goHub(MyStoreGame g) {
  g.overlays.clear();
  g.overlays.add('HubMenu');
}

void openGame(MyStoreGame g, String id) {
  g.overlays.clear();
  g.overlays.add(id);
}

const gameTitles = {'FindGameEat': '柑仔店找食材', 'GameNumber': '數字記憶', 'GameMole': '記憶打地鼠', 'GameTea': '泡茶', 'GamePuzzle': '懷舊拼圖', 'GameBreath': '三球呼吸', 'GameBalloon': '吹氣熱氣球'};
const gameBenefits = {
  'FindGameEat': '練記憶・買菜不忘東忘西',
  'GameNumber': '練專注・記電話密碼更輕鬆',
  'GameMole': '練反應・開車過馬路更靈敏',
  'GameTea': '練手穩・端湯倒茶不手抖',
  'GamePuzzle': '練認知・看老照片聊從前',
  'GameBreath': '練肺活量・走路爬樓梯不喘',
  'GameBalloon': '練吐氣・維持呼吸順暢有力',
};

class HubMenu extends StatefulWidget {
  final MyStoreGame game;
  const HubMenu({super.key, required this.game});
  @override
  State<HubMenu> createState() => _HubMenuState();
}

class _HubMenuState extends State<HubMenu> {
  bool loaded = false;
  static String? _greeted;
  List<PlanItem> plan = [];

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    final g = widget.game;
    if (HubStore.profileId == null) {
      await HubStore.loadProfiles();
      final id = await HubStore.currentId();
      if (HubStore.profiles.length > 1 || id == null || !HubStore.profiles.any((p) => p['id'] == id)) {
        // 還沒選人：到登入頁（選人或第一次設定）
        g.overlays.clear();
        g.overlays.add('LoginPage');
        return;
      }
      await HubStore.use(id);
    }
    await g.loadProgress(HubStore.profileId!);
    if (!mounted) return;
    await MemoryStore.load();
    // 背景先請 AI 寫好今天回憶短片的旁白（有金鑰才會做；長者看短片時不用等）
    AiHelper.load().then((_) {
      if (mounted) MemoryStore.prepare();
    });
    if (!mounted) return;
    setState(() {
      plan = Recommend.todayPlan();
      loaded = true;
    });
    if (!HubStore.tutorialSeen) {
      // 第一次進首頁：孫子帶著看一遍怎麼用
      _greeted = HubStore.profileId;
      showTutorial();
    } else if (_greeted != HubStore.profileId) {
      _greeted = HubStore.profileId;
      _invite();
    }
  }

  // ===== 互動式教學：孫子一步一步指給長者看；看完後按「怎麼用？」可以再看 =====
  // 只教四件最重要的事（越短越願意看完）；亮起來的框跟著真的按鈕走，首頁改版也不會跑掉
  int? tut; // 目前第幾步；null＝沒有在教學
  bool showCoach = false;
  bool coachLoading = false;
  String coachReply = '';
  String? coachSuggestedId;
  final TextEditingController _coachCtrl = TextEditingController();
  final TextEditingController _keyCtrl = TextEditingController();
  bool showKeyBox = false;
  final _stackKey = GlobalKey();
  final _kStart = GlobalKey();
  final _kPick = GlobalKey();
  final _kHelp = GlobalKey();
  final _kRecords = GlobalKey();

  Rect _rectOf(GlobalKey k, Rect fallback) {
    final box = k.currentContext?.findRenderObject() as RenderBox?;
    final st = _stackKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || st == null || !box.hasSize || !st.hasSize) return fallback;
    final o = box.localToGlobal(Offset.zero, ancestor: st);
    return (o & box.size).inflate(8);
  }

  List<(Rect, String)> get _steps {
    final n = HubStore.profileName ?? '';
    return [
      (_rectOf(_kStart, const Rect.fromLTWH(36, 498, 576, 100)), '$n好！按深色的大按鈕，我陪您玩一個活動。'),
      (_rectOf(_kPick, const Rect.fromLTWH(636, 104, 348, 116)), '想玩別的，按這裡自己選。'),
      (_rectOf(_kRecords, const Rect.fromLTWH(738, 10, 140, 78)), '想看看自己練了幾次，按「我的紀錄」。'),
      (_rectOf(_kHelp, const Rect.fromLTWH(598, 10, 136, 78)), '忘記了就按「怎麼用？」，我再說一次給您聽。'),
    ];
  }

  void showTutorial() {
    setState(() => tut = 0);
    // 第一次畫面還沒排好時先用預設位置，下一格再對準真的按鈕
    WidgetsBinding.instance.addPostFrameCallback((_) => mounted ? setState(() {}) : null);
    Feel.say(widget.game, _steps[0].$2);
  }

  void nextTut() {
    final i = (tut ?? 0) + 1;
    if (i >= _steps.length) {
      setState(() => tut = null);
      HubStore.tutorialSeen = true;
      HubStore.save();
      _invite();
      return;
    }
    setState(() => tut = i);
    Feel.say(widget.game, _steps[i].$2);
  }

  Widget tutorialLayer() {
    final g = widget.game;
    final (r, text) = _steps[tut!];
    // 對話框放在亮起來的地方的上面或下面，避免擋住
    final below = r.center.dy < 312;
    final boxTop = below ? (r.bottom + 14).clamp(0.0, 625.0 - 170) : (r.top - 184).clamp(0.0, 625.0 - 170);
    return Positioned.fill(
      child: GestureDetector(
        onTap: nextTut,
        child: Stack(children: [
          Positioned.fill(child: CustomPaint(painter: _HolePainter(r))),
          Positioned(
            left: 110,
            width: 780,
            top: boxTop.toDouble(),
            child: Panel(
              padding: const EdgeInsets.fromLTRB(14, 8, 16, 10),
              child: Row(children: [
                avatarImage(HubStore.companionAsset(1), height: 120),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                    Text(text, style: ts(g, 27, w: FontWeight.w800)),
                    const SizedBox(height: 8),
                    Row(children: [
                      Text('${tut! + 1}／${_steps.length}', style: ts(g, 20, color: C.muted)),
                      const Spacer(),
                      if (tut! < _steps.length - 1)
                        TextButton(
                          onPressed: () {
                            setState(() => tut = _steps.length - 1);
                            nextTut();
                          },
                          child: Text('跳過', style: ts(g, 20, color: C.muted)),
                        ),
                      const SizedBox(width: 8),
                      BigBtn(g, tut! == _steps.length - 1 ? '我會了' : '下一步', primary: true, width: 180, height: 60, size: 26, onTap: nextTut),
                    ]),
                  ]),
                ),
              ]),
            ),
          ),
        ]),
      ),
    );
  }

  @override
  void dispose() {
    _coachCtrl.dispose();
    _keyCtrl.dispose();
    super.dispose();
  }

  String _coachFacts() {
    final name = HubStore.profileName ?? '朋友';
    final wk = HubStore.weekCount();
    final parts = <String>['稱呼：$name', '本週已練習天數：$wk 天'];
    for (final e in Recommend.gameKey.entries) {
      final days = HubStore.daysSince(e.value);
      final t = HubStore.trend(e.value);
      final title = gameTitles[e.key] ?? e.key;
      final dStr = days == null ? '還沒玩過' : (days == 0 ? '今天玩過' : '$days 天前玩過');
      final tStr = t < 0 ? '（近期略降，建議複習）' : (t > 0 ? '（持續進步中）' : '');
      parts.add('$title：$dStr$tStr');
    }
    return parts.join('\n');
  }

  void _openCoach() {
    final rec = plan.isNotEmpty ? plan.first.id : 'GameTea';
    final name = HubStore.profileName ?? '您';
    final title = gameTitles[rec] ?? '泡茶';
    final benefit = gameBenefits[rec] ?? '';
    final intro = '$name您好！我是您的 AI 陪練。看過您最近的紀錄，今天推薦先玩 3 分鐘「$title」（$benefit），點下面按鈕就可以問我任何問題！';
    setState(() {
      showCoach = true;
      showKeyBox = false;
      coachSuggestedId = rec;
      coachReply = intro;
    });
    Feel.say(widget.game, intro);
  }

  Future<void> _askCoach(String q) async {
    final msg = q.trim();
    if (msg.isEmpty || coachLoading) return;
    _coachCtrl.clear();
    setState(() {
      coachLoading = true;
      coachReply = 'AI 陪練正在為您分析紀錄…';
    });

    final g = widget.game;
    String? suggested;
    String? reply;

    if (msg.contains('累') || msg.contains('眼') || msg.contains('花')) {
      if (!g.isLargeFont || !g.isReadAloudOn) {
        g.isLargeFont = true;
        g.isReadAloudOn = true;
        g.saveProgress();
      }
      suggested = 'GameBreath';
    } else if (msg.contains('手') || msg.contains('抖') || msg.contains('茶')) {
      suggested = 'GameTea';
    } else if (msg.contains('反應') || msg.contains('地鼠') || msg.contains('開車')) {
      suggested = 'GameMole';
    } else if (msg.contains('記') || msg.contains('忘') || msg.contains('菜')) {
      suggested = 'FindGameEat';
    } else if (msg.contains('喘') || msg.contains('呼吸') || msg.contains('肺')) {
      suggested = 'GameBreath';
    } else if (plan.isNotEmpty) {
      suggested = plan.first.id;
    }

    if (AiHelper.key.isNotEmpty) {
      reply = await AiHelper.coachReply(msg, _coachFacts());
    }
    reply ??= _localCoachReply(msg, suggested);

    if (!mounted) return;
    setState(() {
      coachLoading = false;
      coachReply = reply!;
      coachSuggestedId = suggested;
    });
    Feel.say(g, reply);
  }

  String _localCoachReply(String msg, String? suggested) {
    final name = HubStore.profileName ?? '您';
    final wk = HubStore.weekCount();
    final recId = suggested ?? (plan.isNotEmpty ? plan.first.id : 'GameTea');
    final recTitle = gameTitles[recId] ?? '泡茶';
    final recBenefit = gameBenefits[recId] ?? '';

    if (msg.contains('累') || msg.contains('眼') || msg.contains('花')) {
      return '辛苦了！我已經先幫您把「字體放大」和「語音朗讀」都打開了。今天不用盯著螢幕，建議花 2 分鐘做「三球呼吸」，閉眼聽語音慢慢吐氣放鬆一下就好！';
    }
    if (msg.contains('進度') || msg.contains('紀錄') || msg.contains('這週')) {
      return wk == 0
          ? '$name這週剛起步，只要今天完成 1 關（大約 3 分鐘），就能點亮本週第一顆集點！建議先從「$recTitle」開始。'
          : '$name這週已經練習了 $wk 天，很棒喔！根據紀錄，今天接續練「$recTitle」（$recBenefit），最能均衡保養大腦和身體。';
    }
    if (msg.contains('好處') || msg.contains('幹嘛') || msg.contains('效益') || msg.contains('為什麼')) {
      return '這套練習每天只要 5 分鐘，分成三大保養：動腦（翻牌、打地鼠）幫助買菜不忘東忘西、開車反應更快；泡茶練手穩不手抖；三球呼吸維持肺活量、爬樓梯比較不喘！';
    }
    if (msg.contains('手') || msg.contains('抖') || msg.contains('茶')) {
      return '想練手穩的話，最適合玩「泡茶」！拿著手機慢慢傾斜倒茶，能訓練手腕穩定度，平常端湯倒茶更安心。';
    }
    if (msg.contains('記') || msg.contains('忘') || msg.contains('菜')) {
      return '偶爾忘東忘西很正常！推薦玩「巷口柑仔店」翻牌找食材，每天練 3 分鐘能活化短期記憶，買菜記事更順手。';
    }
    if (msg.contains('反應') || msg.contains('地鼠') || msg.contains('開車')) {
      return '推薦玩「記憶打地鼠」！同時訓練反應速度和位置記憶，持續練反應有助維持大腦靈活，過馬路、開車都更安心。';
    }
    return '根據$name最近的紀錄，今天最適合先玩 3 分鐘「$recTitle」（$recBenefit），輕鬆維持手感又不會太累！要現在開始嗎？';
  }

  void _invite() {
    Feel.say(widget.game, Recommend.greeting(HubStore.profileName ?? '') + plan.first.reason);
  }

  Widget tile(String title, Widget icon, VoidCallback onTap) {
    final g = widget.game;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 180,
        height: 128,
        decoration: BoxDecoration(
          color: C.card,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: C.border, width: 3),
          boxShadow: const [BoxShadow(color: C.border, offset: Offset(0, 5))],
        ),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          SizedBox(height: 64, child: FittedBox(child: icon)),
          const SizedBox(height: 4),
          FittedBox(fit: BoxFit.scaleDown, child: Text(title, style: ts(g, 26, w: FontWeight.w700, serif: true))),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final g = widget.game;
    if (!loaded) return const Scene(bg: 'lib/assets/images/photo_alley.jpg', veil: .65, child: SizedBox());
    final week = HubStore.weekCount();
    final d = DateTime.now();
    const wd = '一二三四五六日';
    final activity = plan.first;
    final practiced = HubStore.stamps.contains(HubStore.today());
    final thumb = MemoryStore.todayPick().first;
    // 減法版首頁（對齊 Figma 數字記憶的風格）：
    // - 背景遮罩加深到 0.65，前景卡片才清楚（Figma 規格：柔化遮罩 70%）
    // - 全畫面只有開始練習的主按鈕是深色（accent）；其他按鈕用淡色次要按鈕
    // - 遊戲小圖統一米白底、深棕字，不再一個遊戲一個顏色
    // - 右邊兩張卡：自己選遊戲；本週集點＋回憶短片（獎勵直接接在目標上，N13）
    return Scene(
      bg: 'lib/assets/images/photo_alley.jpg',
      veil: .65,
      child: Stack(key: _stackKey, children: [
        // ===== 上方：長者頭像＋問候 =====
        Positioned(
          left: 24,
          top: 12,
          width: 516,
          child: Panel(
            padding: const EdgeInsets.fromLTRB(12, 6, 18, 6),
            child: Row(children: [
              avatarImage(HubStore.profileFace ?? 'lib/assets/images/avatar_2.png', height: 72),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text('${HubStore.profileName ?? ''}，您好！', maxLines: 1, style: ts(g, 32, w: FontWeight.w800))),
                  Text('${d.month} 月 ${d.day} 日・星期${wd[d.weekday - 1]}', style: ts(g, 18, color: C.muted)),
                ]),
              ),
              BigBtn(g, '換人', quiet: true, width: 90, height: 58, size: 24, onTap: () {
                Feel.quiet();
                g.overlays.clear();
                g.overlays.add('LoginPage');
              }),
            ]),
          ),
        ),
        Positioned(
          right: 24,
          top: 18,
          child: Row(children: [
            BigBtn(g, g.isLargeFont ? '字大中' : '字大', quiet: !g.isLargeFont, width: 96, height: 62, size: 20, onTap: () {
              setState(() => g.isLargeFont = !g.isLargeFont);
              g.saveProgress();
              Feel.say(g, g.isLargeFont ? '字體已放大' : '字體已恢復標準大小');
            }),
            const SizedBox(width: 8),
            KeyedSubtree(key: _kHelp, child: BigBtn(g, '怎麼用？', width: 112, height: 62, size: 21, onTap: showTutorial)),
            const SizedBox(width: 8),
            KeyedSubtree(key: _kRecords, child: BigBtn(g, '紀錄', width: 96, height: 62, size: 21, onTap: () { Feel.quiet(); openGame(g, 'MyRecords'); })),
            const SizedBox(width: 8),
            BigBtn(g, '家人', quiet: true, width: 88, height: 62, size: 22, onTap: () { Feel.quiet(); openGame(g, 'FamilyPage'); }),
          ]),
        ),
          Positioned(
            left: 24, top: 112, width: 600,
            child: Panel(
              padding: const EdgeInsets.all(22),
              child: Column(children: [
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                    decoration: BoxDecoration(color: C.accent, borderRadius: BorderRadius.circular(16)),
                    child: Text('AI 今日陪練', style: ts(g, 18, w: FontWeight.w800, color: Colors.white)),
                  ),
                  const SizedBox(width: 10),
                  Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: Text(gameTitles[activity.id]!, style: ts(g, 34, w: FontWeight.w900, serif: true)))),
                ]),
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                  decoration: BoxDecoration(color: C.goodBg, borderRadius: BorderRadius.circular(20), border: Border.all(color: C.good, width: 1.5)),
                  child: Text(gameBenefits[activity.id] ?? '', style: ts(g, 20, w: FontWeight.w800, color: C.good)),
                ),
                const SizedBox(height: 10),
                SizedBox(height: 132, child: Row(children: [
                  SizedBox(width: 142, child: Companion(key: ValueKey(activity.id), height: 142)),
                  const SizedBox(width: 14),
                  Expanded(child: Text(activity.reason, style: ts(g, 31, w: FontWeight.w800))),
                ])),
                const SizedBox(height: 14),
                Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                  if (!Feel.companionUsesSubtitlesOnly)
                    BigBtn(g, g.isReadAloudOn ? '再聽一次' : '開啟語音', width: activity.id == 'FindGameEat' ? 124 : 144, height: 66, size: 20, onTap: () {
                    if (!g.isReadAloudOn) {
                      setState(() => g.isReadAloudOn = true);
                      g.saveProgress();
                    }
                    _invite();
                  }),
                  if (activity.id == 'FindGameEat')
                    BigBtn(g, '試翻牌', width: 108, height: 66, size: 20, onTap: _previewPair),
                  BigBtn(g, activity.id == 'FindGameEat' ? 'AI 陪練' : '問 AI 陪練', width: activity.id == 'FindGameEat' ? 124 : 168, height: 66, size: 20, onTap: _openCoach),
                  BigBtn(g, '換個活動', width: activity.id == 'FindGameEat' ? 124 : 144, height: 66, size: 20, onTap: () {
                    setState(() => plan[0] = Recommend.swap(plan, 0));
                    _invite();
                  }),
                ]),
              ]),
            ),
          ),
          Positioned(left: 44, top: 506, child: KeyedSubtree(key: _kStart,
            child: BigBtn(g, activity.id == 'FindGameEat' ? '好，一起去買菜！' : '好，一起開始！',
              primary: true, width: 560, height: 84, size: 36, onTap: _today))),
        // ===== 右邊：自己選遊戲（另一頁）、本週集點＋回憶短片 =====
        Positioned(
          left: 644,
          top: 112,
          child: GestureDetector(
            key: _kPick,
            onTap: () {
                Feel.quiet();
              g.overlays.clear();
              g.overlays.add('GamePicker');
            },
            child: Container(
              width: 332,
              height: 100,
              decoration: BoxDecoration(
                color: C.card,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: C.border, width: 3),
                boxShadow: const [BoxShadow(color: C.border, offset: Offset(0, 5))],
              ),
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(children: [
                Expanded(
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('自己選遊戲 ›', style: ts(g, 30, w: FontWeight.w900, serif: true)),
                    Text('選擇自己喜歡的活動', style: ts(g, 18, color: C.muted)),
                  ]),
                ),
              ]),
            ),
          ),
        ),
        Positioned(
          left: 644,
          top: 230,
          width: 332,
          child: Panel(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Text(week >= 3 ? '本週集點：達成！' : '本週集點', style: ts(g, 22, w: FontWeight.w800)),
                const Spacer(),
                for (int i = 0; i < 3; i++)
                  Container(
                    margin: const EdgeInsets.only(left: 8),
                    width: 42,
                    height: 42,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(shape: BoxShape.circle, color: i < week ? C.warnBg : Colors.transparent, border: Border.all(color: i < week ? C.accent : C.border.withValues(alpha: .5), width: i < week ? 4 : 2)),
                    child: i < week ? const Icon(Icons.check_rounded, color: C.accent, size: 28) : Text('${i + 1}', style: ts(g, 19, w: FontWeight.w900, color: C.muted)),
                  ),
              ]),
              const SizedBox(height: 10),
              // 回憶短片：今天練習完才能看（獎勵接在練習後面）
              GestureDetector(
                onTap: practiced ? () => g.overlays.add('MemoryShort') : () => Feel.say(g, '今天練習完一個活動，就能看回憶故事喔！'),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(18),
                  child: SizedBox(
                    height: 176,
                    width: double.infinity,
                    child: Stack(fit: StackFit.expand, children: [
                      thumb.image(),
                      Container(color: Colors.black.withValues(alpha: practiced ? .25 : .5)),
                      Center(
                        child: Container(
                          width: 70,
                          height: 70,
                          decoration: BoxDecoration(shape: BoxShape.circle, color: practiced ? C.accent : C.muted, border: Border.all(color: C.card, width: 4)),
                          child: Icon(practiced ? Icons.play_arrow_rounded : Icons.lock_rounded, color: C.card, size: 44),
                        ),
                      ),
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: 0,
                        child: Container(
                          color: Colors.black.withValues(alpha: .45),
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                          child: Text(practiced ? '今天的回憶故事 ▶' : '今天練習完，就能看回憶故事', maxLines: 1, style: ts(g, 20, w: FontWeight.w800, color: C.card)),
                        ),
                      ),
                    ]),
                  ),
                ),
              ),
            ]),
          ),
        ),
        if (showCoach)
          Positioned.fill(
            child: Container(
              color: Colors.black.withValues(alpha: .58),
              alignment: Alignment.center,
              child: Container(
                width: 920,
                height: 565,
                padding: const EdgeInsets.fromLTRB(24, 18, 24, 18),
                decoration: BoxDecoration(
                  color: C.card,
                  borderRadius: BorderRadius.circular(28),
                  border: Border.all(color: C.border, width: 4),
                  boxShadow: const [BoxShadow(color: Colors.black38, blurRadius: 24, offset: Offset(0, 8))],
                ),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Row(children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                      decoration: BoxDecoration(color: C.accent, borderRadius: BorderRadius.circular(18)),
                      child: Text('AI 陪練小幫手', style: ts(g, 24, w: FontWeight.w900, color: Colors.white)),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      AiHelper.key.isNotEmpty ? 'Gemini 即時連線中' : '智慧陪練模式（離線可用）',
                      style: ts(g, 18, w: FontWeight.w700, color: C.good),
                    ),
                    const Spacer(),
                    BigBtn(g, 'API 設定', quiet: true, width: 118, height: 48, size: 18, onTap: () {
                      _keyCtrl.text = AiHelper.key;
                      setState(() => showKeyBox = !showKeyBox);
                    }),
                    const SizedBox(width: 10),
                    BigBtn(g, '關閉', quiet: true, width: 92, height: 48, size: 20, onTap: () {
                      Feel.quiet();
                      setState(() => showCoach = false);
                    }),
                  ]),
                  if (showKeyBox) ...[
                    const SizedBox(height: 10),
                    Row(children: [
                      Expanded(
                        child: TextField(
                          controller: _keyCtrl,
                          obscureText: true,
                          style: ts(g, 18),
                          decoration: InputDecoration(
                            hintText: '貼上 Gemini API Key（現場 Demo 可啟用即時 AI 對話）',
                            filled: true,
                            fillColor: Colors.white,
                            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      BigBtn(g, '啟用', primary: true, width: 96, height: 48, size: 20, onTap: () {
                        AiHelper.setSessionKey(_keyCtrl.text);
                        setState(() => showKeyBox = false);
                      }),
                    ]),
                  ],
                  const SizedBox(height: 14),
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8F1E3),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: C.border.withValues(alpha: .4), width: 2),
                      ),
                      child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
                        SizedBox(width: 118, child: Companion(height: 118)),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: SingleChildScrollView(
                                  child: Text(coachReply, style: ts(g, 24, w: FontWeight.w700)),
                                ),
                              ),
                              const SizedBox(height: 10),
                              Row(children: [
                                BigBtn(g, '再唸一次', quiet: true, width: 132, height: 50, size: 19, onTap: () => Feel.say(g, coachReply)),
                                if (coachSuggestedId != null) ...[
                                  const SizedBox(width: 12),
                                  BigBtn(
                                    g,
                                    '馬上玩：${gameTitles[coachSuggestedId] ?? ''}',
                                    primary: true,
                                    width: 260,
                                    height: 50,
                                    size: 20,
                                    onTap: () {
                                      final id = coachSuggestedId!;
                                      setState(() => showCoach = false);
                                      if (id == 'FindGameEat') {
                                        g.overlays.clear();
                                        g.overlays.add('MainMenu');
                                      } else {
                                        openGame(g, id);
                                      }
                                    },
                                  ),
                                ],
                              ]),
                            ],
                          ),
                        ),
                      ]),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(spacing: 10, runSpacing: 8, children: [
                    for (final q in const ['今天練什麼好？', '幫我看這週進度', '我今天有點累、眼睛花', '做這些練習有什麼好處？'])
                      GestureDetector(
                        onTap: () => _askCoach(q),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: C.accent, width: 2),
                          ),
                          child: Text(q, style: ts(g, 19, w: FontWeight.w700, color: C.accent)),
                        ),
                      ),
                  ]),
                  const SizedBox(height: 12),
                  Row(children: [
                    Expanded(
                      child: TextField(
                        controller: _coachCtrl,
                        style: ts(g, 20),
                        onSubmitted: _askCoach,
                        decoration: InputDecoration(
                          hintText: '也可以直接打字問我，例如：手抖要練哪一個？',
                          filled: true,
                          fillColor: Colors.white,
                          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    BigBtn(g, coachLoading ? '思考中' : '送出', primary: true, width: 112, height: 54, size: 22, onTap: () => _askCoach(_coachCtrl.text)),
                  ]),
                ]),
              ),
            ),
          ),
        if (tut != null) tutorialLayer(),
      ]),
    );
  }

  Future<void> _previewPair() async {
    final g = widget.game;
    final flipped = <int>{};
    String prompt() => const ['點一張牌，看看是什麼。', '再點另一張牌。', '兩張都是番茄，配對成功！'][flipped.length];
    Feel.say(g, prompt());
    await canvasDialog(context, StatefulBuilder(builder: (ctx, update) {
      return Panel(child: SizedBox(width: 720, child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text('試翻牌・不計分', style: ts(g, 30, w: FontWeight.w800)),
        Text(prompt(), style: ts(g, 32, w: FontWeight.w800)),
        const SizedBox(height: 24),
        Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
          for (final i in [0, 1])
            Semantics(button: true, label: flipped.contains(i) ? '番茄' : '翻開第${i + 1}張牌',
              child: GestureDetector(onTap: () {
                if (flipped.contains(i)) return;
                update(() { flipped.add(i); });
                Feel.say(g, prompt());
              }, child: SizedBox(width: 200, height: 180,
                child: Panel(color: flipped.contains(i) ? C.goodBg : C.warnBg, child: Center(
                  child: flipped.contains(i) ? avatarImage('lib/assets/images/food_tomato.png')
                    : Text('？', style: ts(g, 70, w: FontWeight.w900)),
                )),
              )),
            ),
        ]),
        const SizedBox(height: 24),
        Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
          BigBtn(g, '回首頁', width: 250, onTap: () => Navigator.pop(ctx)),
          BigBtn(g, '去買菜', primary: true, width: 250, onTap: () {
            Navigator.pop(ctx);
            _today();
          }),
        ]),
      ])));
    }));
    Feel.quiet();
  }

  void _today() {
    final g = widget.game;
    Feel.quiet();
    HubStore.queue = [];
    if (plan.first.id == 'FindGameEat') g.generateNewOrder();
    openGame(g, plan.first.id);
  }
}

class _GridChooser extends StatelessWidget {
  final MyStoreGame g;
  const _GridChooser({required this.g});
  @override
  Widget build(BuildContext context) => SizedBox(
        width: 500,
        child: Panel(
          padding: const EdgeInsets.all(28),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text('快樂格要玩哪一個？', style: ts(g, 32, w: FontWeight.w900)),
            const SizedBox(height: 20),
            BigBtn(g, '巷口柑仔店（找食材）', primary: true, width: 440, onTap: () {
              Navigator.pop(context);
              HubStore.queue = [];
              g.overlays.clear();
              g.overlays.add('MainMenu'); // 原本的快樂格，完全沒改
            }),
            const SizedBox(height: 18),
            BigBtn(g, '數字記憶', width: 440, onTap: () {
              Navigator.pop(context);
              HubStore.queue = [];
              openGame(g, 'GameNumber');
            }),
            const SizedBox(height: 18),
            BigBtn(g, '記憶打地鼠', width: 440, onTap: () {
              Navigator.pop(context);
              HubStore.queue = [];
              openGame(g, 'GameMole');
            }),
          ]),
        ),
      );
}

class _BreathChooser extends StatelessWidget {
  final MyStoreGame g;
  const _BreathChooser({required this.g});
  @override
  Widget build(BuildContext context) => SizedBox(
        width: 500,
        child: Panel(
          padding: const EdgeInsets.all(28),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text('呼吸練習要玩哪一個？', style: ts(g, 32, w: FontWeight.w900)),
            const SizedBox(height: 20),
            BigBtn(g, '吹氣熱氣球（收集星星）', primary: true, width: 440, onTap: () {
              Navigator.pop(context);
              HubStore.queue = [];
              openGame(g, 'GameBalloon');
            }),
            const SizedBox(height: 18),
            BigBtn(g, '三球呼吸', width: 440, onTap: () {
              Navigator.pop(context);
              HubStore.queue = [];
              openGame(g, 'GameBreath');
            }),
          ]),
        ),
      );
}


// ===== 成果頁：只跟自己比 =====
class ResultData {
  static String title = '';
  static List<List<String>> stats = [];
  static String compare = '';
  static bool newLetter = false;
  /// 能力估計條：[標籤, 0–1 比例, 說明]，目前打地鼠用（反應/記憶分開估計）。
  static List<List<dynamic>> bars = [];
  /// 量表要指到哪裡：first（第一次）、same（跟上次差不多）、better（比上次好）
  static String level = 'first';
}

/// 從各遊戲的比較句子判斷量表位置，不用改各組員的遊戲檔。
/// 規則：沒有上次紀錄 → first；句子有「比上次」（例如「比上次快了 12 秒」）→ better；其他 → same。
/// 刻意沒有「變差」：只跟自己比、不讓長者覺得被扣分（N15 量表＋避免挫折）。
String resultLevel(Map<String, dynamic>? prev, String compare) {
  if (prev == null) return 'first';
  return compare.contains('比上次') ? 'better' : 'same';
}

void showResult(MyStoreGame g, String game, String title, List<List<String>> stats, Map<String, dynamic> save, String Function(Map<String, dynamic>? prev) compare, {List<List<dynamic>> bars = const []}) {
  final prev = HubStore.last[game];
  ResultData.title = title;
  ResultData.stats = stats;
  ResultData.bars = bars;
  ResultData.compare = compare(prev);
  ResultData.level = (save['mode'] == 'reaction_memory_v2' || save['mode'] == 'puzzle_3_levels_v1' || save['mode'] == 'puzzle_preview_v1')
      ? 'recorded' : resultLevel(prev, ResultData.compare);
  ResultData.newLetter = HubStore.finish(game, save);
  // 背景請 AI 寫今天回憶短片的開場白和旁白；長者按「看回憶短片」時通常已經好了，沒好就用規則寫的句子
  MemoryStore.prepareToday();
  g.overlays.clear();
  g.overlays.add('HubResult');
}

String get _compareShown {
  final c = ResultData.compare;
  const head = '這是第一次的紀錄';
  if (ResultData.level == 'first' && c.startsWith(head)) {
    return c.substring(head.length).replaceFirst(RegExp(r'^[，！。、\s]+'), '');
  }
  return c;
}

/// 孫子在成果頁說的話：先講評（只跟自己比），再問要繼續還是今天先到這裡。
/// 台詞都是寫好的（不用 AI），每一句都幫長者做一個決定，而且可以不照做（Zhang et al. 2025）。
String coachLine() {
  final praise = switch (ResultData.level) {
    'first' => '第一次玩就完成了，好厲害！',
    'better' => '${ResultData.compare.replaceAll(RegExp(r'[！。]+$'), '')}，有進步喔！',
    // 打地鼠、拼圖不畫量表，但有「比上次…」的真實比較時一樣稱讚進步（去掉括號裡的設定說明）
    'recorded' => ResultData.compare.contains('比上次')
        ? '${ResultData.compare.split('（').first.replaceAll(RegExp(r'[！。]$'), '')}，有進步喔！'
        : '今天的練習完成了，很棒！',
    _ => '跟上次一樣穩，很棒！',
  };
  if (HubStore.queue.isNotEmpty) return '$praise接下來要${gameTitles[HubStore.queue.first]}，還是今天先到這裡？';
  final plays = MemoryStore.todayPlays();
  if (plays.isEmpty) return praise;
  final last = plays.last;
  final dishes = last['dishes'];
  if (last['game'] == 'store' && dishes is List && dishes.isNotEmpty) {
    return '${dishes.last}做好了！謝謝您陪我找食材。';
  }
  final name = MemoryStore.names[last['game']] ?? '活動';
  return '$name完成了！謝謝您陪我玩，想休息也可以。';
}

class HubResult extends StatefulWidget {
  final MyStoreGame game;
  const HubResult({super.key, required this.game});
  @override
  State<HubResult> createState() => _HubResultState();
}

class _HubResultState extends State<HubResult> {
  late final String line = coachLine();
  String? extra;

  Future<void> _thank() async {
    final plays = MemoryStore.todayPlays();
    if (plays.isEmpty || AiHelper.key.isEmpty) return;
    final name = MemoryStore.names[plays.last['game']];
    if (name == null) return;
    final text = await AiHelper.encouragement(name, plays.length);
    if (mounted && text != null) setState(() => extra = text);
  }

  @override
  void initState() {
    super.initState();
    Feel.say(widget.game, line);
    _thank();
  }

  @override
  Widget build(BuildContext context) {
    final g = widget.game;
    final hasNext = HubStore.queue.isNotEmpty;
    return Scene(
      // 外框留邊距、內容區捲動、底部按鈕固定在框內：按鈕永遠完整看得到、點得到
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Center(
        child: Panel(
          padding: const EdgeInsets.fromLTRB(36, 22, 36, 26),
          child: SizedBox(
            width: 760,
            height: 545,
            child: Column(children: [
              Expanded(child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text(ResultData.title, style: ts(g, 38, w: FontWeight.w900, serif: true)),
              const SizedBox(height: 6),
              // 量表（像油錶）：N15 Snyder 2022 長者最容易看懂、也最喜歡的呈現方式
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                if (ResultData.level != 'recorded') ...[
                  ResultGauge(level: ResultData.level),
                  const SizedBox(width: 26),
                ],
                Flexible(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                    // 「本次練習紀錄」和上面的標題重複，省下這一行讓下面的內容放得下
                    if (ResultData.level != 'recorded') ...[
                      Text(levelLabel[ResultData.level]!, style: ts(g, 40, w: FontWeight.w900, serif: true, color: ResultData.level == 'better' ? C.good : C.text)),
                      const SizedBox(height: 2),
                    ],
                    // 大標已經寫「第一次的紀錄」時，比較句就不再重複那幾個字
                    if (_compareShown.isNotEmpty) Text(_compareShown, style: ts(g, 26, w: FontWeight.w800, color: C.good)),
                    if (ResultData.level != 'recorded')
                      Text('指針越往右越好，只跟自己比', style: ts(g, 18, color: C.muted)),
                  ]),
                ),
              ]),
              const SizedBox(height: 10),
              // 細節數字縮小放下面，給想看的人看
              Wrap(spacing: 12, runSpacing: 8, alignment: WrapAlignment.center, children: [
                for (final s in ResultData.stats)
                  Container(
                    width: 340,
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                    decoration: BoxDecoration(color: C.wall.withValues(alpha: .6), borderRadius: BorderRadius.circular(14)),
                    // 說明＋數值太長時分兩行，數值才不會被縮到看不清楚
                    child: s[0].length + s[1].length > 15
                        ? Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(s[0], style: ts(g, 18, color: C.muted)),
                            FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(s[1], maxLines: 1, style: ts(g, 22, w: FontWeight.w900))),
                          ])
                        : Row(children: [
                            Text(s[0], style: ts(g, 20, color: C.muted)),
                            const SizedBox(width: 10),
                            Expanded(child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerRight, child: Text(s[1], maxLines: 1, style: ts(g, 24, w: FontWeight.w900)))),
                          ]),
                  ),
              ]),
              // 能力估計條（demo 展示能力辨識；是模型估計，不是量測值）
              // 兩條並排一行，結果頁才放得下，不用往下捲才看得到記憶那條
              if (ResultData.bars.isNotEmpty) ...[
                const SizedBox(height: 10),
                Row(children: [
                  for (final b in ResultData.bars) ...[
                    if (b != ResultData.bars.first) const SizedBox(width: 20),
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        Text('${b[0]}（估計）', style: ts(g, 22, w: FontWeight.w800)),
                        const SizedBox(width: 8),
                        Text('${b[2]}', style: ts(g, 22, w: FontWeight.w900, color: C.good)),
                      ]),
                      const SizedBox(height: 4),
                      Container(height: 22,
                        decoration: BoxDecoration(color: C.wall, borderRadius: BorderRadius.circular(11)),
                        child: FractionallySizedBox(alignment: Alignment.centerLeft,
                          widthFactor: (b[1] as double).clamp(0.0, 1.0).toDouble(),
                          child: Container(decoration: BoxDecoration(color: C.good, borderRadius: BorderRadius.circular(11))))),
                    ])),
                  ],
                ]),
              ],
              if (ResultData.newLetter) ...[
                const SizedBox(height: 8),
                Text('今天已蓋章，回憶故事裡有一封新信。', style: ts(g, 22, w: FontWeight.w700, color: C.accent)),
              ],
              const SizedBox(height: 8),
              // 孫子講評＋問下一步
              Row(children: [
                const Companion(height: 80, cue: 'cheer'),
                const SizedBox(width: 10),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                    decoration: BoxDecoration(color: C.warnBg, borderRadius: BorderRadius.circular(20), border: Border.all(color: C.accent.withValues(alpha: .5), width: 2)),
                    child: Text(extra == null ? line : 'AI：$extra', style: ts(g, 23, w: FontWeight.w800)),
                  ),
                ),
              ]),
              ]))),
              const SizedBox(height: 14),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                BigBtn(g, '回首頁', primary: true, width: 230, size: 28, onTap: () {
                  Feel.quiet();
                  HubStore.queue = [];
                  goHub(g);
                }),
                const SizedBox(width: 14),
                BigBtn(g, hasNext ? '下一個活動' : '再選一個活動', width: 220, size: 27, onTap: () {
                  Feel.quiet();
                  openGame(g, hasNext ? HubStore.queue.removeAt(0) : 'GamePicker');
                }),
                const SizedBox(width: 14),
                BigBtn(g, '看回憶故事', width: 240, size: 27, onTap: () {
                  Feel.quiet();
                  HubStore.queue = [];
                  // 先回首頁再疊上短片；短片載入中會顯示「準備中」畫面，按下去立刻有反應
                  goHub(g);
                  g.overlays.add('MemoryShort');
                }),
              ]),
            ]),
          ),
        ),
        ),
      ),
    );
  }
}

const levelLabel = {'first': '第一次的紀錄', 'same': '跟上次差不多', 'better': '比上次好一點', 'recorded': '本次練習紀錄'};

/// 半圓量表：左淡、中金、右綠，指針從左邊慢慢轉到今天的位置
class ResultGauge extends StatelessWidget {
  final String level;
  const ResultGauge({super.key, required this.level});
  @override
  Widget build(BuildContext context) {
    final target = level == 'better' ? .82 : .5;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: target),
      duration: const Duration(milliseconds: 1400),
      curve: Curves.easeOutBack,
      builder: (_, v, _) => CustomPaint(size: const Size(220, 124), painter: _GaugePainter(v.clamp(0, 1))),
    );
  }
}

class _GaugePainter extends CustomPainter {
  final double v;
  _GaugePainter(this.v);
  @override
  void paint(Canvas c, Size s) {
    final center = Offset(s.width / 2, s.height - 14);
    final r = s.width / 2 - 18;
    final rect = Rect.fromCircle(center: center, radius: r);
    const seg = [Color(0xFFEBDAB6), C.gold, C.good];
    for (var i = 0; i < 3; i++) {
      c.drawArc(rect, math.pi + i * math.pi / 3, math.pi / 3, false, Paint()
        ..color = seg[i]
        ..style = PaintingStyle.stroke
        ..strokeWidth = 26);
    }
    final a = math.pi + v * math.pi;
    final tip = center + Offset(math.cos(a), math.sin(a)) * (r - 6);
    c.drawLine(center, tip, Paint()
      ..color = C.text
      ..strokeWidth = 8
      ..strokeCap = StrokeCap.round);
    c.drawCircle(center, 14, Paint()..color = C.text);
  }

  @override
  bool shouldRepaint(covariant _GaugePainter o) => o.v != v;
}

// ===== 孫子的信（下集分享） =====
class Letters extends StatefulWidget {
  final MyStoreGame game;
  const Letters({super.key, required this.game});
  @override
  State<Letters> createState() => _LettersState();
}

class _LettersState extends State<Letters> {
  late int i = (HubStore.lettersUnlocked - 1).clamp(0, HubStore.letters.length - 1);
  @override
  Widget build(BuildContext context) {
    final g = widget.game;
    final n = HubStore.lettersUnlocked;
    final close = () => g.overlays.remove('Letters');
    return Container(
      color: Colors.black.withValues(alpha: .35),
      child: Scene(
        bg: null,
        veil: 0,
        child: Center(
          child: Panel(
            color: const Color(0xFFFFF8E8),
            padding: const EdgeInsets.all(30),
            child: SizedBox(
              width: 780,
              height: 470,
              child: n == 0
                  ? Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                      avatarImage(HubStore.companionAsset(1), height: 170),
                      Text('還沒有信喔', style: ts(g, 40, w: FontWeight.w900, serif: true)),
                      Text('今天練習完一個遊戲，孫子就會寄第 1 封信來。', style: ts(g, 26)),
                      const SizedBox(height: 22),
                      BigBtn(g, '好', primary: true, width: 200, onTap: close),
                    ])
                  : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(HubStore.letters[i][0], style: ts(g, 36, w: FontWeight.w900, serif: true)),
                      const SizedBox(height: 14),
                      Expanded(
                        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          avatarImage(HubStore.letters[i][2], height: 220),
                          const SizedBox(width: 22),
                          Expanded(child: Text(HubStore.letters[i][1], style: ts(g, 30, w: FontWeight.w500).copyWith(height: 1.6))),
                        ]),
                      ),
                      Text(i + 1 < n ? '' : (n < HubStore.letters.length ? '下一集要明天練習後才會寄來喔～' : '全部的信都收到了！'), style: ts(g, 22, color: C.accent, w: FontWeight.w700)),
                      const SizedBox(height: 12),
                      Row(children: [
                        BigBtn(g, '‹ 上一封', width: 190, height: 66, size: 26, onTap: i > 0 ? () => setState(() => i--) : null),
                        const SizedBox(width: 14),
                        BigBtn(g, '下一封 ›', width: 190, height: 66, size: 26, onTap: i + 1 < n ? () => setState(() => i++) : null),
                        const Spacer(),
                        BigBtn(g, '回首頁', primary: true, width: 190, height: 66, size: 26, onTap: close),
                      ]),
                    ]),
            ),
          ),
        ),
      ),
    );
  }
}


/// 教學時把整個畫面變暗，只留要介紹的地方亮著
class _HolePainter extends CustomPainter {
  final Rect hole;
  _HolePainter(this.hole);
  @override
  void paint(Canvas c, Size s) {
    final r = RRect.fromRectAndRadius(hole.inflate(6), const Radius.circular(22));
    final p = Path.combine(PathOperation.difference, Path()..addRect(Offset.zero & s), Path()..addRRect(r));
    c.drawPath(p, Paint()..color = Colors.black.withValues(alpha: .6));
    c.drawRRect(r, Paint()
      ..color = C.gold
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6);
  }

  @override
  bool shouldRepaint(covariant _HolePainter o) => o.hole != hole;
}

/// 自己選遊戲（另一頁）：7 個遊戲直接獨立呈現，點一下就進去，不做二層分類（N8 減少選單深度）
class GamePicker extends StatelessWidget {
  final MyStoreGame game;
  const GamePicker({super.key, required this.game});

  Widget card(BuildContext context, String title, String sub, Widget icon, VoidCallback onTap, {double width = 216}) {
    final g = game;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: width,
        height: 222,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
        decoration: BoxDecoration(
          color: C.card,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: C.border, width: 3),
          boxShadow: const [BoxShadow(color: C.border, offset: Offset(0, 5))],
        ),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          SizedBox(height: 100, child: FittedBox(child: icon)),
          const SizedBox(height: 8),
          FittedBox(fit: BoxFit.scaleDown, child: Text(title, style: ts(g, 28, w: FontWeight.w900, serif: true))),
          FittedBox(fit: BoxFit.scaleDown, child: Text(sub, maxLines: 1, style: ts(g, 18, w: FontWeight.w700, color: C.accent))),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final g = game;
    void start(String id) {
      HubStore.queue = [];
      openGame(g, id);
    }

    return Scene(
      bg: 'lib/assets/images/photo_alley.jpg',
      veil: .65,
      child: Stack(children: [
        TopBar(g, '自己選遊戲', sub: '點一下就直接玩', onHome: () => goHub(g)),
        Positioned(
          left: 0,
          right: 0,
          top: 112,
          child: Column(children: [
            // 上排四個動腦、下排動手和呼吸
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              card(context, '巷口柑仔店', gameBenefits['FindGameEat']!, avatarImage('lib/assets/images/food_tomato.png'), () {
                HubStore.queue = [];
                g.overlays.clear();
                g.overlays.add('MainMenu');
              }),
              const SizedBox(width: 18),
              card(context, '數字記憶', gameBenefits['GameNumber']!, avatarImage('lib/assets/images/icon_number.png', width: 150, height: 110), () => start('GameNumber')),
              const SizedBox(width: 18),
              card(context, '記憶打地鼠', gameBenefits['GameMole']!, const _MoleIcon(), () => start('GameMole')),
              const SizedBox(width: 18),
              card(context, '懷舊拼圖', gameBenefits['GamePuzzle']!, ClipRRect(borderRadius: BorderRadius.circular(12), child: avatarImage('lib/assets/images/photo_home.jpg', width: 150, height: 100, fit: BoxFit.cover)), () => start('GamePuzzle')),
            ]),
            const SizedBox(height: 22),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              card(context, '泡茶', gameBenefits['GameTea']!, avatarImage('lib/assets/images/icon_table.png'), () => start('GameTea'), width: 280),
              const SizedBox(width: 22),
              card(context, '三球呼吸', gameBenefits['GameBreath']!, avatarImage('lib/assets/images/icon_breath.png', width: 150, height: 110), () => start('GameBreath'), width: 280),
              const SizedBox(width: 22),
              card(context, '吹氣熱氣球', gameBenefits['GameBalloon']!, avatarImage('lib/assets/images/icon_balloon.png', width: 150, height: 110), () => start('GameBalloon'), width: 280),
            ]),
          ]),
        ),
      ]),
    );
  }
}


/// 數字記憶的圖標：三張數字牌（跟遊戲裡的牌一樣是米白底、深棕字）

/// 打地鼠的圖標：戴紅帽的地鼠從洞裡探出頭（用遊戲裡同一隻地鼠）
class _MoleIcon extends StatelessWidget {
  const _MoleIcon();
  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 150,
      height: 112,
      child: Stack(alignment: Alignment.bottomCenter, children: [
        Positioned(bottom: 0, child: Container(width: 140, height: 30, decoration: BoxDecoration(color: const Color(0xFF5B3A24), borderRadius: BorderRadius.circular(70)))),
        Positioned(
          bottom: 10,
          child: ClipRect(child: Align(alignment: Alignment.topCenter, heightFactor: .8, child: Mole(0, size: 124))),
        ),
        Positioned(bottom: 0, child: Container(width: 140, height: 12, decoration: BoxDecoration(color: const Color(0xFF7A5236), borderRadius: const BorderRadius.vertical(bottom: Radius.circular(70))))),
      ]),
    );
  }
}


/// 熱氣球的圖標：畫的熱氣球（原本是 emoji，每台手機長得不一樣）
