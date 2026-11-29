// 【負責人：張芷瑜】
// 新增：首頁（四大模組）、成果頁、孫子的信
import 'package:flutter/material.dart';
import 'package:mystore/main_game.dart';
import 'package:mystore/core/hub_store.dart';
import 'package:mystore/core/ui.dart';
import 'package:mystore/home/recommend.dart';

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
  @override
  void initState() {
    super.initState();
    HubStore.load().then((_) {
      if (!mounted) return;
      if (HubStore.profileName == null) {
        // 第一次使用：先到登入頁
        widget.game.overlays.clear();
        widget.game.overlays.add('LoginPage');
        return;
      }
      setState(() => loaded = true);
    });
  }

  Widget tile(String title, String sub, Widget icon, VoidCallback onTap) {
    final g = widget.game;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 218,
        height: 224,
        decoration: BoxDecoration(
          color: C.card,
          borderRadius: BorderRadius.circular(26),
          border: Border.all(color: C.border, width: 3),
          boxShadow: const [BoxShadow(color: C.border, offset: Offset(0, 6))],
        ),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          SizedBox(height: 110, child: icon),
          const SizedBox(height: 8),
          Text(title, style: ts(g, 32, w: FontWeight.w700, serif: true)),
          Text(sub, style: ts(g, 20, color: C.muted)),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final g = widget.game;
    final week = HubStore.weekCount();
    final d = DateTime.now();
    const wd = '一二三四五六日';
    return Scene(
      veil: .45,
      child: Stack(children: [
        Positioned(
          left: 36,
          top: 14,
          child: Panel(
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 6),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('巷口健仔店', style: ts(g, 40, w: FontWeight.w900, serif: true)),
            Text('AI 樂齡復健箱｜${HubStore.profileName ?? ''}${HubStore.profileName == null ? '' : '，'}${d.month} 月 ${d.day} 日・星期${wd[d.weekday - 1]}', style: ts(g, 22, color: C.muted)),
          ]),
          ),
        ),
        Positioned(right: 36, top: 26, child: BigBtn(g, '設定', width: 150, height: 62, size: 26, onTap: () => g.overlays.add('FindSettingMenu'))),
        // 四個大圖示
        Positioned(
          left: 36,
          top: 128,
          child: Row(children: [
            tile('快樂格', '記憶遊戲', Image.asset('lib/assets/images/food_tomato.png'), () => showDialog(context: context, builder: (_) => _GridChooser(g: g))),
            const SizedBox(width: 18),
            tile('泡茶', '手部穩定', Image.asset('lib/assets/images/icon_table.png'), () => _start('GameTea')),
            const SizedBox(width: 18),
            tile('懷舊拼圖', '老照片', ClipRRect(borderRadius: BorderRadius.circular(14), child: Image.asset('lib/assets/images/background_0.png', width: 150, fit: BoxFit.cover)), () => _start('GamePuzzle')),
            const SizedBox(width: 18),
            tile('三球呼吸', '呼吸練習', const _MiniSpiro(), () => showDialog(context: context, builder: (_) => _BreathChooser(g: g))),
          ]),
        ),
        // 今天練習
        Positioned(left: 36, top: 384, child: BigBtn(g, '今天練習（約 30 分鐘）', primary: true, width: 474, height: 92, size: 34, onTap: _today)),
        // 集點卡
        Positioned(
          left: 36,
          top: 498,
          child: Panel(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
            child: Row(children: [
              Text('本週集點', style: ts(g, 24, w: FontWeight.w700)),
              const SizedBox(width: 14),
              for (int i = 0; i < 3; i++)
                Container(
                  margin: const EdgeInsets.only(right: 8),
                  width: 46,
                  height: 46,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: i < week ? C.warnBg : Colors.transparent,
                    border: Border.all(color: i < week ? C.accent : C.border, width: i < week ? 4 : 2),
                  ),
                  child: Text(i < week ? '✓' : '${i + 1}', style: ts(g, 22, w: FontWeight.w900, color: i < week ? C.accent : C.muted)),
                ),
              const SizedBox(width: 6),
              Text(week >= 3 ? '本週達成！' : '本週 $week／3 天', style: ts(g, 22, color: C.muted)),
            ]),
          ),
        ),
        // 孫子的信（下集）
        Positioned(
          left: 540,
          top: 384,
          child: GestureDetector(
            onTap: () => g.overlays.add('Letters'),
            child: Panel(
              color: C.goodBg,
              border: C.good,
              padding: const EdgeInsets.fromLTRB(16, 12, 20, 12),
              child: SizedBox(
                width: 380,
                height: 174,
                child: Row(children: [
                  Image.asset('lib/assets/images/boy_0.png', height: 150),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
                      Text('孫子的信', style: ts(g, 30, w: FontWeight.w900, serif: true)),
                      const SizedBox(height: 4),
                      Text(
                        HubStore.lettersUnlocked == 0
                            ? '今天練習完，就能拆第 1 封信'
                            : HubStore.lettersUnlocked >= HubStore.letters.length
                                ? '5 封信都拆完了，點這裡重看'
                                : '已拆 ${HubStore.lettersUnlocked} 封，明天練習可以看下一集',
                        style: ts(g, 22),
                      ),
                      const SizedBox(height: 6),
                      Text('點這裡看信 ›', style: ts(g, 22, w: FontWeight.w700, color: C.good)),
                    ]),
                  ),
                ]),
              ),
            ),
          ),
        ),
      ]),
    );
  }

  void _start(String id) {
    HubStore.queue = [];
    openGame(widget.game, id);
  }

  void _today() {
    HubStore.queue = Recommend.todayPlan(); // AI 推薦（目前是規則版）
    openGame(widget.game, HubStore.queue.removeAt(0));
  }
}

class _GridChooser extends StatelessWidget {
  final MyStoreGame g;
  const _GridChooser({required this.g});
  @override
  Widget build(BuildContext context) => Dialog(
        backgroundColor: Colors.transparent,
        child: Panel(
          padding: const EdgeInsets.all(28),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text('快樂格要玩哪一個？', style: ts(g, 32, w: FontWeight.w900)),
            const SizedBox(height: 20),
            BigBtn(g, '巷口柑仔店（找食材）', primary: true, width: 420, onTap: () {
              Navigator.pop(context);
              HubStore.queue = [];
              g.overlays.clear();
              g.overlays.add('MainMenu'); // 原本的快樂格，完全沒改
            }),
            const SizedBox(height: 18),
            BigBtn(g, '數字記憶', width: 420, onTap: () {
              Navigator.pop(context);
              HubStore.queue = [];
              openGame(g, 'GameNumber');
            }),
            const SizedBox(height: 18),
            BigBtn(g, '記憶打地鼠', width: 420, onTap: () {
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
  Widget build(BuildContext context) => Dialog(
        backgroundColor: Colors.transparent,
        child: Panel(
          padding: const EdgeInsets.all(28),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text('呼吸練習要玩哪一個？', style: ts(g, 32, w: FontWeight.w900)),
            const SizedBox(height: 20),
            BigBtn(g, '吹氣熱氣球（收集星星）', primary: true, width: 420, onTap: () {
              Navigator.pop(context);
              HubStore.queue = [];
              openGame(g, 'GameBalloon');
            }),
            const SizedBox(height: 18),
            BigBtn(g, '三球訓練器', width: 420, onTap: () {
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
              const SizedBox(height: 14),
              Text(ResultData.compare, style: ts(g, 28, w: FontWeight.w900, color: C.good)),
              if (ResultData.newLetter) ...[
                const SizedBox(height: 6),
                Text('今天的章蓋好了！孫子寄來一封新的信 ✉', style: ts(g, 24, w: FontWeight.w700, color: C.accent)),
              ],
              const SizedBox(height: 18),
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
