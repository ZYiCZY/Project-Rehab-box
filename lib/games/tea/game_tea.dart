// 【負責人：洪偉晟】
// 新增：泡茶——幫客人倒茶（老師 10/1：手機加茶壺把手，用陀螺儀模擬倒水、測手抖）
import 'dart:async';
import 'package:mystore/core/avatar_images.dart';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:mystore/main_game.dart';
import 'package:mystore/core/device_input.dart';
import 'package:mystore/home/hub_menu.dart';
import 'package:mystore/core/hub_store.dart';
import 'package:mystore/core/adaptive.dart';
import 'package:mystore/core/ui.dart';
import 'package:mystore/core/feel.dart';

class GameTea extends StatefulWidget {
  final MyStoreGame game;
  const GameTea({super.key, required this.game});
  @override
  State<GameTea> createState() => _GameTeaState();
}

class _GameTeaState extends State<GameTea> {
  final clock = ActivityClock();
  // 客人稱呼跟著使用者選的頭像／陪練走：第三杯是長者自己的稱呼與頭像，
  // 稱呼與頭像對齊；鄰居是年輕叔叔圖。
  List<List<Object>> get cups => [
        [HubStore.companionLabel, '半杯就好', .5, HubStore.companionAsset(0)],
        ['鄰居叔叔', '八分滿', .8, 'lib/assets/images/avatar_7.png'],
        [HubStore.profileName ?? '阿姨', '多一點點', .65, HubStore.profileFace ?? 'lib/assets/images/avatar_2.png'],
      ];
  int cup = 0;
  String phase = 'intro'; // intro / connecting / pour / done
  bool useSlider = false;
  double angle = 0, sensorAngle = 0, sliderAngle = 0;
  double fill = 0, jitter = 0, prevA = 0;
  double jitSum = 0;
  int jitN = 0, spill = 0;
  bool pouring = false;
  double still = 0;
  Timer? loop;
  late DateTime last;
  String say = '把手機橫拿，像拿茶壺一樣，慢慢往前傾斜倒茶。倒到杯子上的線就把手機轉回來。';
  final results = <Map<String, double>>[];
  // 難度＝倒到線的容許誤差（第 1 級最寬鬆 ±12%，第 5 級 ±4%）。
  // 依報告的統一規則（core/adaptive.dart）：答錯降一級、連續答對三次升一級。
  static const tolerance = {1: .12, 2: .10, 3: .08, 4: .06, 5: .04};
  int get level => Adaptive.level('tea').clamp(1, 5).toInt();
  double get tol => tolerance[level]!;
  final rnd = Random();

  @override
  void initState() {
    super.initState();
    Adaptive.resetStreak('tea');
    Feel.say(widget.game, say);
  }

  @override
  void dispose() {
    clock.dispose();
    loop?.cancel();
    DeviceInput.stopTilt();
    super.dispose();
  }

  Future<void> start() async {
    setState(() {
      phase = 'connecting';
      say = '正在連接手機的傾斜感測…';
    });
    final ok = await DeviceInput.startTilt((a) => sensorAngle = a);
    if (!mounted) return;
    useSlider = !ok;
    say = ok ? '慢慢傾斜手機倒茶～手越穩，茶面越平靜。' : '手機版可直接傾斜倒茶；這台裝置請拖動右邊的滑桿往上推來倒茶，一樣能練習手部穩定！';
    nextCup();
  }

  void nextCup() {
    fill = 0;
    jitter = 0;
    jitSum = 0;
    jitN = 0;
    spill = 0;
    pouring = false;
    still = 0;
    sliderAngle = 0;
    setState(() => phase = 'pour');
    last = clock.now;
    loop?.cancel();
    loop = Timer.periodic(const Duration(milliseconds: 16), (_) => tick());
  }

  void tick() {
    if (clock.paused) return;
    final now = clock.now;
    final dt = min(.05, now.difference(last).inMilliseconds / 1000);
    last = now;
    final rawA = useSlider ? sliderAngle : sensorAngle;
    final a = angle * .75 + rawA * .25; // 感測平滑防抖
    final speed = (a - prevA).abs() / max(dt, .001);
    prevA = a;
    jitter = jitter * .9 + min(speed, 200) * .1;
    final flow = max(0.0, (a - (pouring ? 20 : 28)) / 45); // hysteresis：開始倒28°、停倒20°不閃爍
    if (flow > 0) {
      pouring = true;
      fill += flow * dt * .22;
      jitSum += jitter;
      jitN++;
    }
    if (fill > 1) {
      fill = 1;
      spill++;
    }
    still = (pouring && flow == 0) ? still + dt : 0;
    setState(() => angle = a);
    if (pouring && still > 1) {
      // 最低水量才結算：不小心碰一下、杯子還很空時不算倒完，繼續倒。
      final target = cups[cup][2] as double;
      if (fill < target * .5) {
        pouring = false;
        still = 0;
        setState(() => say = '還沒倒夠喔，慢慢傾斜，再多倒一點。');
      } else {
        judge();
      }
    }
  }

  Future<void> judge() async {
    loop?.cancel();
    final target = cups[cup][2] as double;
    final err = (fill - target).abs();
    final steady = max(0, 100 - (jitN == 0 ? 0 : jitSum / jitN) * 1.2).roundToDouble();
    final ok = err < tol;
    results.add({'err': err, 'steady': steady, 'spill': spill.toDouble(), 'ok': ok ? 1 : 0, 'level': level.toDouble()});
    final change = Adaptive.answer('tea', correct: ok, maxLevel: 5);
    setState(() {
      phase = 'judge';
      say = ok ? '剛剛好！${cups[cup][0]}說謝謝～' : (fill > target ? '多倒了一點，沒關係，下一杯慢一點' : '少了一點點，下一杯可以再多倒一些');
      if (change > 0) say += '　升到第 $level 級，線要倒得更準喔！';
      if (change < 0) say += '　我們放寬一點，回到第 $level 級。';
    });
    await clock.wait(const Duration(milliseconds: 1800));
    if (!mounted) return;
    cup++;
    if (cup < cups.length) {
      DeviceInput.stopTilt();
      if (!useSlider) await DeviceInput.startTilt((a) => sensorAngle = a); // 重新歸零
      setState(() => say = '下一位客人：${cups[cup][0]}要「${cups[cup][1]}」');
      nextCup();
      return;
    }
    DeviceInput.stopTilt();
    final good = results.where((r) => r['ok'] == 1).length;
    final st = (results.map((r) => r['steady']!).reduce((a, b) => a + b) / results.length).round();
    showResult(widget.game, 'tea', '茶都倒好了！', [
      ['倒得剛好', '$good／${results.length} 杯'],
      // 「估計」標在說明和操作方式裡；上面那行講評保持短，結果頁才放得下
      ['手的穩定度（估計）', '$st 分'],
      ['難度', '第 $level 級・容許 ±${(tol * 100).round()}%'],
      ['操作方式', useSlider ? '滑桿（替代估計）' : '手機傾斜'],
    ], {
      'good': good,
      'steady': st,
      'slider': useSlider,
      'steadyNote': '示範估計（傾斜角速度換算），無文獻/預試依據',
      'adaptive': 'adaptive_tolerance_v1', // 3 杯目標 50/80/65%，容許誤差依等級調整（答錯降一級、連對三次升一級）
      'level': level,
      'results': [for (final r in results) {'err': r['err'], 'ok': r['ok'] == 1, 'level': r['level']}],
      'estimated': useSlider
    }, (p) {
      const note = '';
      if (p == null) return '這是第一次的紀錄，下次可以跟今天比一比！';
      if (st > (p['steady'] ?? 0)) return '手比上次穩了 ${st - (p['steady'] as int)} 分！$note';
      return (st == p['steady'] ? '跟上次一樣穩！' : '今天手比較累，休息一下也很好。') + note;
    });
  }

  @override
  Widget build(BuildContext context) {
    final g = widget.game;
    final c = cup.clamp(0, cups.length - 1);
    return Scene(
      child: Stack(children: [
        TopBar(g, '泡茶', clock: clock, howToKey: 'tea', howTo: const ['把手機橫拿，像拿茶壺一樣。', '慢慢往前傾斜，把茶倒到杯子上的那條線。', '倒到線就把手機轉回來。手越穩，茶面越平。'], sub: phase == 'intro' ? null : '第 ${c + 1}／3 杯', onHome: () {
          HubStore.queue = [];
          goHub(g);
        }),
        // 左：客人
        Positioned(
          left: 24,
          top: 98,
          child: Panel(
            child: SizedBox(
              width: 220,
              height: 290,
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                avatarImage(cups[c][3] as String, height: 140),
                Text(cups[c][0] as String, style: ts(g, 28, w: FontWeight.w900)),
                // 「要」單獨一行，杯量放大一行，220 寬才不會把「好」」擠到第三行
                Text('要', style: ts(g, 22, color: C.muted)),
                FittedBox(fit: BoxFit.scaleDown, child: Text('「${cups[c][1]}」', maxLines: 1, style: ts(g, 28, w: FontWeight.w900, color: C.accent))),
              ]),
            ),
          ),
        ),
        // 中：茶壺與杯子
        Positioned(
          left: 280,
          top: 98,
          child: Container(
            width: useSlider ? 560 : 680,
            height: 380,
            decoration: BoxDecoration(color: const Color(0xFFF8EFE1), borderRadius: BorderRadius.circular(26), border: Border.all(color: C.border, width: 3)),
            child: _TeaScene(angle: angle, fill: fill, target: cups[c][2] as double, jitter: jitter, t: clock.now.millisecondsSinceEpoch / 1000),
          ),
        ),
        // 右：滑桿（沒有感測器時）
        if (useSlider && phase != 'intro')
          Positioned(
            left: 862,
            top: 98,
            child: Column(children: [
              Text('倒茶', style: ts(g, 24, w: FontWeight.w700)),
              SizedBox(
                height: 330,
                width: 110,
                child: RotatedBox(
                  quarterTurns: 3,
                  child: SliderTheme(
                    data: SliderTheme.of(context).copyWith(trackHeight: 22, thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 26), activeTrackColor: C.accent, thumbColor: C.accent),
                    child: Slider(value: sliderAngle, min: 0, max: 90, onChanged: phase == 'pour' ? (v) => sliderAngle = v : null),
                  ),
                ),
              ),
            ]),
          ),
        if (phase == 'intro')
          Positioned(left: 24, top: 404, child: BigBtn(g, '開始倒茶', primary: true, width: 244, height: 80, size: 32, onTap: start)),
        Positioned(left: 24, right: 24, bottom: 20, child: Talk(g, say, face: HubStore.companionAsset(1))),
      ]),
    );
  }
}

/// 水彩茶壺＋茶杯（透明去背圖），茶水位/目標線/水流依量測值即時畫
class _TeaScene extends StatelessWidget {
  final double angle, fill, target, jitter, t;
  const _TeaScene({required this.angle, required this.fill, required this.target, required this.jitter, required this.t});
  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (_, box) {
        final w = box.maxWidth, h = box.maxHeight;
        final cupW = 250.0, cupRight = 46.0, cupBottom = 26.0;
        final cupCx = w - cupRight - cupW / 2;
        // 杯內茶面：fill 0→杯底附近，1→杯口
        final teaBottom = cupBottom + 62 + fill * 118; // 側面玻璃杯：茶面在杯內上升
        final targetBottom = cupBottom + 62 + target * 118;
        return Stack(clipBehavior: Clip.none, children: [
          Positioned(left: 0, right: 0, bottom: 0, height: 44, child: Container(color: const Color(0xFFE8D5B8))),
          // 杯內茶水（梯形，隨 fill 上升）畫在玻璃杯後面透出來
          Positioned(left: cupCx - 82, bottom: cupBottom + 52, child: CustomPaint(size: const Size(164, 132), painter: _TeaFillPainter(fill))),
          // 側面玻璃茶杯
          Positioned(right: cupRight, bottom: cupBottom, child: avatarImage('lib/assets/images/tea_cup.png', width: cupW, height: 220)),
          // 目標線
          Positioned(left: cupCx - 96, bottom: targetBottom + 12, child: CustomPaint(size: const Size(192, 4), painter: _DashPainter())),
          Positioned(left: cupCx - 96, bottom: targetBottom + 22, child: Text('倒到這裡 ${(fill*100).round()}%', style: TextStyle(fontFamily: 'Noto Sans TC', color: C.accent, fontSize: 22, fontWeight: FontWeight.w900))),
          // 水流
          if (angle > 25) Positioned.fill(child: CustomPaint(painter: _StreamPainter(angle, cupCx, h - teaBottom - 10))),
          // 茶壺（隨傾斜角轉動）
          Positioned(left: 26, top: 44, child: Transform.rotate(angle: angle * pi / 180 * .55, alignment: const Alignment(.25, 0), child: avatarImage('lib/assets/images/tea_pot.png', width: 330, height: 250))),
          Positioned(left: 16, bottom: 8, child: Text('傾斜 ${angle.round()}°', style: const TextStyle(fontFamily: 'Noto Sans TC', color: C.muted, fontSize: 22))),
        ]);
      });
}

class _DashPainter extends CustomPainter {
  @override
  void paint(Canvas c, Size s) {
    final p = Paint()..color = C.accent..strokeWidth = 4;
    for (double x = 0; x < s.width; x += 18) c.drawLine(Offset(x, 2), Offset(x + 10, 2), p);
  }
  @override
  bool shouldRepaint(covariant CustomPainter o) => false;
}

class _StreamPainter extends CustomPainter {
  final double angle, cupCx, teaY;
  _StreamPainter(this.angle, this.cupCx, this.teaY);
  @override
  void paint(Canvas c, Size s) {
    final sx = 348.0, sy = 152.0; // 對齊茶壺壺嘴（壺 left26+寬330）
    final stream = Path()..moveTo(sx, sy)..quadraticBezierTo(sx + 70, sy + 26, cupCx, teaY);
    c.drawPath(stream, Paint()..color = const Color(0xFFB9782F)..style = PaintingStyle.stroke..strokeCap = StrokeCap.round..strokeWidth = min(11, (angle - 25) / 4 + 3));
  }
  @override
  bool shouldRepaint(covariant CustomPainter o) => true;
}

class _TeaFillPainter extends CustomPainter {
  final double fill;
  _TeaFillPainter(this.fill);
  @override
  void paint(Canvas c, Size s) {
    if (fill <= .01) return;
    final f = fill.clamp(0.0, 1.0).toDouble();
    final topY = s.height - f * (s.height - 14);
    final inset = 18 + (1 - f) * 22;
    final path = Path()
      ..moveTo(inset, topY)
      ..lineTo(s.width - inset, topY)
      ..lineTo(s.width - 34, s.height)
      ..lineTo(34, s.height)
      ..close();
    c.drawPath(path, Paint()..color = const Color(0xD9C47A1E));
    c.drawOval(Rect.fromLTWH(inset, topY - 7, s.width - inset * 2, 14), Paint()..color = const Color(0xFFE8A83E));
  }
  @override
  bool shouldRepaint(covariant _TeaFillPainter o) => o.fill != fill;
}
