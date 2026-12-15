// 【負責人：張芷瑜（12/7 起接手快樂格，原本朱俞璇）】
// 節奏打地鼠（12/7 由「記憶打地鼠」改成報告寫的版本；舊版在 git 紀錄裡）
// 玩法：跟著「咚、咚」的鼓聲，地鼠在鼓聲響的時候冒出來；冒出來的前一拍，洞口會先露出帽子提醒。
// 練的是反應力、手眼協調，以及跟上節拍（預期下一拍）。
// 難度 1–5 級（共用 Adaptive：這一回打到 75% 以上算「對」、不到 50% 算「錯」，中間不變）：
//   速度每分鐘 48→72 拍；洞從 3 個（中間一排）→ 5 個 → 9 個；地鼠越來越密；停留時間 0.9→0.7 拍。
// 不扣分、沒打到也不會出局。
import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:mystore/main_game.dart';
import 'package:mystore/core/feel.dart';
import 'package:mystore/core/adaptive.dart';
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
  final clock = ActivityClock();
  final rnd = Random();
  static const rounds = 5;
  static const beatsPerRound = 8;
  int round = 0;
  String phase = 'intro'; // intro / count / play
  String say = '跟著「咚、咚」的鼓聲，地鼠會在鼓聲響的時候冒出來。洞口先露出帽子的時候準備好，咚一聲就打下去！';
  int? upHole; // 這一拍冒出來的洞
  int? warnHole; // 下一拍要冒出來的洞（先露出帽子）
  int upKind = 0, warnKind = 0;
  bool whacked = false;
  String? burst; // 打到時洞上方的字
  int? earlyHole; // 鼓聲前一點點就先打了（也算準時）
  DateTime? beatAt; // 這一拍的時間
  DateTime? nextBeatAt;
  int countdown = 0;
  bool flash = false; // 鼓跳一下
  int hits = 0, pops = 0, onBeat = 0;
  final reaction = <double>[];
  bool alive = true;

  int get lv => Adaptive.level('mole').clamp(1, 5);
  int get bpm => [48, 54, 60, 66, 72][lv - 1];
  double get stay => [.9, .9, .9, .8, .7][lv - 1];
  List<int> get activeHoles => switch (lv) { 1 => [3, 4, 5], 2 => [1, 3, 4, 5, 7], _ => List.generate(9, (i) => i) };
  List<int> get pattern => const [
        [1, 0, 1, 0, 1, 0, 1, 0],
        [1, 0, 1, 1, 0, 1, 1, 0],
        [1, 1, 1, 0, 1, 1, 1, 0],
        [1, 1, 1, 1, 1, 1, 1, 0],
        [1, 1, 1, 1, 1, 1, 1, 1],
      ][lv - 1];

  @override
  void dispose() {
    clock.dispose();
    alive = false;
    super.dispose();
  }

  Future<void> wait(int ms) => clock.wait(Duration(milliseconds: ms));

  void _beat() {
    Feel.sfx(widget.game, 'beat');
    setState(() => flash = true);
    clock.wait(const Duration(milliseconds: 140), () {
      if (alive && mounted) setState(() => flash = false);
    });
  }

  Future<void> play() async {
    final g = widget.game;
    while (round < rounds && alive) {
      round++;
      final beatMs = (60000 / bpm).round();
      final holes = activeHoles;
      final pat = pattern;
      // 每一拍要冒的洞（不會連續同一個洞）
      final targets = <int>[];
      for (int k = 0; k < beatsPerRound; k++) {
        int h;
        do {
          h = holes[rnd.nextInt(holes.length)];
        } while (targets.isNotEmpty && h == targets.last && holes.length > 1);
        targets.add(h);
      }
      final kinds = List.generate(beatsPerRound, (_) => rnd.nextInt(4));
      setState(() {
        phase = 'count';
        say = '第 $round 回，先聽節拍：預備——';
        upHole = warnHole = null;
      });
      Feel.say(g, '第 $round 回，先聽節拍');
      await wait(1800);
      if (!alive) return;
      // 先數 4 拍讓長者抓到速度；最後一拍，第一隻地鼠的洞口先露出帽子
      for (int k = 0; k < 4 && alive; k++) {
        _beat();
        setState(() {
          countdown = 4 - k;
          if (k == 3 && pat[0] == 1) {
            warnHole = targets[0];
            warnKind = kinds[0];
          }
        });
        nextBeatAt = clock.now.add(Duration(milliseconds: beatMs));
        await wait(beatMs);
      }
      if (!alive) return;
      setState(() {
        phase = 'play';
        say = '咚一聲就打！';
      });
      int rHits = 0, rPops = 0;
      for (int k = 0; k < beatsPerRound && alive; k++) {
        beatAt = clock.now;
        nextBeatAt = beatAt!.add(Duration(milliseconds: beatMs));
        _beat();
        final hasNext = k + 1 < beatsPerRound && pat[k + 1] == 1;
        setState(() {
          burst = null;
          whacked = false;
          upHole = pat[k] == 1 ? targets[k] : null;
          upKind = kinds[k];
          warnHole = hasNext ? targets[k + 1] : null;
          warnKind = hasNext ? kinds[k + 1] : 0;
        });
        final before = hits;
        if (upHole != null) {
          pops++;
          rPops++;
          if (earlyHole == upHole) _hit(early: true); // 鼓聲前一點點就先打到了
        }
        earlyHole = null;
        final upMs = (beatMs * stay).round();
        await wait(upMs);
        if (!alive) return;
        rHits += hits - before;
        setState(() => upHole = null);
        await wait(beatMs - upMs);
      }
      if (!alive) return;
      // 這一回的表現決定難度：75% 以上算對（連對 3 回升級）；不到一半降一級；中間不變
      final rate = rPops == 0 ? 1.0 : rHits / rPops;
      String msg = rate >= .75 ? '這一回打到 $rHits／$rPops 隻，好厲害！' : (rate >= .5 ? '打到 $rHits／$rPops 隻，很不錯！' : '打到 $rHits／$rPops 隻，沒關係，慢慢來。');
      int change = 0;
      if (rate >= .75) change = Adaptive.answer('mole', correct: true, maxLevel: 5);
      if (rate < .5) change = Adaptive.answer('mole', correct: false, maxLevel: 5);
      if (change > 0) msg = '$msg 下一回節拍快一點囉！';
      if (change < 0) msg = '$msg 下一回我們放慢一點。';
      setState(() {
        upHole = warnHole = null;
        say = msg;
      });
      Feel.say(g, msg);
      await wait(2400);
    }
    if (!alive) return;
    final hitPct = pops == 0 ? 0 : (hits * 100 / pops).round();
    final beatPct = hits == 0 ? 0 : (onBeat * 100 / hits).round();
    final avgRt = reaction.isEmpty ? 0.0 : reaction.reduce((a, b) => a + b) / reaction.length;
    showResult(widget.game, 'mole', '打地鼠完成！', [
      ['打到地鼠', '$hits／$pops 隻'],
      ['跟上節拍', hits == 0 ? '—' : '$beatPct%'],
      ['平均反應', reaction.isEmpty ? '—' : '${avgRt.toStringAsFixed(2)} 秒'],
      ['速度', '每分鐘 $bpm 拍（第 $lv 級）'],
    ], {
      'acc': hitPct,
      'beat': beatPct,
      'rt': double.parse(avgRt.toStringAsFixed(2)),
      'level': lv
    }, (p) {
      if (p == null) return '第一次的紀錄，下次可以跟今天比一比！';
      if (hitPct > (p['acc'] as num? ?? 0)) return '打到的比上次多了 ${hitPct - (p['acc'] as num).round()}%！';
      if (beatPct > (p['beat'] as num? ?? 0)) return '節拍比上次準了 ${beatPct - (p['beat'] as num).round()}%！';
      return '跟上次差不多，每天練習都算數！';
    });
  }

  void _hit({bool early = false}) {
    final rt = early ? 0.0 : clock.now.difference(beatAt!).inMilliseconds / 1000;
    final ok = early || rt <= .3; // 鼓聲前後 0.3 秒內算「跟上節拍」
    hits++;
    if (ok) onBeat++;
    if (!early) reaction.add(rt);
    Feel.sfx(widget.game, 'whack');
    setState(() {
      whacked = true;
      burst = ok ? '剛好！' : '打到了！';
    });
  }

  void onHole(int i) {
    if (phase != 'play') return;
    if (upHole == i && !whacked) {
      _hit();
      return;
    }
    // 下一拍的洞：鼓聲前 0.3 秒內先打，也算準時
    if (warnHole == i && nextBeatAt != null && nextBeatAt!.difference(clock.now).inMilliseconds <= 300) {
      earlyHole = i;
    }
  }

  Widget hole(int i) {
    final g = widget.game;
    final active = activeHoles.contains(i);
    final up = upHole == i;
    final warn = warnHole == i && !up;
    final kind = up ? upKind : warnKind;
    return Opacity(
      opacity: active ? 1 : .35,
      child: GestureDetector(
        onTap: () => onHole(i),
        child: Container(
          width: 150,
          height: 124,
          decoration: BoxDecoration(
            color: C.card,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: warn ? C.gold : C.border, width: warn ? 5 : 3),
          ),
          child: Stack(alignment: Alignment.bottomCenter, children: [
            Positioned(
              bottom: 14,
              child: Container(width: 118, height: 36, decoration: BoxDecoration(color: const Color(0xFF6B4A2F), borderRadius: BorderRadius.circular(60))),
            ),
            // 地鼠：冒出來／先露出帽子提醒／躲起來
            AnimatedPositioned(
              duration: const Duration(milliseconds: 140),
              bottom: up ? 20 : (warn ? -40 : -96),
              child: AnimatedScale(
                scale: whacked && up ? .8 : 1,
                duration: const Duration(milliseconds: 120),
                child: Mole(kind, size: 88),
              ),
            ),
            if (up && burst != null)
              Positioned(top: 4, child: Text(burst!, style: ts(g, 26, w: FontWeight.w900, color: burst == '剛好！' ? C.good : C.gold))),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final g = widget.game;
    return Scene(
      child: Stack(children: [
        TopBar(g, '節奏打地鼠', clock: clock, howToKey: 'mole', howTo: const ['先聽「咚、咚」的鼓聲，跟著數 4 拍。', '洞口先露出帽子，就準備好。', '「咚」一聲地鼠冒出來，就點牠！'], sub: phase == 'intro' ? null : '第 $round／$rounds 回・打到 $hits 隻', onHome: () {
          alive = false;
          HubStore.queue = [];
          goHub(g);
        }),
        // 左側：鼓（跟著節拍跳）＋難度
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
                    AnimatedScale(
                      scale: flash ? 1.15 : 1,
                      duration: const Duration(milliseconds: 90),
                      child: Container(
                        width: 116,
                        height: 116,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: flash ? C.accent : const Color(0xFFB8432F),
                          border: Border.all(color: C.border, width: 6),
                          boxShadow: const [BoxShadow(color: C.border, offset: Offset(0, 6))],
                        ),
                        child: Text(phase == 'count' && countdown > 0 ? '$countdown' : '咚', style: const TextStyle(fontSize: 54, fontWeight: FontWeight.w900, color: C.card, fontFamily: 'Noto Serif TC')),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text('難度 第 $lv 級', style: ts(g, 24, w: FontWeight.w700)),
                    Text('$bpm 拍／分・${activeHoles.length} 個洞', style: ts(g, 20, color: C.muted)),
                    Text('沒打到也沒關係', style: ts(g, 20, color: C.muted)),
                  ]),
                ),
              ),
              const SizedBox(height: 16),
              if (phase == 'intro')
                BigBtn(g, '開始', primary: true, width: 330, height: 84, size: 34, onTap: () {
                  setState(() => phase = 'count');
                  play();
                }),
            ]),
          ),
        ),
        // 右側：九個洞（這一級用不到的洞變淡）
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
