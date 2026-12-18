// 【負責人：陳佳彤】
// 新增：吹氣熱氣球（老師 10/1「吐氣控球闖關」：輕輕吹、用力吹控制高度）
// 吐氣越強，熱氣球飛越高；停下來就慢慢降。收集不同高度的星星，不會失敗。
import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:mystore/main_game.dart';
import 'package:mystore/core/device_input.dart';
import 'package:mystore/core/feel.dart';
import 'package:mystore/core/adaptive.dart';
import 'package:mystore/home/hub_menu.dart';
import 'package:mystore/core/hub_store.dart';
import 'package:mystore/core/ui.dart';

class GameBalloon extends StatefulWidget {
  final MyStoreGame game;
  const GameBalloon({super.key, required this.game});
  @override
  State<GameBalloon> createState() => _GameBalloonState();
}

class _Star {
  double x, y;
  bool got = false;
  bool judged = false; // 已經算過「收到／沒收到」（給自動難度用）
  _Star(this.x, this.y);
}

class _GameBalloonState extends State<GameBalloon> {
  final clock = ActivityClock(onPaused: DeviceInput.pauseMic);
  static const total = 60.0; // 一場 60 秒
  String phase = 'intro';
  bool mic = false, holding = false;
  double flow = 0, holdFlow = 0, h = 0, t = 0, exh = 0, best = 0;
  int got = 0, seen = 0;
  final stars = <_Star>[];
  Timer? loop;
  late DateTime last;
  final rnd = Random();
  String say = '對著手機麥克風吐氣，熱氣球就會往上飛。輕輕吹飛低低的，用力吹飛高高的，去收集星星！';
  double nextStar = 1.5;

  // 12/7 新增：自動難度（共用 Adaptive：收到星星算對、漏掉算錯；連對 3 顆升一級、漏掉降一級）
  // 第 1 級：星星只在低、中兩種高度，飛得慢、間隔長、範圍寬；第 5 級：低中高三種、快、間隔短、範圍窄
  int get lv => Adaptive.level('balloon').clamp(1, 5);
  double get starSpeed => [.12, .14, .16, .19, .22][lv - 1];
  double get starGap => [3.2, 2.8, 2.5, 2.2, 1.9][lv - 1];
  double get catchRange => [.18, .15, .13, .11, .09][lv - 1];
  List<double> get heights => switch (lv) { 1 => [.25, .5], 2 => [.25, .5, .7], 5 => [.2, .5, .85], _ => [.25, .5, .8] };
  int startLevel = 1;

  @override
  void dispose() {
    clock.dispose();
    loop?.cancel();
    DeviceInput.stopMic();
    super.dispose();
  }

  bool connecting = false;
  Future<void> start() async {
    if (connecting || phase != 'intro') return;
    connecting = true;
    setState(() => say = '安靜一下，正在聽環境的聲音…');
    mic = await DeviceInput.startMic();
    connecting = false;
    if (!mounted) { DeviceInput.stopMic(); return; }
    if (clock.paused) DeviceInput.pauseMic(true);
    say = mic ? '開始囉！慢慢吐氣讓熱氣球飛起來～' : '這台裝置拿不到麥克風，先用「按住＝吐氣」按鈕玩。秒數會標示為替代操作估計，不是麥克風量測。';
    Feel.say(widget.game, '開始囉，慢慢吐氣讓熱氣球飛起來');
    phase = 'play';
    startLevel = lv;
    last = clock.now;
    loop = Timer.periodic(const Duration(milliseconds: 33), (_) => tick());
    setState(() {});
  }

  void tick() {
    if (clock.paused) return;
    final now = clock.now;
    final dt = now.difference(last).inMilliseconds / 1000;
    last = now;
    t += dt;
    double raw;
    if (mic) {
      raw = DeviceInput.micLevel();
    } else {
      holdFlow += (holding ? (1 - holdFlow) * 1.2 : -holdFlow * 3) * dt;
      raw = holdFlow;
    }
    flow = flow * .85 + raw.clamp(0, 1.2) * .15;
    // 高度追著吐氣強度走；不吹就慢慢降
    final target = (flow / 1.0).clamp(0, .95).toDouble();
    h += (target - h) * (target > h ? 2.2 : 1.0) * dt;
    if (flow > .12) {
      exh += dt;
      best = max(best, exh);
    } else {
      exh = 0;
    }
    // 星星：低、中、高三種高度，讓人練習輕吹和用力吹
    nextStar -= dt;
    if (nextStar <= 0 && t < total - 3) {
      final hs = heights;
      stars.add(_Star(1.05, hs[rnd.nextInt(hs.length)]));
      seen++;
      nextStar = starGap;
    }
    for (final s in stars) {
      s.x -= dt * starSpeed;
      if (!s.got && !s.judged && (s.x - .28).abs() < .05 && (s.y - h).abs() < catchRange) {
        s.got = true;
        s.judged = true;
        got++;
        Feel.sfx(widget.game, 'star');
        say = got % 3 == 0 ? '好厲害，已經收集 $got 顆星星！' : say;
        if (Adaptive.answer('balloon', correct: true, maxLevel: 5) > 0) say = '升級了！星星會飛快一點喔～';
      } else if (!s.judged && s.x < .28 - .05) {
        s.judged = true; // 星星飛過去了沒收到
        if (Adaptive.answer('balloon', correct: false, maxLevel: 5) < 0) say = '節奏放慢一點，穩穩吹，挑戰下一顆星。';
      }
    }
    stars.removeWhere((s) => s.x < -.1);
    if (t >= total) {
      finish();
      return;
    }
    setState(() {});
  }

  void finish() {
    loop?.cancel();
    DeviceInput.stopMic();
    Feel.sfx(widget.game, 'clear');
    final b = double.parse(best.toStringAsFixed(1));
    showResult(widget.game, 'balloon', '熱氣球回家了！', [
      ['收集星星', '$got／$seen 顆'],
      ['最長一口氣', mic ? '$b 秒' : '$b 秒（替代操作估計）'],
      ['難度', startLevel == lv ? '第 $lv 級' : '第 $startLevel → $lv 級'],
      ['操作方式', mic ? '麥克風' : '按鈕（替代操作估計）'],
    ], {
      'got': got,
      'best': b,
      'level': lv,
      'mic': mic,
      'estimated': !mic
    }, (p) {
      final note = mic ? '' : '（替代操作估計，不是麥克風量測）';
      if (p == null) return '這是第一次的紀錄，下次可以跟今天比一比！$note';
      if (got > (p['got'] as int? ?? 0)) return '比上次多收集了 ${got - (p['got'] as int)} 顆星星！$note';
      if (b > (p['best'] as num? ?? 0)) return '一口氣比上次長了 ${(b - (p['best'] as num)).toStringAsFixed(1)} 秒！$note';
      return '跟上次差不多，每次練習都算數！$note';
    });
  }

  @override
  Widget build(BuildContext context) {
    final g = widget.game;
    return Scene(
      bg: 'lib/assets/images/background_garden.jpg',
      veil: .15,
      child: Stack(children: [
        Positioned.fill(child: CustomPaint(painter: _SkyPainter(h, stars, t, flow))),
        TopBar(g, '吹氣熱氣球', clock: clock, onPause: () { holding = false; holdFlow = 0; }, howToKey: 'balloon', howTo: const ['對著手機麥克風吐氣，熱氣球就往上飛。', '輕輕吹飛低低的，用力吹飛高高的。', '碰到星星就收起來；不吹會慢慢降下來。'], sub: phase == 'play' ? '剩 ${(total - t).ceil()} 秒・⭐ $got' : null, onHome: () {
          HubStore.queue = [];
          goHub(g);
        }),
        if (phase == 'intro')
          Positioned(
            left: 280,
            top: 96,
            child: Panel(
              child: SizedBox(
                width: 440,
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text('吹氣熱氣球', style: ts(g, 40, w: FontWeight.w900, serif: true)),
                  const SizedBox(height: 8),
                  Text('・輕輕吹：飛低低的\n・用力吹：飛高高的\n・不吹：慢慢降下來\n收集星星，不會失敗！', style: ts(g, 26).copyWith(height: 1.6)),
                  const SizedBox(height: 16),
                  BigBtn(g, '起飛', primary: true, width: 300, onTap: start),
                ]),
              ),
            ),
          ),
        if (phase == 'play' && !mic)
          Positioned(
            right: 24,
            top: 380,
            child: Listener(
              onPointerDown: (_) => holding = true,
              onPointerUp: (_) => holding = false,
              onPointerCancel: (_) => holding = false,
              child: Container(
                width: 260,
                height: 96,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: holding ? C.water : C.card, borderRadius: BorderRadius.circular(22), border: Border.all(color: holding ? C.water : C.border, width: 3)),
                child: Text('按住＝吐氣', style: ts(g, 30, w: FontWeight.w900, color: holding ? Colors.white : C.text)),
              ),
            ),
          ),
        if (phase != 'intro') Positioned(left: 24, right: 300, bottom: 20, child: Talk(g, say, face: HubStore.companionAsset(1))),
      ]),
    );
  }
}

class _SkyPainter extends CustomPainter {
  final double h, t, flow;
  final List<_Star> stars;
  _SkyPainter(this.h, this.stars, this.t, this.flow);
  @override
  void paint(Canvas c, Size s) {
    final top = 190.0, bottom = s.height - 150.0;
    double yOf(double v) => bottom - v * (bottom - top);
    // 三條高度參考線
    for (final v in [.25, .5, .8]) {
      final p = Paint()
        ..color = Colors.white.withValues(alpha: .55)
        ..strokeWidth = 2;
      for (double x = 0; x < s.width; x += 24) {
        c.drawLine(Offset(x, yOf(v)), Offset(x + 12, yOf(v)), p);
      }
    }
    // 星星
    for (final st in stars) {
      final cx = st.x * s.width, cy = yOf(st.y);
      final r = st.got ? 0.0 : 26.0;
      if (r == 0) continue;
      final path = Path();
      for (int i = 0; i < 10; i++) {
        final a = -pi / 2 + i * pi / 5;
        final rr = i.isEven ? r : r * .45;
        final pt = Offset(cx + cos(a) * rr, cy + sin(a) * rr);
        i == 0 ? path.moveTo(pt.dx, pt.dy) : path.lineTo(pt.dx, pt.dy);
      }
      path.close();
      c.drawPath(path, Paint()..color = const Color(0xFFE7BD61));
      c.drawPath(path, Paint()
        ..color = const Color(0xFFA9783F)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3);
    }
    // 熱氣球
    final bx = .28 * s.width, by = yOf(h) + sin(t * 2) * 4;
    final colors = [const Color(0xFFD94A3B), const Color(0xFFFFFDF5), const Color(0xFFE3A72F), const Color(0xFFFFFDF5), const Color(0xFF3F8BD0)];
    final rect = Rect.fromCenter(center: Offset(bx, by - 30), width: 110, height: 120);
    for (int i = 0; i < 5; i++) {
      c.save();
      c.clipRect(Rect.fromLTWH(rect.left + i * 22, rect.top, 22, rect.height));
      c.drawOval(rect, Paint()..color = colors[i]);
      c.restore();
    }
    c.drawOval(rect, Paint()
      ..color = const Color(0xFF7A5233)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3);
    final rope = Paint()
      ..color = const Color(0xFF7A5233)
      ..strokeWidth = 2;
    c.drawLine(Offset(bx - 30, by + 22), Offset(bx - 16, by + 50), rope);
    c.drawLine(Offset(bx + 30, by + 22), Offset(bx + 16, by + 50), rope);
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(bx, by + 62), width: 40, height: 28), const Radius.circular(6)), Paint()..color = const Color(0xFFA9783F));
    // 吐氣的小風
    if (flow > .12) {
      final w = Paint()
        ..color = Colors.white.withValues(alpha: .8)
        ..strokeWidth = 4
        ..style = PaintingStyle.stroke;
      for (int k = 0; k < 3; k++) {
        final ox = bx - 110 - k * 26 - (t * 80 % 26);
        c.drawArc(Rect.fromCenter(center: Offset(ox, by + 50 - k * 18), width: 40, height: 18), pi, pi, false, w);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter o) => true;
}
