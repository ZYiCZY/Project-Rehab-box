// 【負責人：朱俞璇】
// 新增：記憶打地鼠（老師 10/1 提的「反應＋記憶」二合一）
// 先打：地鼠一隻一隻冒出來，看到就點（練反應）
// 再記：地鼠全部躲起來後，問「紅帽地鼠剛剛從哪個洞出來？」（練記憶）
import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:mystore/main_game.dart';
import 'package:mystore/core/feel.dart';
import 'package:mystore/home/hub_menu.dart';
import 'package:mystore/core/hub_store.dart';
import 'package:mystore/core/ui.dart';

const moleKinds = [
  ['紅帽', Color(0xFFD94A3B)],
  ['黃帽', Color(0xFFE3A72F)],
  ['藍帽', Color(0xFF3F8BD0)],
  ['綠帽', Color(0xFF3F7A4A)],
];

class Mole extends StatelessWidget {
  final int kind;
  final double size;
  const Mole(this.kind, {super.key, this.size = 110});
  @override
  Widget build(BuildContext context) => CustomPaint(size: Size(size, size), painter: _MolePainter(moleKinds[kind][1] as Color));
}

class _MolePainter extends CustomPainter {
  final Color hat;
  _MolePainter(this.hat);
  @override
  void paint(Canvas c, Size s) {
    final w = s.width, h = s.height;
    final body = Paint()..color = const Color(0xFF9A6B45);
    final dark = Paint()..color = const Color(0xFF4A3222);
    c.drawRRect(RRect.fromLTRBR(w * .18, h * .28, w * .82, h * 1.05, Radius.circular(w * .32)), body);
    c.drawOval(Rect.fromCenter(center: Offset(w * .5, h * .72), width: w * .4, height: h * .28), Paint()..color = const Color(0xFFE8C9A6));
    c.drawCircle(Offset(w * .38, h * .5), w * .05, dark);
    c.drawCircle(Offset(w * .62, h * .5), w * .05, dark);
    c.drawOval(Rect.fromCenter(center: Offset(w * .5, h * .62), width: w * .12, height: h * .08), Paint()..color = const Color(0xFFD9767A));
    c.drawCircle(Offset(w * .3, h * .6), w * .05, Paint()..color = const Color(0x55E06060));
    c.drawCircle(Offset(w * .7, h * .6), w * .05, Paint()..color = const Color(0x55E06060));
    final hp = Paint()..color = hat;
    c.drawPath(Path()..moveTo(w * .2, h * .36)..quadraticBezierTo(w * .5, h * .02, w * .8, h * .36)..close(), hp);
    c.drawRRect(RRect.fromLTRBR(w * .12, h * .32, w * .88, h * .4, Radius.circular(w * .04)), hp);
  }

  @override
  bool shouldRepaint(covariant _MolePainter o) => o.hat != hat;
}

class GameMole extends StatefulWidget {
  final MyStoreGame game;
  const GameMole({super.key, required this.game});
  @override
  State<GameMole> createState() => _GameMoleState();
}

class _GameMoleState extends State<GameMole> {
  final rnd = Random();
  static const rounds = 5;
  int round = 0;
  String phase = 'intro'; // intro / pop / hide / ask / feedback
  Map<int, int> placed = {}; // 洞 -> 地鼠種類
  int? showingHole; // 打的階段：目前冒出來的洞
  bool whacked = false;
  int? askKind;
  int? revealGood, revealBad;
  String say = '地鼠會一隻一隻冒出來，看到就點牠！每回合玩法不一樣：記位置、只打紅帽、記順序。';
  Completer<int>? tapWait;
  DateTime? popAt;
  final reaction = <double>[];
  int hits = 0, pops = 0, memRight = 0, memTotal = 0;
  int streak = 0;
  bool alive = true;

  int get lv => HubStore.level['mole'] ?? 1;
  int get nMoles => [2, 3, 3, 4, 4][lv - 1];
  int get showMs => [1800, 1800, 1400, 1400, 1100][lv - 1];

  @override
  void dispose() {
    alive = false;
    super.dispose();
  }

  Future<void> wait(int ms) => Future.delayed(Duration(milliseconds: ms));

  // 三種玩法輪流出現，每天玩起來不一樣
  static const modes = ['where', 'red', 'order', 'where', 'order'];
  static const modeName = {'where': '記位置', 'red': '只打紅帽', 'order': '記順序'};
  String mode = 'where';
  int redHits = 0, redTotal = 0, redFalse = 0;
  final placedOrder = <int>[];

  Future<void> popMoles(List<int> holes, List<int> kinds, int count) async {
    for (int k = 0; k < count && alive; k++) {
      final hole = holes[k];
      placed[hole] = kinds[k];
      placedOrder.add(hole);
      setState(() {
        showingHole = hole;
        whacked = false;
      });
      Feel.sfx(widget.game, 'pop');
      popAt = DateTime.now();
      pops++;
      if (mode == 'red' && kinds[k] == 0) redTotal++;
      await wait(showMs);
      if (!alive) return;
      setState(() => showingHole = null);
      await wait(350);
    }
  }

  Future<void> play() async {
    final g = widget.game;
    while (round < rounds && alive) {
      round++;
      mode = modes[(round - 1) % modes.length];
      final holes = List.generate(9, (i) => i)..shuffle(rnd);
      placed = {};
      placedOrder.clear();
      bool allRight = true;
      int wrongRound = 0;
      final intro = {
        'where': '看到地鼠就點牠！等一下要記得牠們從哪個洞出來。',
        'red': '這回合只打「紅帽」地鼠！其他顏色的不要打喔。',
        'order': '看到地鼠就點牠！等一下要照牠們出來的順序，再點一次洞。',
      }[mode]!;
      setState(() {
        phase = 'title';
        say = intro;
        revealGood = revealBad = null;
      });
      Feel.say(g, intro);
      await wait(2600);
      setState(() => phase = 'pop');
      if (mode == 'red') {
        // 只打紅帽：抑制控制（像 Stroop），紅帽約一半
        final count = nMoles + 3;
        final kinds = List.generate(count, (k) => rnd.nextDouble() < .5 ? 0 : 1 + rnd.nextInt(3));
        final hs = List.generate(count, (k) => rnd.nextInt(9));
        for (int k = 0; k < count && alive; k++) {
          placed = {hs[k]: kinds[k]};
          await popMoles([hs[k]], [kinds[k]], 1);
        }
        placed = {};
        if (redFalse > 0) allRight = false;
        if (redFalse >= 2) wrongRound = 2;
      } else {
        final kinds = List.generate(4, (i) => i)..shuffle(rnd);
        await popMoles(holes, kinds, nMoles);
        setState(() {
          phase = 'hide';
          say = mode == 'where' ? '地鼠都躲起來了！想一想，誰從哪個洞出來？' : '地鼠都躲起來了！照剛才出來的順序點洞。';
        });
        Feel.say(g, say);
        await wait(1600);
        final asks = mode == 'where' ? (placed.entries.toList()..shuffle(rnd)) : placedOrder.map((h) => MapEntry(h, placed[h]!)).toList();
        for (int q = 0; q < asks.length; q++) {
          final e = asks[q];
          if (!alive) return;
          tapWait = Completer<int>();
          setState(() {
            phase = 'ask';
            askKind = e.value;
            revealGood = revealBad = null;
            say = mode == 'where' ? '「${moleKinds[e.value][0]}地鼠」剛剛從哪個洞出來？' : '第 ${q + 1} 隻出來的地鼠在哪個洞？';
          });
          if (q == 0 || mode == 'where') Feel.say(g, say);
          final pick = await tapWait!.future;
          memTotal++;
          final ok = pick == e.key;
          if (ok) {
            memRight++;
            Feel.sfx(g, 'correct');
          } else {
            Feel.sfx(g, 'wrong');
            allRight = false;
            wrongRound++;
          }
          setState(() {
            phase = 'feedback';
            revealGood = e.key;
            revealBad = ok ? null : pick;
            say = ok ? '對了！記得真清楚～' : '沒關係！牠是從亮綠色的洞出來的喔';
          });
          await wait(1300);
        }
      }
      if (allRight) Feel.sfx(g, 'clear');
      // 難度：全對 2 回合升一級；錯 2 個以上降一級
      if (allRight) {
        streak++;
        if (streak >= 2 && lv < 5) {
          HubStore.level['mole'] = lv + 1;
          streak = 0;
        }
      } else {
        streak = 0;
        if (wrongRound >= 2 && lv > 1) HubStore.level['mole'] = lv - 1;
      }
    }
    if (!alive) return;
    final avgRt = reaction.isEmpty ? 0.0 : reaction.reduce((a, b) => a + b) / reaction.length;
    final acc = memTotal == 0 ? 0 : (memRight * 100 / memTotal).round();
    showResult(widget.game, 'mole', '打地鼠完成！', [
      ['打到地鼠', '$hits／$pops 隻'],
      ['平均反應', reaction.isEmpty ? '—' : '${avgRt.toStringAsFixed(2)} 秒'],
      ['記得位置／順序', '$memRight／$memTotal 隻'],
      ['只打紅帽', redTotal == 0 ? '—' : '打中 $redHits／$redTotal，誤打 $redFalse'],
    ], {
      'acc': acc,
      'rt': double.parse(avgRt.toStringAsFixed(2)),
      'level': lv
    }, (p) {
      if (p == null) return '第一次的紀錄，下次可以跟今天比一比！';
      if (acc > (p['acc'] ?? 0)) return '記憶比上次進步了 ${acc - (p['acc'] as int)}%！';
      if (reaction.isNotEmpty && avgRt < (p['rt'] ?? 99)) return '反應比上次快了 ${((p['rt'] as num) - avgRt).toStringAsFixed(2)} 秒！';
      return '跟上次差不多，每天練習都算數！';
    });
  }

  void onHole(int i) {
    if (phase == 'pop' && i == showingHole && !whacked) {
      final rt = DateTime.now().difference(popAt!).inMilliseconds / 1000;
      final kind = placed[i];
      if (mode == 'red' && kind != 0) {
        redFalse++;
        Feel.sfx(widget.game, 'wrong');
        setState(() {
          whacked = true;
          say = '這隻不是紅帽喔～只打紅帽的';
        });
        return;
      }
      reaction.add(rt);
      hits++;
      if (mode == 'red') redHits++;
      Feel.sfx(widget.game, 'whack');
      setState(() {
        whacked = true;
        say = rt < .8 ? '好快！' : '打到了！';
      });
    } else if (phase == 'ask' && tapWait != null && !tapWait!.isCompleted) {
      tapWait!.complete(i);
    }
  }

  Widget hole(int i) {
    final g = widget.game;
    final up = (phase == 'pop' && showingHole == i) || (phase == 'feedback' && revealGood == i);
    final kind = placed[i];
    Color ring = C.border;
    if (revealGood == i) ring = C.good;
    if (revealBad == i) ring = C.accent;
    return GestureDetector(
      onTap: () => onHole(i),
      child: Container(
        width: 150,
        height: 124,
        decoration: BoxDecoration(
          color: revealGood == i ? C.goodBg : (revealBad == i ? C.warnBg : C.card),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: ring, width: (revealGood == i || revealBad == i) ? 6 : 3),
        ),
        child: Stack(alignment: Alignment.bottomCenter, children: [
          Positioned(
            bottom: 14,
            child: Container(width: 118, height: 36, decoration: BoxDecoration(color: const Color(0xFF6B4A2F), borderRadius: BorderRadius.circular(60))),
          ),
          AnimatedPositioned(
            duration: const Duration(milliseconds: 160),
            bottom: up ? 20 : -90,
            child: kind == null
                ? const SizedBox()
                : AnimatedScale(
                    scale: whacked && phase == 'pop' && showingHole == i ? .8 : 1,
                    duration: const Duration(milliseconds: 120),
                    child: Mole(kind, size: 88),
                  ),
          ),
          if (whacked && phase == 'pop' && showingHole == i)
            Positioned(top: 4, child: Text(mode == 'red' && placed[i] != 0 ? '✗' : '★ +1', style: ts(g, 26, w: FontWeight.w900, color: mode == 'red' && placed[i] != 0 ? C.accent : C.gold))),
          if (phase == 'ask') Positioned(top: 6, child: Text('${i + 1}', style: ts(g, 22, color: C.muted, w: FontWeight.w700))),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final g = widget.game;
    return Scene(
      child: Stack(children: [
        TopBar(g, '記憶打地鼠', sub: phase == 'intro' ? null : '第 $round／$rounds 回・${modeName[mode]}', onHome: () {
          alive = false;
          HubStore.queue = [];
          goHub(g);
        }),
        // 左側：說明與目前要找的地鼠
        Positioned(
          left: 24,
          top: 98,
          child: SizedBox(
            width: 330,
            child: Column(children: [
              Panel(
                child: SizedBox(
                  width: 290,
                  height: 250,
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    if (phase == 'title') ...[
                      Text('第 $round 回合', style: ts(g, 26, color: C.muted)),
                      Text(modeName[mode]!, style: ts(g, 46, w: FontWeight.w900, serif: true, color: C.accent)),
                      if (mode == 'red') Mole(0, size: 110),
                    ] else if (phase == 'ask' && askKind != null && mode == 'where') ...[
                      Mole(askKind!, size: 130),
                      Text('${moleKinds[askKind!][0]}地鼠', style: ts(g, 32, w: FontWeight.w900)),
                    ] else ...[
                      Row(mainAxisAlignment: MainAxisAlignment.center, children: [for (int k = 0; k < 4; k++) Mole(k, size: 62)]),
                      const SizedBox(height: 10),
                      Text('難度 第 $lv 級', style: ts(g, 24, w: FontWeight.w700)),
                      Text('每回合 $nMoles 隻地鼠', style: ts(g, 22, color: C.muted)),
                      Text('不限時、不扣分', style: ts(g, 22, color: C.muted)),
                    ]
                  ]),
                ),
              ),
              const SizedBox(height: 16),
              if (phase == 'intro')
                BigBtn(g, '開始', primary: true, width: 330, height: 84, size: 34, onTap: () {
                  setState(() => phase = 'pop');
                  play();
                }),
            ]),
          ),
        ),
        // 右側：九宮格
        Positioned(
          left: 400,
          top: 96,
          child: SizedBox(
            width: 486,
            child: Wrap(spacing: 18, runSpacing: 12, children: List.generate(9, hole)),
          ),
        ),
        Positioned(left: 24, right: 24, bottom: 14, child: Talk(g, say)),
      ]),
    );
  }
}
