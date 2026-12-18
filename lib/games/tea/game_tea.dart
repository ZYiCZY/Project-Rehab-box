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
import 'package:mystore/core/ui.dart';

class GameTea extends StatefulWidget {
  final MyStoreGame game;
  const GameTea({super.key, required this.game});
  @override
  State<GameTea> createState() => _GameTeaState();
}

class _GameTeaState extends State<GameTea> {
  final clock = ActivityClock();
  // 客人稱呼跟著使用者選的頭像／陪練走：第三杯是長者自己的稱呼與頭像，
  // 不再寫死「阿公」跟阿嬤的頭像對不上；鄰居圖是戴帽的叔叔。
  List<List<Object>> get cups => [
        [HubStore.companionLabel, '半杯就好', .5, HubStore.companionAsset(0)],
        ['鄰居叔叔', '八分滿', .8, 'lib/assets/images/neighbor_0.png'],
        [HubStore.profileName ?? '阿姨', '多一點點', .65, HubStore.profileFace ?? 'lib/assets/images/grandma_0.png'],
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
  final rnd = Random();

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
    say = ok ? '慢慢傾斜手機倒茶～手越穩，茶面越平靜。' : '這台裝置拿不到傾斜感測，先用右邊的滑桿往上推來倒茶。分數會標示為替代操作估計，不是感測器量測。';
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
    final a = useSlider ? sliderAngle : sensorAngle;
    final speed = (a - prevA).abs() / max(dt, .001);
    prevA = a;
    jitter = jitter * .9 + min(speed, 200) * .1;
    final flow = max(0.0, (a - 25) / 45);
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
    results.add({'err': err, 'steady': steady, 'spill': spill.toDouble()});
    setState(() {
      phase = 'judge';
      say = err < .08 ? '剛剛好！${cups[cup][0]}說謝謝～' : (fill > target ? '多倒了一點，沒關係，下一杯慢一點' : '少了一點點，下一杯可以再多倒一些');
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
    final good = results.where((r) => r['err']! < .08).length;
    final st = (results.map((r) => r['steady']!).reduce((a, b) => a + b) / results.length).round();
    showResult(widget.game, 'tea', '茶都倒好了！', [
      ['倒得剛好', '$good／${results.length} 杯'],
      // 「估計」標在說明和操作方式裡；上面那行講評保持短，結果頁才放得下
      ['手的穩定度（估計）', '$st 分'],
      ['溢出', results.any((r) => r['spill']! > 0) ? '有一點' : '沒有'],
      ['操作方式', useSlider ? '滑桿（替代估計）' : '手機傾斜'],
    ], {
      'good': good,
      'steady': st,
      'slider': useSlider,
      'steadyNote': '示範估計（傾斜角速度換算），無文獻/預試依據',
      'adaptive': 'none_fixed_targets', // 3 杯固定 50/80/65%，未依表現調整；報告勿寫每款都自適應
      'estimated': useSlider
    }, (p) {
      const note = '';
      if (p == null) return '下次可以跟今天比一比！';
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
            child: CustomPaint(painter: _TeaPainter(angle, fill, cups[c][2] as double, jitter, clock.now.millisecondsSinceEpoch / 1000)),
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

class _TeaPainter extends CustomPainter {
  final double angle, fill, target, jitter, t;
  _TeaPainter(this.angle, this.fill, this.target, this.jitter, this.t);
  @override
  void paint(Canvas c, Size s) {
    final h = s.height;
    c.drawRect(Rect.fromLTWH(0, h - 40, s.width, 40), Paint()..color = const Color(0xFFE8D5B8));
    // 杯子
    final cx = s.width - 270.0, cw = 140.0, ch = 170.0, cy = h - 40 - ch;
    final cupPath = Path()
      ..moveTo(cx, cy)
      ..lineTo(cx + cw, cy)
      ..lineTo(cx + cw - 14, cy + ch)
      ..lineTo(cx + 14, cy + ch)
      ..close();
    c.drawPath(cupPath, Paint()..color = Colors.white);
    c.save();
    c.clipPath(cupPath);
    final lvl = cy + ch - ch * fill;
    final amp = min(10.0, jitter / 12);
    final tea = Path()..moveTo(cx, lvl);
    for (double i = 0; i <= cw; i += 6) {
      tea.lineTo(cx + i, lvl + sin(i / 9 + t * 11) * amp);
    }
    tea
      ..lineTo(cx + cw, cy + ch)
      ..lineTo(cx, cy + ch)
      ..close();
    c.drawPath(tea, Paint()..color = const Color(0xFFB9782F));
    c.restore();
    c.drawPath(cupPath, Paint()
      ..color = const Color(0xFF4A3222)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5);
    // 目標線
    final ty = cy + ch - ch * target;
    final dash = Paint()
      ..color = C.accent
      ..strokeWidth = 4;
    for (double x = cx - 18; x < cx + cw + 18; x += 18) {
      c.drawLine(Offset(x, ty), Offset(x + 10, ty), dash);
    }
    final tp = TextPainter(text: const TextSpan(text: '倒到這裡', style: TextStyle(fontFamily: 'Noto Sans TC', color: C.accent, fontSize: 24, fontWeight: FontWeight.w900)), textDirection: TextDirection.ltr)..layout();
    tp.paint(c, Offset(cx + cw + 14, ty - 16));
    // 茶壺
    c.save();
    c.translate(150, 130);
    c.scale(.75);
    c.rotate(angle * pi / 180);
    final pot = Paint()..color = const Color(0xFF3F6FA0);
    final line = Paint()
      ..color = const Color(0xFF2C4F73)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5;
    final spout = Path()
      ..moveTo(70, -10)
      ..quadraticBezierTo(120, -20, 142, -52)
      ..lineTo(152, -44)
      ..quadraticBezierTo(128, 0, 76, 16)
      ..close();
    c.drawPath(spout, pot);
    c.drawPath(spout, line);
    c.drawArc(Rect.fromCircle(center: const Offset(-92, 0), radius: 32), pi * .5, pi, false, Paint()
      ..color = const Color(0xFF2C4F73)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 12);
    c.drawOval(Rect.fromCenter(center: Offset.zero, width: 170, height: 130), pot);
    c.drawOval(Rect.fromCenter(center: Offset.zero, width: 170, height: 130), line);
    c.drawRect(const Rect.fromLTWH(-22, -78, 44, 14), Paint()..color = const Color(0xFF2C4F73));
    c.drawCircle(const Offset(0, -82), 9, Paint()..color = const Color(0xFF2C4F73));
    c.drawCircle(const Offset(-24, -8), 11, Paint()..color = Colors.white);
    c.drawCircle(const Offset(22, 18), 8, Paint()..color = Colors.white);
    c.restore();
    // 茶水
    if (angle > 25) {
      final r = angle * pi / 180;
      final sx = 150 + (cos(r) * 147 - sin(r) * -48) * .75, sy = 130 + (sin(r) * 147 + cos(r) * -48) * .75;
      final stream = Path()
        ..moveTo(sx, sy)
        ..quadraticBezierTo(sx + 50, sy + 20, cx + cw / 2, max(lvl, cy));
      c.drawPath(stream, Paint()
        ..color = const Color(0xFFB9782F)
        ..style = PaintingStyle.stroke
        ..strokeWidth = min(12, (angle - 25) / 4 + 3));
    }
    final at = TextPainter(text: TextSpan(text: '傾斜 ${angle.round()}°', style: const TextStyle(fontFamily: 'Noto Sans TC', color: C.muted, fontSize: 22)), textDirection: TextDirection.ltr)..layout();
    at.paint(c, Offset(16, h - 34));
  }

  @override
  bool shouldRepaint(covariant CustomPainter o) => true;
}
