// 【負責人：張芷瑜】
// 新增：首頁（四大模組）、成果頁、孫子的信
import 'package:flutter/material.dart';
import 'package:mystore/main_game.dart';
import 'package:mystore/core/hub_store.dart';
import 'package:mystore/core/ui.dart';
import 'package:mystore/home/recommend.dart';
import 'package:mystore/core/feel.dart';

void goHub(MyStoreGame g) {
  g.overlays.clear();
  g.overlays.add('HubMenu');
}

void openGame(MyStoreGame g, String id) {
  g.overlays.clear();
  g.overlays.add(id);
}

const gameTitles = {'GameNumber': '數字記憶', 'GameMole': '記憶打地鼠', 'GameTea': '泡茶', 'GamePuzzle': '懷舊拼圖', 'GameBreath': '三球呼吸', 'GameBalloon': '吹氣熱氣球'};

class HubMenu extends StatefulWidget {
  final MyStoreGame game;
  const HubMenu({super.key, required this.game});
  @override
  State<HubMenu> createState() => _HubMenuState();
}

class _HubMenuState extends State<HubMenu> {
  bool loaded = false;
  static bool _greeted = false; // 每次打開 App 只唸一次問候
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
      if (id == null || !HubStore.profiles.any((p) => p['id'] == id)) {
        // 還沒選人：到登入頁（選人或第一次設定）
        g.overlays.clear();
        g.overlays.add('LoginPage');
        return;
      }
      await HubStore.use(id);
    }
    if (!mounted) return;
    setState(() {
      plan = Recommend.todayPlan();
      loaded = true;
    });
    if (!HubStore.tutorialSeen) {
      // 第一次進首頁：孫子帶著看一遍怎麼用
      _greeted = true;
      showTutorial();
    } else if (!_greeted) {
      _greeted = true;
      Feel.say(g, Recommend.greeting(HubStore.profileName ?? ''));
    }
  }

  // ===== 互動式教學：精簡為 5 步，降低長者認知負荷（N9、N10）；看完後按「怎麼用？」可重看（N11） =====
  int? tut; // 目前第幾步；null＝沒有在教學
  List<(Rect, String)> get _steps {
    final n = HubStore.profileName ?? '';
    return [
      (const Rect.fromLTWH(24, 12, 690, 88), '$n好！我是孫子，我來教您怎麼用，很簡單喔！'),
      (const Rect.fromLTWH(24, 112, 600, 376), '這裡是今天幫您排好的練習，不想玩也可以按「換一組」。'),
      (const Rect.fromLTWH(44, 496, 560, 92), '按這個大大的「開始練習」，就會一個一個玩下去。'),
      (const Rect.fromLTWH(642, 240, 336, 360), '每天練完會集一點，我還會寄一封信給您喔！'),
      (const Rect.fromLTWH(726, 14, 132, 70), '忘記怎麼用的話，隨時按「怎麼用？」，我再說一次。'),
    ];
  }

  void showTutorial() {
    setState(() => tut = 0);
    Feel.say(widget.game, _steps[0].$2);
  }

  void nextTut() {
    final i = (tut ?? 0) + 1;
    if (i >= _steps.length) {
      setState(() => tut = null);
      HubStore.tutorialSeen = true;
      HubStore.save();
      Feel.quiet();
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
                Image.asset('lib/assets/images/boy_1.png', height: 120),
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

  static const _short = {'GameNumber': '數', 'GameMole': '鼠', 'GameTea': '茶', 'GamePuzzle': '拼', 'GameBreath': '球', 'GameBalloon': '氣'};
  static const _color = {
    'GameNumber': Color(0xFFB84E14),
    'GameMole': Color(0xFF8A5A2B),
    'GameTea': Color(0xFF3F7A4A),
    'GamePuzzle': Color(0xFF7A5BA6),
    'GameBreath': Color(0xFF3F8BD0),
    'GameBalloon': Color(0xFF3F8BD0)
  };

  Widget badge(String id, {double size = 64}) => Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: _color[id], shape: BoxShape.circle),
        child: Text(_short[id] ?? '', style: TextStyle(fontSize: size * .5, fontWeight: FontWeight.w900, color: C.card, fontFamily: 'Noto Serif TC')),
      );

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

  void _swapPlan() {
    setState(() {
      for (int i = 0; i < plan.length; i++) {
        plan[i] = Recommend.swap(plan, i);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final g = widget.game;
    if (!loaded) return const Scene(bg: 'lib/assets/images/photo_alley.jpg', veil: .65, child: SizedBox());
    final week = HubStore.weekCount();
    final d = DateTime.now();
    const wd = '一二三四五六日';
    final mins = plan.length * 10;
    // 首頁只放「今天的練習」一件主要的事；背景遮罩加深到 65% 降噪（對齊 N8、A17 與數字記憶規格）
    return Scene(
      bg: 'lib/assets/images/photo_alley.jpg',
      veil: .65,
      child: Stack(children: [
        // ===== 上方：長者頭像＋問候 =====
        Positioned(
          left: 24,
          top: 12,
          width: 690,
          child: Panel(
            padding: const EdgeInsets.fromLTRB(12, 6, 18, 6),
            child: Row(children: [
              Image.asset(HubStore.profileFace ?? 'lib/assets/images/grandma_0.png', height: 72),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('巷口健仔店・AI 樂齡復健箱｜${d.month} 月 ${d.day} 日 星期${wd[d.weekday - 1]}', style: ts(g, 17, color: C.muted)),
                  FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(Recommend.greeting(HubStore.profileName ?? ''), maxLines: 1, style: ts(g, 23, w: FontWeight.w800))),
                ]),
              ),
            ]),
          ),
        ),
        Positioned(
          right: 24,
          top: 18,
          child: Row(children: [
            BigBtn(g, '怎麼用？', width: 128, height: 62, size: 22, onTap: showTutorial),
            const SizedBox(width: 10),
            // 家人頁按鈕視覺收斂，避免長者誤按進入設定頁
            GestureDetector(
              onTap: () => g.overlays.add('FamilyPage'),
              child: Container(
                width: 96,
                height: 62,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: C.wall.withValues(alpha: .85),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: C.muted, width: 2),
                ),
                child: Text('家人', style: ts(g, 22, w: FontWeight.w700, color: C.muted)),
              ),
            ),
          ]),
        ),
        // ===== 左邊：今天的練習（AI 推薦，附理由；單一「換一組」按鈕減少畫面干擾） =====
        Positioned(
          left: 24,
          top: 112,
          width: 600,
          child: Panel(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Text('今天的練習', style: ts(g, 34, w: FontWeight.w900, serif: true)),
                const SizedBox(width: 10),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                  decoration: BoxDecoration(color: C.goodBg, borderRadius: BorderRadius.circular(12), border: Border.all(color: C.good, width: 2)),
                  child: Text('AI 依紀錄排的', style: ts(g, 16, w: FontWeight.w800, color: C.good)),
                ),
                const Spacer(),
                if (plan.length > 1)
                  BigBtn(g, '換一組', width: 110, height: 48, size: 20, onTap: _swapPlan)
                else
                  Text('約 $mins 分鐘', style: ts(g, 20, color: C.muted)),
              ]),
              const SizedBox(height: 8),
              for (int i = 0; i < plan.length; i++)
                Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                  decoration: BoxDecoration(color: C.wall.withValues(alpha: .55), borderRadius: BorderRadius.circular(18)),
                  child: Row(children: [
                    badge(plan[i].id, size: 58),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(gameTitles[plan[i].id] ?? '', style: ts(g, 29, w: FontWeight.w900)),
                        Text(plan[i].reason, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(g, 19, color: C.muted)),
                      ]),
                    ),
                    if (HubStore.playedToday(Recommend.gameKey[plan[i].id]!)) Text('✓ 今天玩過', style: ts(g, 18, w: FontWeight.w700, color: C.good)),
                  ]),
                ),
            ]),
          ),
        ),
        Positioned(left: 44, top: 500, child: BigBtn(g, '開始練習', primary: true, width: 560, height: 84, size: 36, onTap: _today)),
        // ===== 右邊：自己選遊戲（另一頁）、本週集點、孫子的信 =====
        Positioned(
          left: 644,
          top: 112,
          child: GestureDetector(
            onTap: () {
              g.overlays.clear();
              g.overlays.add('GamePicker');
            },
            child: Container(
              width: 332,
              height: 110,
              decoration: BoxDecoration(
                color: C.card,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: C.border, width: 3),
                boxShadow: const [BoxShadow(color: C.border, offset: Offset(0, 5))],
              ),
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(children: [
                Wrap(spacing: 4, runSpacing: 4, children: [for (final id in ['GameNumber', 'GameTea', 'GamePuzzle', 'GameBreath']) badge(id, size: 36)]).withWidth(80),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('自己選遊戲 ›', style: ts(g, 30, w: FontWeight.w900, serif: true)),
                    Text('四個遊戲都在這裡', style: ts(g, 18, color: C.muted)),
                  ]),
                ),
              ]),
            ),
          ),
        ),
        Positioned(
          left: 644,
          top: 240,
          width: 332,
          child: Panel(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(week >= 3 ? '本週集點：達成！' : '本週集點：$week／3 天', style: ts(g, 22, w: FontWeight.w800)),
              const SizedBox(height: 6),
              Row(children: [
                for (int i = 0; i < 3; i++)
                  Container(
                    margin: const EdgeInsets.only(right: 10),
                    width: 50,
                    height: 50,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(shape: BoxShape.circle, color: i < week ? C.warnBg : Colors.transparent, border: Border.all(color: i < week ? C.accent : C.border, width: i < week ? 4 : 2)),
                    child: Text(i < week ? '✓' : '${i + 1}', style: ts(g, 22, w: FontWeight.w900, color: i < week ? C.accent : C.muted)),
                  ),
              ]),
            ]),
          ),
        ),
        Positioned(
          left: 644,
          top: 360,
          width: 332,
          child: GestureDetector(
            onTap: () => g.overlays.add('Letters'),
            child: Panel(
              color: C.goodBg,
              border: C.good,
              padding: const EdgeInsets.fromLTRB(12, 10, 14, 12),
              child: Column(children: [
                Row(children: [
                  Image.asset('lib/assets/images/boy_0.png', height: 120),
                  const SizedBox(width: 8),
                  Expanded(child: Text('孫子的信 ›', style: ts(g, 30, w: FontWeight.w900, serif: true, color: C.good))),
                ]),
                const SizedBox(height: 4),
                Text(
                  HubStore.lettersUnlocked == 0
                      ? '今天練習完，就能拆第 1 封信'
                      : HubStore.lettersUnlocked >= HubStore.letters.length
                          ? '5 封都拆完了，點這裡重看'
                          : '已拆 ${HubStore.lettersUnlocked} 封，明天練習有下一集',
                  maxLines: 2,
                  style: ts(g, 20),
                ),
              ]),
            ),
          ),
        ),
        if (tut != null) tutorialLayer(),
      ]),
    );
  }

  void _today() {
    // AI 推薦的清單（長者可能換過）依序玩，玩完一個成果頁會接下一個
    HubStore.queue = plan.map((e) => e.id).toList();
    openGame(widget.game, HubStore.queue.removeAt(0));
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
            BigBtn(g, '三球訓練器', width: 440, onTap: () {
              Navigator.pop(context);
              HubStore.queue = [];
              openGame(g, 'GameBreath');
            }),
          ]),
        ),
      );
}

class _MiniSpiro extends StatelessWidget {
  const _MiniSpiro();
  @override
  Widget build(BuildContext context) => Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        for (final c in [const Color(0xFFD94A3B), const Color(0xFFE3A72F), const Color(0xFF3F8BD0)])
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 6),
            width: 34,
            height: 104,
            decoration: BoxDecoration(color: const Color(0xFFEEF6FB), borderRadius: BorderRadius.circular(17), border: Border.all(color: const Color(0xFF8FB3C9), width: 3)),
            alignment: c == const Color(0xFFD94A3B) ? Alignment.topCenter : (c == const Color(0xFFE3A72F) ? Alignment.center : Alignment.bottomCenter),
            padding: const EdgeInsets.all(3),
            child: Container(width: 24, height: 24, decoration: BoxDecoration(color: c, shape: BoxShape.circle)),
          ),
      ]);
}

// ===== 成果頁：只跟自己比 =====
class ResultData {
  static String title = '';
  static List<List<String>> stats = [];
  static String compare = '';
  static bool newLetter = false;
}

void showResult(MyStoreGame g, String game, String title, List<List<String>> stats, Map<String, dynamic> save, String Function(Map<String, dynamic>? prev) compare) {
  final prev = HubStore.last[game];
  ResultData.title = title;
  ResultData.stats = stats;
  ResultData.compare = compare(prev);
  ResultData.newLetter = HubStore.finish(game, save);
  g.overlays.clear();
  g.overlays.add('HubResult');
}

class HubResult extends StatelessWidget {
  final MyStoreGame game;
  const HubResult({super.key, required this.game});
  @override
  Widget build(BuildContext context) {
    final g = game;
    final hasNext = HubStore.queue.isNotEmpty;
    return Scene(
      child: Center(
        child: Panel(
          padding: const EdgeInsets.fromLTRB(36, 22, 36, 26),
          child: SizedBox(
            width: 760,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Image.asset('lib/assets/images/grandma_1.png', height: 120),
                const SizedBox(width: 16),
                Text(ResultData.title, style: ts(g, 42, w: FontWeight.w900, serif: true)),
                const SizedBox(width: 16),
                Image.asset('lib/assets/images/boy_1.png', height: 110),
              ]),
              const SizedBox(height: 12),
              Wrap(spacing: 14, runSpacing: 14, children: [
                for (final s in ResultData.stats)
                  Container(
                    width: 336,
                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                    decoration: BoxDecoration(color: C.wall.withValues(alpha: .6), borderRadius: BorderRadius.circular(16)),
                    child: Row(children: [Text(s[0], style: ts(g, 22, color: C.muted)), const Spacer(), Text(s[1], style: ts(g, 30, w: FontWeight.w900))]),
                  ),
              ]),
              const SizedBox(height: 12),
              _MoodGauge(g: g, week: HubStore.weekCount(), compare: ResultData.compare),
              if (ResultData.newLetter) ...[
                const SizedBox(height: 6),
                Text('今天的章蓋好了！孫子寄來一封新的信 ✉', style: ts(g, 24, w: FontWeight.w700, color: C.accent)),
              ],
              const SizedBox(height: 16),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                if (hasNext) BigBtn(g, '下一個：${gameTitles[HubStore.queue.first]}', primary: true, width: 400, onTap: () => openGame(g, HubStore.queue.removeAt(0))),
                if (!hasNext && ResultData.newLetter) BigBtn(g, '拆信', primary: true, width: 220, onTap: () {
                  goHub(g);
                  g.overlays.add('Letters');
                }),
                const SizedBox(width: 20),
                BigBtn(g, '回首頁', width: 220, onTap: () {
                  HubStore.queue = [];
                  goHub(g);
                }),
              ]),
            ]),
          ),
        ),
      ),
    );
  }
}

/// N15（Snyder 2022）：長者最容易看懂「量表＋表情符號」，用三段視覺呈現本週累積與這次表現
class _MoodGauge extends StatelessWidget {
  final MyStoreGame g;
  final int week;
  final String compare;
  const _MoodGauge({required this.g, required this.week, required this.compare});
  @override
  Widget build(BuildContext context) {
    final level = week.clamp(1, 3);
    final emoji = level >= 3 ? '😄' : (level == 2 ? '😊' : '🙂');
    final label = level >= 3 ? '本週目標達陣！' : '本週進度 $week／3 天';
    return Container(
      width: 686,
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
      decoration: BoxDecoration(color: C.goodBg, borderRadius: BorderRadius.circular(18), border: Border.all(color: C.good, width: 2)),
      child: Row(children: [
        Text(emoji, style: const TextStyle(fontSize: 40)),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(compare, style: ts(g, 24, w: FontWeight.w900, color: C.good)),
            const SizedBox(height: 4),
            Row(children: [
              for (int i = 0; i < 3; i++)
                Expanded(
                  child: Container(
                    height: 12,
                    margin: EdgeInsets.only(right: i < 2 ? 6 : 0),
                    decoration: BoxDecoration(
                      color: i < level ? C.good : C.card,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: C.good, width: 1.5),
                    ),
                  ),
                ),
              const SizedBox(width: 10),
              Text(label, style: ts(g, 18, w: FontWeight.w700, color: C.text)),
            ]),
          ]),
        ),
      ]),
    );
  }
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
                      Image.asset('lib/assets/images/boy_1.png', height: 170),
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
                          Image.asset(HubStore.letters[i][2], height: 220),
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
                        BigBtn(g, '收起來', primary: true, width: 190, height: 66, size: 26, onTap: close),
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

extension _W on Widget {
  Widget withWidth(double w) => SizedBox(width: w, child: this);
}

/// 自己選遊戲（另一頁）：四大模組，大大的四張卡片
class GamePicker extends StatelessWidget {
  final MyStoreGame game;
  const GamePicker({super.key, required this.game});

  Widget card(BuildContext context, String title, String sub, Widget icon, VoidCallback onTap) {
    final g = game;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 220,
        height: 300,
        decoration: BoxDecoration(
          color: C.card,
          borderRadius: BorderRadius.circular(26),
          border: Border.all(color: C.border, width: 3),
          boxShadow: const [BoxShadow(color: C.border, offset: Offset(0, 6))],
        ),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          SizedBox(height: 130, child: FittedBox(child: icon)),
          const SizedBox(height: 12),
          Text(title, style: ts(g, 34, w: FontWeight.w900, serif: true)),
          Text(sub, style: ts(g, 20, color: C.muted)),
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
        TopBar(g, '自己選遊戲', sub: '想玩哪一個？', onHome: () => goHub(g)),
        Positioned(
          left: 0,
          right: 0,
          top: 150,
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            card(context, '快樂格', '記憶遊戲', Image.asset('lib/assets/images/food_tomato.png'), () => canvasDialog(context, _GridChooser(g: g))),
            const SizedBox(width: 18),
            card(context, '泡茶', '手部穩定', Image.asset('lib/assets/images/icon_table.png'), () => start('GameTea')),
            const SizedBox(width: 18),
            card(context, '懷舊拼圖', '老照片', ClipRRect(borderRadius: BorderRadius.circular(12), child: Image.asset('lib/assets/images/photo_home.jpg', width: 170, height: 120, fit: BoxFit.cover)), () => start('GamePuzzle')),
            const SizedBox(width: 18),
            card(context, '三球呼吸', '呼吸練習', const _MiniSpiro(), () => canvasDialog(context, _BreathChooser(g: g))),
          ]),
        ),
      ]),
    );
  }
}
