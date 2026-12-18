// 【負責人：陳佳彤】
// 新增：三球呼吸（老師 10/1：手機版吐氣訓練，第一、二、三條依序升起）
// 關卡照三球呼吸（Respiron 式三球裝置）的使用說明：第 1 顆到頂 → 第 2 顆半高 → 第 2 顆到頂 → 第 3 顆到頂
import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:mystore/main_game.dart';
import 'package:mystore/core/device_input.dart';
import 'package:mystore/home/hub_menu.dart';
import 'package:mystore/core/hub_store.dart';
import 'package:mystore/core/ui.dart';

class GameBreath extends StatefulWidget {
  final MyStoreGame game;
  const GameBreath({super.key, required this.game});
  @override
  State<GameBreath> createState() => _GameBreathState();
}

class _GameBreathState extends State<GameBreath> {
  final clock = ActivityClock(onPaused: DeviceInput.pauseMic);
  static const levels = [
    [0, 1.0, '讓第 1 顆球升到頂，撐住 3 秒'],
    [1, .5, '讓第 2 顆球升到一半，撐住 3 秒'],
    [1, 1.0, '讓第 2 顆球升到頂，撐住 3 秒'],
    [2, 1.0, '讓第 3 顆球升到頂，撐住 3 秒'],
  ];
  static const th = [.12, .4, .68]; // 三顆球開始升起的吐氣強度
  static const colors = [Color(0xFFD94A3B), Color(0xFFE3A72F), Color(0xFF3F8BD0)];
  late int lv = ((HubStore.level['breath'] ?? 1) - 1).clamp(0, 3);
  String phase = 'intro'; // intro / in / out
  bool mic = false, holding = false;
  double flow = 0, holdFlow = 0, hold = 0, exh = 0, best = 0, phaseT = 0;
  int reps = 0, done = 0;
  Timer? loop;
  late DateTime last;
  String say = '噘起嘴，對著手機下方的麥克風慢慢、長長地吐氣，球就會升起來。';
  final rnd = Random();

  @override
  void dispose() {
    clock.dispose();
    loop?.cancel();
    DeviceInput.stopMic();
    super.dispose();
  }

  double ballH(int i) => ((flow - th[i]) / .22).clamp(0, 1).toDouble();

  bool connecting = false;
  Future<void> start() async {
    if (connecting || phase != 'intro') return;
    connecting = true;
    setState(() => say = '安靜一下，正在聽環境的聲音…');
    mic = await DeviceInput.startMic();
    connecting = false;
    if (!mounted) { DeviceInput.stopMic(); return; }
    if (clock.paused) DeviceInput.pauseMic(true);
    say = mic ? '先慢慢吸氣，看到「吐氣」再噘嘴慢慢吐～' : '這台裝置拿不到麥克風，先用下面的「按住＝吐氣」按鈕體驗。秒數會標示為替代操作估計，不是麥克風量測。';
    phase = 'in';
    phaseT = 0;
    last = clock.now;
    loop = Timer.periodic(const Duration(milliseconds: 33), (_) => tick());
    setState(() {});
  }

  void tick() {
    if (clock.paused) return;
    final now = clock.now;
    final dt = now.difference(last).inMilliseconds / 1000;
    last = now;
    phaseT += dt;
    double raw;
    if (mic) {
      raw = DeviceInput.micLevel();
    } else {
      holdFlow += (holding ? (.95 - holdFlow) * 1.6 : -holdFlow * 4) * dt;
      raw = holdFlow + (holding ? (rnd.nextDouble() - .5) * .05 : 0);
    }
    flow = flow * .8 + min(1.2, raw) * .2;
    if (phase == 'in') {
      flow = 0;
      if (phaseT >= 4) {
        phase = 'out';
        phaseT = 0;
        hold = 0;
        exh = 0;
      }
    } else if (phase == 'out') {
      final target = levels[lv];
      final h = ballH(target[0] as int);
      if (flow > th[0]) exh += dt;
      hold = h >= (target[1] as double) - .05 ? hold + dt : max(0, hold - dt * .5);
      if (hold >= 3 || phaseT >= 10) {
        reps++;
        best = max(best, exh);
        final ok = hold >= 3;
        if (ok) done++;
        say = (ok ? '做到了！這次吐氣 ${exh.toStringAsFixed(1)} 秒' : '吐了 ${exh.toStringAsFixed(1)} 秒，下次再慢一點、長一點') + (mic ? '' : '（替代操作估計）');
        if (ok && done % 2 == 0 && lv < 3) {
          lv++;
          HubStore.level['breath'] = lv + 1;
          say += '，升到下一關！';
        }
        if (reps >= 5) {
          finish();
          return;
        }
        phase = 'in';
        phaseT = 0;
      }
    }
    setState(() {});
  }

  void finish() {
    loop?.cancel();
    DeviceInput.stopMic();
    final b = double.parse(best.toStringAsFixed(1));
    showResult(widget.game, 'breath', '呼吸練習完成！', [
      ['完成次數', '$done／$reps 次'],
      ['最長吐氣', mic ? '$b 秒' : '$b 秒（替代操作估計）'],
      ['到達關卡', '第 ${lv + 1} 關'],
      ['操作方式', mic ? '麥克風' : '按鈕（替代操作估計）'],
    ], {
      'best': b,
      'lv': lv + 1,
      'mic': mic,
      'estimated': !mic
    }, (p) {
      final note = mic ? '' : '（替代操作估計，不是麥克風量測）';
      if (p == null) return '第一次的紀錄，下次可以跟今天比一比！$note';
      final pb = (p['best'] as num).toDouble();
      if (b > pb) return '比上次多吐了 ${(b - pb).toStringAsFixed(1)} 秒！$note';
      return '跟上次差不多，每次練習都算數！$note';
    });
  }

  Widget tube(int i) {
    final target = levels[lv];
    final isT = target[0] == i;
    return Container(
      width: 96,
      height: 330,
      margin: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [Color(0xFFEEF6FB), Colors.white, Color(0xFFEEF6FB)]),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(48), bottom: Radius.circular(18)),
        border: Border.all(color: isT ? C.accent : const Color(0xFF8FB3C9), width: isT ? 6 : 4),
      ),
      child: Stack(alignment: Alignment.bottomCenter, children: [
        if (isT) Positioned(bottom: 8 + (target[1] as double) * 250 + 30, left: 0, right: 0, child: Container(height: 4, color: C.accent)),
        AnimatedPositioned(
          duration: const Duration(milliseconds: 90),
          bottom: 8 + ballH(i) * 250,
          child: Container(
            width: 68,
            height: 68,
            decoration: BoxDecoration(color: colors[i], shape: BoxShape.circle, boxShadow: const [BoxShadow(color: Colors.black26, offset: Offset(-3, -4), blurRadius: 0, spreadRadius: -4)]),
          ),
        ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final g = widget.game;
    final big = phase == 'in'
        ? '慢慢吸氣… ${max(1, (4 - phaseT).ceil())}'
        : phase == 'out'
            ? (hold > 0 ? '撐住！ ${min(3.0, hold).toStringAsFixed(1)} 秒' : '噘嘴，慢慢吐氣～')
            : '準備好了嗎？';
    return Scene(
      child: Stack(children: [
        TopBar(g, '三球呼吸', clock: clock, onPause: () { holding = false; holdFlow = 0; }, howToKey: 'breath', howTo: const ['噘起嘴，對著手機下方的麥克風。', '慢慢、長長地吐氣，球就會升起來。', '照畫面的提示吸氣、吐氣，一關一關練。'], sub: '第 ${lv + 1}／4 關・第 ${min(reps + 1, 5)}／5 次', onHome: () {
          HubStore.queue = [];
          goHub(g);
        }),
        Positioned(left: 40, top: 100, child: Row(children: [for (int i = 0; i < 3; i++) tube(i)])),
        Positioned(
          left: 470,
          top: 100,
          child: SizedBox(
            width: 500,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Panel(
                child: SizedBox(
                  width: 456,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('這一關', style: ts(g, 22, color: C.muted)),
                    Text(levels[lv][2] as String, style: ts(g, 28, w: FontWeight.w900)),
                    const SizedBox(height: 12),
                    Text(big, style: ts(g, 40, w: FontWeight.w900, color: phase == 'out' ? C.water : C.text)),
                    const SizedBox(height: 10),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: LinearProgressIndicator(value: (flow / 1.2).clamp(0, 1), minHeight: 22, color: C.water, backgroundColor: C.wall),
                    ),
                    const SizedBox(height: 6),
                    Text('最長吐氣 ${best.toStringAsFixed(1)} 秒', style: ts(g, 22, color: C.muted)),
                  ]),
                ),
              ),
              const SizedBox(height: 16),
              if (phase == 'intro') BigBtn(g, '開始', primary: true, width: 500, height: 84, size: 34, onTap: start),
              if (phase != 'intro' && !mic)
                Listener(
                  onPointerDown: (_) => holding = true,
                  onPointerUp: (_) => holding = false,
                  onPointerCancel: (_) => holding = false,
                  child: Container(
                    width: 500,
                    height: 90,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: holding ? C.water : C.card, borderRadius: BorderRadius.circular(22), border: Border.all(color: holding ? C.water : C.border, width: 3)),
                    child: Text('按住＝吐氣', style: ts(g, 32, w: FontWeight.w900, color: holding ? Colors.white : C.text)),
                  ),
                ),
            ]),
          ),
        ),
        Positioned(left: 24, right: 24, bottom: 20, child: Talk(g, say, face: HubStore.companionAsset(1))),
      ]),
    );
  }
}
