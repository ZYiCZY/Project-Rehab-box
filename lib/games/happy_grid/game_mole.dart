// 【負責人：張芷瑜】
// 2026-12-18：反應＋位置記憶。難度參數為 DEMO 起始設定，並非已驗證模型。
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


class MoleConfig {
  const MoleConfig(this.positions, this.displayMs, this.kinds);
  final int positions, displayMs, kinds;
  static const levels = [
    MoleConfig(2, 4000, 1), MoleConfig(3, 3500, 2),
    MoleConfig(4, 3000, 2), MoleConfig(5, 2500, 3),
    MoleConfig(6, 2000, 4),
  ];
  static MoleConfig at(int level) => levels[(level - 1).clamp(0, 4).toInt()];
  // 記憶率：≥75% 升級累積、<50% 降級、中間不變且中斷連對。
  static int decision(int correct, int total) =>
      correct * 4 >= total * 3 ? 1 : (correct * 2 < total ? -1 : 0);
}

// Prototype likelihoods. Target = probability of a hit AND a correct
// location on paired trials, assuming conditional independence.
class MolePosterior {
  final reaction = List<double>.filled(7, 1/7);
  final memory = List<double>.filled(7, 1/7);
  double target = .75;
  double chance(int skill, double load) => .02 + .96 / (1 + exp(load - skill));
  double predict(List<double> weights, double load) =>
    List.generate(7, (i) => weights[i] * chance(i, load)).reduce((a,b) => a+b);
  void update(List<double> weights, double load, int hits, int trials) {
    double total = 0;
    for (int i=0; i<7; i++) {
      final p = chance(i, load);
      weights[i] *= pow(p,hits) * pow(1-p,trials-hits);
      total += weights[i];
    }
    for (int i=0; i<7; i++) { weights[i] /= total; }
  }
  double load(MoleConfig c) => c.positions - 2 + (c.kinds-1)*.25;
  double speed(MoleConfig c) => (4000-c.displayMs)/500;
  MoleConfig choose(bool probe) {
    double best = double.infinity;
    var choice = MoleConfig.levels.first;
    for (final t in MoleConfig.levels) {
      for (final m in MoleConfig.levels) {
        final c = MoleConfig(m.positions,t.displayMs,m.kinds);
        final r = predict(reaction,speed(c)), p = predict(memory,load(c));
        final loss = probe ? (r-.5).abs() + (p-.95).abs()
            : (r*p-target).abs() + .08*(r-p).abs();
        if (loss < best) { best = loss; choice = c; }
      }
    }
    return choice;
  }
}

class _GameMoleState extends State<GameMole> {
  final clock = ActivityClock();
  final rnd = Random();
  static const rounds = 5;
  static const reactionTrials = 2;
  final model = MolePosterior();
  late MoleConfig current = model.choose(false);
  int get reactionWindowMs => current.displayMs;
  @override
  void initState() {
    super.initState();
    final prev = HubStore.last['mole'];
    if (prev?['mode'] == 'reaction_memory_v2') {
      for (final pair in [('reactionPosterior',model.reaction),('memoryPosterior',model.memory)]) {
        final values = prev?[pair.$1];
        if (values is List && values.length == 7 && values.every((v) => v is num && v.isFinite && v >= 0)) {
          final sum = values.fold<double>(0,(a,b) => a + (b as num).toDouble());
          if (sum > 0) {
            for (int i=0; i<7; i++) { pair.$2[i] = .98 * (values[i] as num) / sum + .02/7; }
          }
        }
      }
    }
  }
  int round = 0, roundLevel = 1;
  String phase = 'intro';
  String say = '這是記憶打地鼠，有兩段：先練反應，地鼠出現就點；再練記憶，躲起來後點記住的洞。先試一次，不計分。';
  int? upHole;
  DateTime? appearedAt, recallAt;
  bool hit = false;
  int wrongReactionTaps = 0;
  final reactionMs = <int>[];
  final currentReactionMs = <int?>[];
  final target = <int, int>{};
  final selected = <int>{};
  final roundData = <Map<String, dynamic>>[];
  bool alive = true;
  int get lv => model.choose(false).positions - 1;
  int get initialLevel => lv;
  MoleConfig get config => current;
  bool get active => alive && mounted;

  @override
  void dispose() {
    alive = false;
    clock.dispose();
    Feel.quiet();
    super.dispose();
  }

  Future<void> wait(int ms) => clock.wait(Duration(milliseconds: ms));

  Future<void> beginRound() async {
    if (!active || clock.paused || (phase != 'intro' && phase != 'feedback')) return;
    setState(() {
      round++;
      current = round == 1 ? MoleConfig.levels.first : model.choose(round == 4); // 第一回固定最慢最少，先學會再加速
      roundLevel = current.positions - 1;
      phase = 'ready';
      say = '第一段・反應：地鼠出現就點牠。';
      target.clear();
      selected.clear();
      currentReactionMs.clear();
      wrongReactionTaps = 0;
    });
    Feel.say(widget.game, say);
    await wait(1600);
    if (!active) return;
    for (int i = 0; i < reactionTrials; i++) {
      setState(() {
        phase = 'ready';
        upHole = null;
        appearedAt = null;
        hit = false;
        say = '準備好，等地鼠出現。';
      });
      await wait(700 + rnd.nextInt(500));
      if (!active) return;
      setState(() {
        phase = 'reaction';
        upHole = rnd.nextInt(9);
        appearedAt = clock.now;
        say = '地鼠出現了，點牠！';
      });
      await wait(reactionWindowMs);
      if (!active) return;
      if (!hit) currentReactionMs.add(null);
      setState(() { upHole = null; appearedAt = null; phase = 'ready'; });
    }
    final holes = List.generate(9, (i) => i)..shuffle(rnd);
    final cfg = config;
    setState(() {
      phase = 'memoryReady';
      say = '第二段・記憶：記住地鼠在哪幾個洞，躲起來後點記住的洞。';
    });
    Feel.say(widget.game, say);
    await wait(1600);
    if (!active) return;
    setState(() {
      final hats = [0,1,2,3]..shuffle(rnd);
      for (int j=0; j<cfg.positions; j++) {
        target[holes[j]] = hats[j % cfg.kinds];
      }
      phase = 'watch';
      say = '先別點，記住這 ${cfg.positions} 個洞。';
    });
    await wait(cfg.displayMs);
    if (!active) return;
    setState(() { phase = 'cover'; say = '地鼠躲起來了，準備找找看。'; });
    await wait(900);
    if (!active) return;
    setState(() {
      phase = 'recall';
      recallAt = clock.now;
      say = '點剛才有地鼠的 ${cfg.positions} 個洞。';
    });
    Feel.say(widget.game, say);
  }

  void onHole(int i) {
    if (!active || clock.paused) return;
    if (phase == 'demoTap') {
      setState(() {
        if (i != 4) { say = '請點正中間的地鼠。'; return; }
        phase = 'demoWatch';
        say = '先別點。記住左上和右下，再按「藏起來」。';
      });
      return;
    }
    if (phase == 'demoRecall') {
      setState(() {
        if (i != 0 && i != 8) { say = '再試試左上和右下的洞。'; return; }
        selected.add(i);
        say = '找到了！還有一個洞。';
        if (selected.length == 2) {
          phase = 'intro'; selected.clear();
          say = '兩個都找到了！正式開始有兩段：先練反應，出現就點；再練記憶，躲起來點記住的洞。';
        }
      });
      return;
    }
    if (!active || clock.paused) return;
    if (phase == 'reaction' && !hit) {
      if (i != upHole) { wrongReactionTaps++; return; }
      final ms = clock.now.difference(appearedAt!).inMilliseconds;
      hit = true;
      currentReactionMs.add(ms);
      reactionMs.add(ms);
      Feel.sfx(widget.game, 'whack');
      setState(() => say = '點到了！');
    } else if (phase == 'recall') {
      setState(() {
        if (selected.contains(i)) {
          selected.remove(i);
        } else if (selected.length < config.positions) {
          selected.add(i);
        }
      });
      if (selected.length == config.positions) finishRound();
    }
  }

  void finishRound({bool skipped = false}) {
    if (!active || clock.paused || phase != 'recall') return;
    final cfg = config;
    final correct = selected.where(target.containsKey).length;

    final recallMs = clock.now.difference(recallAt!).inMilliseconds;
    final predicted = model.predict(model.reaction,model.speed(cfg)) * model.predict(model.memory,model.load(cfg));
    model.update(model.reaction,model.speed(cfg),currentReactionMs.whereType<int>().length,reactionTrials);
    model.update(model.memory,model.load(cfg),correct,cfg.positions);
    HubStore.level['mole'] = lv;
    roundData.add({
      'probe': round == 4, 'targetRate': model.target, 'predictedRate': predicted,
      'reactionPosterior': [...model.reaction], 'memoryPosterior': [...model.memory],
      'round': round, 'level': roundLevel, 'positions': cfg.positions,
      'displayMs': cfg.displayMs, 'kinds': cfg.kinds,
      'targetHoles': target.keys.toList(), 'selectedHoles': selected.toList(),
      'correct': correct, 'recallMs': recallMs, 'skipped': skipped,
      'reactionWindowMs': reactionWindowMs, 'reactionMs': List<int?>.of(currentReactionMs),
      'wrongReactionTaps': wrongReactionTaps, 'nextLevel': lv,
    });
    final hits = currentReactionMs.whereType<int>().length;
    final reactionLine = hits == reactionTrials
        ? '反應很好，$hits 隻都點中了！'
        : hits > 0
            ? '反應點中 $hits／$reactionTrials 隻，另一隻跑掉了，沒關係。'
            : '這回地鼠跑得快，反應沒點中也沒關係，下回再試。';
    final memoryLine = correct == cfg.positions
        ? '記憶也很好，${cfg.positions} 個位置全記住了！'
        : correct > 0
            ? '記憶記住了 $correct／${cfg.positions} 個位置，很努力了。'
            : '這回位置比較難記，記住 0／${cfg.positions} 個也沒關係，我們慢慢來。';
    setState(() {
      phase = 'feedback';
      say = '$reactionLine$memoryLine';
    });
    Feel.say(widget.game, say);
  }

  void finishGame() {
    if (!active || phase != 'feedback' || round != rounds || clock.paused) return;
    final correct = roundData.fold<int>(0, (s, r) => s + (r['correct'] as int));
    final total = roundData.fold<int>(0, (s, r) => s + (r['positions'] as int));
    final acc = (100 * correct / total).round();
    final rt = reactionMs.isEmpty ? null : reactionMs.reduce((a, b) => a + b) / reactionMs.length / 1000;
    setState(() => phase = 'done');
    showResult(widget.game, 'mole', '記憶打地鼠完成！', [
      ['反應（出現就點）', '點中 ${reactionMs.length}／${rounds * reactionTrials} 隻'],
      ['記憶（躲起來找位置）', '記住 $correct／$total 個位置'],
      ['平均反應時間', rt == null ? '這次沒有點中，下次慢慢來' : '點中時平均 ${rt.toStringAsFixed(2)} 秒'],
      ['下次難度', '第 $lv 級'],
    ], {
      'mode': 'reaction_memory_v2', 'reactionPosterior': [...model.reaction],
      'memoryPosterior': [...model.memory], 'targetRate': model.target, 'acc': acc, 'memoryCorrect': correct,
      'memoryTotal': total, 'rt': rt, 'reactionHits': reactionMs.length,
      'reactionTrials': rounds * reactionTrials, 'level': lv,
      'lvl': roundData.first['level'], 'rounds': roundData,
    }, (p) {
      if (p == null || p['mode'] != 'reaction_memory_v2') return '第一次完成記憶打地鼠！反應點中 ${reactionMs.length} 隻，記憶記住了 $correct／$total 個位置。';
      return '完成 $rounds 回：反應點中 ${reactionMs.length} 隻，記憶記住了 $correct／$total 個位置，慢慢來就好。';
    });
  }

  Widget hole(int i) {
    final g = widget.game;
    final showing = phase == 'watch' || phase == 'feedback';
    final visible = (phase == 'demoTap' && i == 4) || (phase == 'demoWatch' && (i == 0 || i == 8)) || (phase == 'reaction' && upHole == i && !hit) || (showing && target.containsKey(i));
    final picked = selected.contains(i);
    final feedback = phase == 'feedback';
    final correct = target.containsKey(i);
    final color = feedback && correct ? C.good : picked ? C.accent : C.border;
    return Semantics(
      button: true,
      label: '第 ${i ~/ 3 + 1} 排第 ${i % 3 + 1} 個洞',
      selected: picked,
      child: GestureDetector(
        onTap: () => onHole(i),
        child: Container(
          width: 150, height: 124,
          decoration: BoxDecoration(
            color: picked ? C.warnBg : C.card,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: color, width: picked || (feedback && correct) ? 5 : 3),
          ),
          child: Stack(alignment: Alignment.bottomCenter, children: [
            Positioned(bottom: 14, child: Container(width: 118, height: 36,
              decoration: BoxDecoration(color: const Color(0xFF6B4A2F), borderRadius: BorderRadius.circular(60)))),
            if (visible) Positioned(bottom: 20, child: Mole(target[i] ?? 0, size: 102)),
            if (picked) Positioned(top: 6, right: 8, child: Icon(
              feedback && !correct ? Icons.close : Icons.check_circle,
              size: 34, color: feedback && correct ? C.good : C.accent)),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final g = widget.game;
    final cfg = config;
    final label = switch (phase) {
      'demoTap' => '試玩・點地鼠',
      'demoWatch' => '試玩・先看',
      'demoRecall' => '試玩・找位置',
      'reaction' || 'ready' => '反應練習',
      'memoryReady' || 'watch' => '記住位置',
      'cover' => '地鼠躲起來了',
      'recall' => '找出位置',
      'feedback' => '本回完成',
      _ => '記憶打地鼠',
    };
    return Scene(child: Stack(children: [
      TopBar(g, '記憶打地鼠', clock: clock, howToKey: 'mole_memory_v1',
        howTo: const ['第一段・反應：地鼠出現就點牠。', '第二段・記憶：先記住地鼠在哪幾個洞。', '地鼠躲起來後，點剛才記住的洞。'],
        sub: round == 0 ? null : '第 $round／$rounds 回', onHome: () {
          alive = false;
          HubStore.queue = [];
          goHub(g);
        }),
      Positioned(left: 24, top: 98, width: 330, child: Column(children: [
        Panel(child: SizedBox(width: 290, height: 196, child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Text(label, textAlign: TextAlign.center, style: ts(g, 34, w: FontWeight.w900)),
          const SizedBox(height: 14),
          if (phase.startsWith('demo')) Text(phase == 'demoTap' ? '點中間那一隻' : phase == 'demoWatch' ? '記住這兩個洞' : '點剛才的兩個洞', style: ts(g, 25))
          else if (phase == 'intro') Text('第一段・反應：出現就點\n第二段・記憶：記住洞\n躲起來後點記住的洞', textAlign: TextAlign.center, style: ts(g, 24))
          else if (phase == 'ready' || phase == 'reaction') Text('看到就點', style: ts(g, 25))
          else ...[
          Text('位置 第 ${round == 0 ? initialLevel : roundLevel} 級', style: ts(g, 26, w: FontWeight.w700)),
          Text('記住 ${cfg.positions} 個位置', style: ts(g, 25)),
          if (phase == 'recall') Text('已選 ${selected.length}／${cfg.positions}', style: ts(g, 25, color: C.accent))
          else Text(phase == 'watch' ? '現在先別點' : '不限時作答', style: ts(g, 20, color: C.muted)), ],
        ]))),
        const SizedBox(height: 16),
        if (phase == 'intro') ...[
          BigBtn(g, '先試玩（不計分）', primary: true, width: 330, height: 72, onTap: () => setState(() { phase = 'demoTap'; say = '先練反應：點中間的地鼠，不計分。'; })),
          const SizedBox(height: 8),
          BigBtn(g, '會玩了，正式開始', width: 330, height: 60, onTap: beginRound),
        ] else if (phase == 'demoWatch')
          BigBtn(g, '藏起來', primary: true, width: 330, height: 70, onTap: () => setState(() { phase = 'demoRecall'; say = '點剛才的兩個洞，順序不限。'; }))
        else if (phase == 'feedback')
          BigBtn(g, round == rounds ? '看結果' : '下一回', primary: true, width: 330, height: 84,
            onTap: round == rounds ? finishGame : beginRound)
        else if (phase == 'recall')
          BigBtn(g, '我不記得了', width: 330, height: 76, onTap: () => finishRound(skipped: true)),
      ])),
      Positioned(left: 400, top: 96, width: 486,
        child: Wrap(spacing: 18, runSpacing: 12, children: List.generate(9, hole))),
      Positioned(left: 24, right: 24, bottom: 12, child: Talk(g, say)),
    ]));
  }
}
