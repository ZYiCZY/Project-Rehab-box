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
  /// 隨機種子（選用）：給定後地鼠位置/帽色可重現，供模擬與測試對照。
  final int? seed;
  /// 目標聯合成功率（反應點中且位置記對），可切換 0.75 / 0.85 兩種條件。
  final double targetRate;
  const GameMole({super.key, required this.game, this.seed, this.targetRate = .75});
  @override
  State<GameMole> createState() => _GameMoleState();
}


/// 難度參數（與 assets/mole_params.json 同步，Python 模擬讀同一份）。
/// 反應窗口與記憶觀察時間已拆開：觀察時間固定 3000ms，
/// 只有反應窗口隨難度改變，避免一個旋鈕同時影響兩種能力、
/// 卻假設模型能分辨兩者（模型錯誤設定）。
class MoleConfig {
  const MoleConfig(this.positions, this.reactionWindowMs, this.kinds,
      {this.memoryObserveMs = 3000});
  final int positions, reactionWindowMs, kinds, memoryObserveMs;
  /// 舊紀錄相容：displayMs 指反應窗口。
  int get displayMs => reactionWindowMs;
  // v4：前後各加一級（共 7 級）。最易 1 個位置、5.5 秒窗口，
  // 讓弱的玩家也追得到 75% 目標；最難 7 個位置、1.5 秒，
  // 讓強的玩家在 85% 條件下也不會太容易。模擬見 tools/mole_sim.py --sweep。
  static const levels = [
    MoleConfig(1, 5500, 1), MoleConfig(2, 4000, 1),
    MoleConfig(3, 3500, 2), MoleConfig(4, 3000, 2),
    MoleConfig(5, 2500, 3), MoleConfig(6, 2000, 4),
    MoleConfig(7, 1500, 4),
  ];
  static MoleConfig at(int level) =>
      levels[(level - 1).clamp(0, levels.length - 1).toInt()];
}

/// 對照組 B 階梯法（計畫書基準）：連對 3 次升一級、連錯 2 次降一級。
/// 遊戲本體用 MolePosterior 自適應；此類供對照組/消融與測試使用，
/// 取代舊的 MoleConfig.decision（≥75% 升、<50% 降，與計畫書不符，已移除）。
class MoleStaircase {
  int level;
  int _correctStreak = 0, _wrongStreak = 0;
  MoleStaircase([this.level = 1]);
  int get correctStreak => _correctStreak;
  int get wrongStreak => _wrongStreak;
  /// 回傳 1=升級、-1=降級、0=不變。
  int answer(bool correct) {
    if (correct) {
      _wrongStreak = 0;
      if (++_correctStreak >= 3) {
        _correctStreak = 0;
        if (level < MoleConfig.levels.length) { level++; return 1; }
      }
    } else {
      _correctStreak = 0;
      if (++_wrongStreak >= 2) {
        _wrongStreak = 0;
        if (level > 1) { level--; return -1; }
      }
    }
    return 0;
  }
}

// Prototype likelihoods. Target = joint probability of a hit AND a
// correct location, assuming the two are conditionally independent
// given skill. That independence is a model assumption, not a
// validated fact; the plan must state it as such.
class MolePosterior {
  final reaction = List<double>.filled(7, 1/7);
  final memory = List<double>.filled(7, 1/7);
  double target;
  MolePosterior({this.target = .75});
  /// 後驗平均能力等級（1–7），供結果頁估計條顯示。
  double meanLevel(List<double> w) =>
      List.generate(7, (i) => w[i] * (i + 1)).reduce((a, b) => a + b);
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
  double speed(MoleConfig c) => (4000-c.reactionWindowMs)/500;
  MoleConfig choose(bool probe) {
    double best = double.infinity;
    var choice = MoleConfig.levels.first;
    for (final t in MoleConfig.levels) {
      for (final m in MoleConfig.levels) {
        final c = MoleConfig(m.positions,t.reactionWindowMs,m.kinds);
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
  late final rnd = Random(widget.seed);
  static const rounds = 5;
  static const reactionTrials = 2;
  late final model = MolePosterior(target: widget.targetRate);
  late MoleConfig current = model.choose(false);
  int get reactionWindowMs => current.reactionWindowMs;
  @override
  void initState() {
    super.initState();
    final prev = HubStore.last['mole'];
    // 75%/85% 切換在教學頁（示範設定），選擇沿用上次紀錄，app 內可切、不用改程式。
    final prevTarget = prev?['targetRate'];
    if (prevTarget is num && (prevTarget == .75 || prevTarget == .85)) {
      model.target = prevTarget.toDouble();
    }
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
  int get lv => model.choose(false).positions;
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
      roundLevel = current.positions;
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
      // 點中後約 0.6 秒就進下一次，不空等整個窗口（模型只看窗口內有沒有點中）。
      final shownAt = clock.now;
      while (active &&
          clock.now.difference(shownAt).inMilliseconds < reactionWindowMs &&
          !(hit &&
              clock.now.difference(shownAt).inMilliseconds >=
                  (currentReactionMs.isEmpty
                      ? reactionWindowMs
                      : (currentReactionMs.last ?? 0) + 600))) {
        await wait(80);
      }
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
      say = '先別點，用 3 秒記住這 ${cfg.positions} 個洞。';
    });
    await wait(cfg.memoryObserveMs); // 固定觀察時間，不隨難度改變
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
      'displayMs': cfg.reactionWindowMs, 'reactionWindowMs': cfg.reactionWindowMs,
      'memoryObserveMs': cfg.memoryObserveMs, 'kinds': cfg.kinds,
      'targetHoles': target.keys.toList(), 'selectedHoles': selected.toList(),
      'correct': correct, 'recallMs': recallMs, 'skipped': skipped,
      'reactionMs': List<int?>.of(currentReactionMs),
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
      ['下次設定（示範）', '反應窗口 ${(model.choose(false).reactionWindowMs / 1000).toStringAsFixed(1)} 秒・記 ${model.choose(false).positions} 個位置'],
      ['目標成功率', '${(model.target * 100).round()}%（反應與記憶同時成功）'],
    ], {
      'mode': 'reaction_memory_v2', 'reactionPosterior': [...model.reaction],
      'memoryPosterior': [...model.memory], 'targetRate': model.target, 'acc': acc, 'memoryCorrect': correct,
      'memoryTotal': total, 'rt': rt, 'reactionHits': reactionMs.length,
      'reactionTrials': rounds * reactionTrials, 'level': lv,
      'lvl': roundData.first['level'], 'rounds': roundData,
      'reactionEstimate': model.meanLevel(model.reaction),
      'memoryEstimate': model.meanLevel(model.memory),
      'seed': widget.seed,
    }, (p) {
      if (p == null || p['mode'] != 'reaction_memory_v2') return '第一次完成記憶打地鼠！反應點中 ${reactionMs.length} 隻，記憶記住了 $correct／$total 個位置。';
      return '完成 $rounds 回：反應點中 ${reactionMs.length} 隻，記憶記住了 $correct／$total 個位置，慢慢來就好。';
    }, bars: [
      ['反應能力（估計）', (model.meanLevel(model.reaction) - 1) / 6,
        '第 ${model.meanLevel(model.reaction).toStringAsFixed(1)}／7 級'],
      ['記憶能力（估計）', (model.meanLevel(model.memory) - 1) / 6,
        '第 ${model.meanLevel(model.memory).toStringAsFixed(1)}／7 級'],
    ]);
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
      Positioned(left: 24, top: 98, bottom: 132, width: 330, child: SingleChildScrollView(child: Column(children: [
        Panel(padding: const EdgeInsets.all(12), child: SizedBox(width: 290, height: 160, child: Center(child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(label, textAlign: TextAlign.center, style: ts(g, 30, w: FontWeight.w900)),
          const SizedBox(height: 8),
          if (phase.startsWith('demo')) Text(phase == 'demoTap' ? '點中間那一隻' : phase == 'demoWatch' ? '記住這兩個洞' : '點剛才的兩個洞', style: ts(g, 25))
          else if (phase == 'intro') Text('反應：出現就點\n記憶：記住位置\n躲起來後找出來', textAlign: TextAlign.center, style: ts(g, 22))
          else if (phase == 'ready' || phase == 'reaction') Text('看到就點', style: ts(g, 25))
          else ...[
          Text('位置 第 ${round == 0 ? initialLevel : roundLevel} 級', style: ts(g, 26, w: FontWeight.w700)),
          Text('記住 ${cfg.positions} 個位置', style: ts(g, 25)),
          if (phase == 'recall') Text('已選 ${selected.length}／${cfg.positions}', style: ts(g, 25, color: C.accent))
          else Text(phase == 'watch' ? '現在先別點' : '不限時作答', style: ts(g, 20, color: C.muted)), ],
        ]))))),
        const SizedBox(height: 12),
        if (phase == 'intro') ...[
          BigBtn(g, '先試玩（不計分）', primary: true, width: 330, height: 72, onTap: () => setState(() { phase = 'demoTap'; say = '先練反應：點中間的地鼠，不計分。'; })),
          const SizedBox(height: 8),
          BigBtn(g, '會玩了，正式開始', width: 330, height: 60, onTap: beginRound),
          const SizedBox(height: 8),
          // 示範/研究設定：目標聯合成功率 75% / 85% 切換（長者不用管）
          Wrap(alignment: WrapAlignment.center, crossAxisAlignment: WrapCrossAlignment.center, spacing: 6, children: [
            Text('目標成功率 ', style: ts(g, 18, color: C.muted)),
            for (final t in [.75, .85])
              Semantics(button: true, selected: model.target == t, child: GestureDetector(
                onTap: () => setState(() => model.target = t),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  decoration: BoxDecoration(
                    color: model.target == t ? C.accent : C.card,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: C.border, width: 2)),
                  child: Text('${(t * 100).round()}%',
                      style: ts(g, 18, w: FontWeight.w800,
                          color: model.target == t ? Colors.white : C.text)),
                ))),
          ]),
        ] else if (phase == 'demoWatch')
          BigBtn(g, '藏起來', primary: true, width: 330, height: 70, onTap: () => setState(() { phase = 'demoRecall'; say = '點剛才的兩個洞，順序不限。'; }))
        else if (phase == 'feedback')
          BigBtn(g, round == rounds ? '看結果' : '下一回', primary: true, width: 330, height: 84,
            onTap: round == rounds ? finishGame : beginRound)
        else if (phase == 'recall')
          BigBtn(g, '我不記得了', width: 330, height: 76, onTap: () => finishRound(skipped: true)),
      ]))),
      Positioned(left: 400, top: 96, width: 486,
        child: Wrap(spacing: 18, runSpacing: 12, children: List.generate(9, hole))),
      Positioned(left: 24, right: 24, bottom: 12, child: Talk(g, say)),
    ]));
  }
}
