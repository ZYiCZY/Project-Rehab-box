import 'package:mystore/core/ui.dart';
import 'package:mystore/core/avatar_images.dart';
// 【負責人：張芷瑜（12/7 起接手快樂格，原本朱俞璇）】
// 新增：數字順序記憶（3×3 九宮格）——照 Figma「Number Memory Game (3x3)」頁面與 Dev Handoff Spec 實作
// 畫面：00 Intro → 01 Memorize → 02 Recall → 03 Wrong tap → 03b Lives Used Up → 04a/04b Round Clear → 05 Session Summary
import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:mystore/main_game.dart';
import 'package:mystore/core/feel.dart';
import 'package:mystore/core/adaptive.dart';
import 'package:mystore/home/hub_menu.dart';
import 'package:mystore/core/hub_store.dart';

// Figma 顏色 tokens
const _card = Color(0xFFFFFDF5), _wall = Color(0xFFEBDAB6), _floor = Color(0xFFD9BF8F), _text = Color(0xFF4A3222);
const _wood = Color(0xFFA9783F), _border = Color(0xFF7A5233), _success = Color(0xFF3F7A4A), _successL = Color(0xFFDCEBD3);
const _primary = Color(0xFFB84E14), _hint = Color(0xFFC8742F), _hintL = Color(0xFFFBE3C9), _heart = Color(0xFFA84F3D), _star = Color(0xFFE7BD61);

class GameNumber extends StatefulWidget {
  final MyStoreGame game;
  const GameNumber({super.key, required this.game});
  @override
  State<GameNumber> createState() => _GameNumberState();
}

class _GameNumberState extends State<GameNumber> {
  final clock = ActivityClock();
  final rnd = Random();
  String phase = 'intro'; // intro / memorize / recall / peek / clear / gameover / summary
  // 單維度漸進難度（Lv 1–13）：奇數級有顏色提示、偶數級 9 格全同色；每升 2 級多 1 個數字（3–9 個）
  int lv = 1;
  int round = 0, lives = 3, streak = 0, score = 0;
  int mistakes = 0, nextNum = 1, roundScore = 0;
  int taps = 0, rightTaps = 0, bestStreak = 0, longest = 0, roundsDone = 0;
  final pos = <int, int>{}; // 格子 -> 數字
  final correct = <int>{};
  int? hintTile;
  DateTime? roundStart, lastTap;
  final gaps = <double>[];
  double roundSec = 0;
  String banner = '';
  String bannerKind = 'info'; // ok / warn / info
  int prevNum = 3;
  int prevLv = 1;
  int lastLevelChange = 0;
  bool alive = true;

  int get numCount => (3 + (lv - 1) ~/ 2).clamp(3, 9);
  bool get hideAllSame => lv.isEven;

  @override
  void initState() {
    super.initState();
    lv = Adaptive.level('number').clamp(1, 13);
  }

  @override
  void dispose() {
    clock.dispose();
    alive = false;
    Feel.quiet();
    super.dispose();
  }

  MyStoreGame get g => widget.game;

  void newRound() {
    round++;
    mistakes = 0;
    nextNum = 1;
    roundScore = 0;
    correct.clear();
    hintTile = null;
    pos.clear();
    final cells = List.generate(9, (i) => i)..shuffle(rnd);
    for (int k = 0; k < numCount; k++) {
      pos[cells[k]] = k + 1;
    }
    phase = 'memorize';
    banner = hideAllSame
        ? '記住數字的位置（等等 9 格會蓋成一樣喔），記好了點「1」！'
        : '記住數字的位置，記好了就從「1」開始點！';
    bannerKind = 'info';
    roundStart = clock.now;
    lastTap = null;
    Feel.say(g, '記住數字的位置，記好了就從1開始點');
    setState(() {});
  }

  void tapTile(int i) {
    if (phase != 'memorize' && phase != 'recall') return;
    final n = pos[i];
    if (phase == 'memorize') {
      if (n != 1) return; // 記憶階段只能點「1」，點別的不扣命
      phase = 'recall';
    }
    if (correct.contains(i)) return;
    taps++;
    final now = clock.now;
    if (lastTap != null) gaps.add(now.difference(lastTap!).inMilliseconds / 1000);
    lastTap = now;
    if (n == nextNum) {
      rightTaps++;
      correct.add(i);
      score += 10;
      roundScore += 10;
      nextNum++;
      Feel.sfx(g, 'correct');
      if (nextNum > numCount) {
        roundClear();
        return;
      }
      banner = n == 1 ? '好棒！「1」點對了，接著點 $nextNum。' : '對了！接著點 $nextNum。';
      bannerKind = 'ok';
      setState(() {});
    } else {
      // 點錯：-1 命，露出所有數字 3 秒
      mistakes++;
      lives--;
      hintTile = i;
      Feel.sfx(g, 'wrong');
      if (lives <= 0) {
        phase = 'gameover';
        banner = '生命用完了，今天辛苦了！看看今天的成績吧。';
        bannerKind = 'warn';
        Feel.say(g, '生命用完了，今天辛苦了');
        setState(() {});
        clock.wait(const Duration(milliseconds: 2600), () => alive ? summary() : null);
        return;
      }
      phase = 'peek';
      banner = '點到 ${n ?? '空格'} 囉，要找的是 $nextNum。再偷看一眼，3 秒後蓋回去。';
      bannerKind = 'warn';
      Feel.say(g, '要找的是$nextNum，再偷看一眼');
      setState(() {});
      clock.wait(const Duration(seconds: 3), () {
        if (!alive || phase != 'peek') return;
        setState(() {
          phase = 'recall';
          hintTile = null;
          banner = '接著點 $nextNum。';
          bannerKind = 'info';
        });
      });
    }
  }

  int get stars => mistakes == 0 ? 3 : (mistakes == 1 ? 2 : 1);

  void roundClear() {
    roundSec = clock.now.difference(roundStart!).inMilliseconds / 1000;
    roundScore += numCount * 5;
    score += numCount * 5;
    if (mistakes == 0) {
      roundScore += 20;
      score += 20;
    }
    roundsDone++;
    longest = max(longest, numCount);
    prevNum = numCount;
    prevLv = lv;
    // 共用自適應難度（C01、C02、A09）：答錯降 1 級，連續全對 3 回升 1 級
    if (mistakes > 0) {
      streak = 0;
    } else {
      streak++;
      bestStreak = max(bestStreak, streak);
      if (streak >= 3) streak = 0;
    }
    lastLevelChange = Adaptive.answer('number', correct: mistakes == 0, maxLevel: 13);
    lv = Adaptive.level('number').clamp(1, 13);
    HubStore.log.add({
      'time': DateTime.now().toIso8601String(),
      'game': 'number_round',
      'round': round,
      'lv': prevLv,
      'numCount': prevNum,
      'hideAllSame': prevLv.isEven,
      'mistakes': mistakes,
      'tapGaps': gaps,
      'roundSec': roundSec,
      'lives': lives,
      'streak': streak,
      'score': score,
      'nextLv': lv,
      'nextNumCount': numCount,
    });
    phase = 'clear';
    Feel.sfx(g, 'clear');
    Feel.say(g, mistakes == 0 ? '這一回合全對！' : '這一回合完成了！');
    setState(() {});
  }

  void summary() {
    phase = 'summary';
    setState(() {});
  }

  void finishSession() {
    if (roundsDone == 0) { goHub(g); return; }
    final acc = taps == 0 ? 0 : (rightTaps * 100 / taps).round();
    final avg = gaps.isEmpty ? 0.0 : gaps.reduce((a, b) => a + b) / gaps.length;
    showResult(g, 'number', '數字記憶完成！', [
      ['總分', '$score'],
      ['正確率', '$acc%'],
      ['最長記憶', '$longest 個數字'],
      ['練習回合', '$roundsDone 回'],
    ], {
      'score': score,
      'acc': acc,
      'longest': longest,
      'rounds': roundsDone,
      'avg': double.parse(avg.toStringAsFixed(1))
    }, (p) {
      if (p == null) return '第一次的紀錄，下次可以跟今天比一比！';
      final d = roundsDone - (p['rounds'] as int? ?? 0);
      if (d > 0) return '比上次多練了 $d 回！';
      if (longest > (p['longest'] as int? ?? 0)) return '最長記憶比上次多了 ${longest - (p['longest'] as int)} 個數字！';
      return '跟上次差不多，每天練習都算數！';
    });
  }

  // ---------- 元件 ----------
  Widget sign() => Positioned(
        left: 24,
        top: 12,
        child: Container(
          width: 318,
          height: 72,
          padding: const EdgeInsets.symmetric(horizontal: 22),
          decoration: BoxDecoration(color: _card, borderRadius: BorderRadius.circular(20), border: Border.all(color: _border, width: 3)),
          child: Row(children: [
            Text('數字記憶', style: _t(34, serif: true)),
            const SizedBox(width: 14),
            Text(phase == 'intro' ? '準備中' : (phase == 'summary' ? '總結' : '練習中'), style: _t(26, color: _primary, w: FontWeight.w700)),
          ]),
        ),
      );

  TextStyle _t(double s, {bool serif = false, Color color = _text, FontWeight w = FontWeight.w700}) => TextStyle(fontSize: g.isLargeFont ? s * 1.12 : s, fontFamily: serif ? 'Noto Sans TC' : 'Noto Sans TC', fontWeight: w, color: color, height: 1.3);

  Widget btn(String label, VoidCallback onTap, {bool primary = true, double w = 200, double h = 76}) => GestureDetector(
        onTap: () {
          Feel.sfx(g, 'tap');
          onTap();
        },
        child: Container(
          width: w,
          height: h,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: primary ? _primary : _card,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: primary ? _primary : _border, width: 3),
            boxShadow: [BoxShadow(color: primary ? const Color(0xFF7E3209) : _border, offset: const Offset(0, 5))],
          ),
          child: Text(label, style: _t(30, color: primary ? _card : _text)),
        ),
      );

  Widget hearts() => Row(children: [
        for (int i = 0; i < 3; i++)
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Icon(Icons.favorite, size: 46, color: i < lives ? _heart : const Color(0xFFEAD9BF)),
          ),
        if (phase == 'peek' || phase == 'gameover') Text('−1', style: _t(30, color: _hint)),
      ]);

  Widget statusPanel() => Positioned(
        left: 24,
        top: 108,
        child: Container(
          width: 300,
          height: 484, // 108+484=592，底部留白不貼 625 邊
          padding: const EdgeInsets.fromLTRB(22, 18, 22, 18),
          decoration: BoxDecoration(color: _card, borderRadius: BorderRadius.circular(28), border: Border.all(color: _border, width: 3)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('今日挑戰', style: _t(22, color: _border, w: FontWeight.w500)),
            Text('第 $round 回', style: _t(44, serif: true)),
            Text(phase == 'memorize' ? '記 $numCount 個數字' : (phase == 'gameover' ? '今天的練習結束' : '接著點 $nextNum'), style: _t(30, w: FontWeight.w500)),
            const SizedBox(height: 8),
            Row(children: [
              for (int k = 1; k <= numCount; k++)
                Container(
                  margin: const EdgeInsets.only(right: 6),
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(shape: BoxShape.circle, color: k < nextNum ? _success : Colors.transparent, border: Border.all(color: k < nextNum ? _success : _border, width: 3)),
                ),
            ]),
            const SizedBox(height: 10),
            const Divider(color: _floor, thickness: 2),
            Text('生命', style: _t(22, color: _border, w: FontWeight.w500)),
            hearts(),
            const Divider(color: _floor, thickness: 2),
            Row(children: [
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('分數', style: _t(22, color: _border, w: FontWeight.w500)), Text('$score', style: _t(30, w: FontWeight.w500))])),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('連續全對', style: _t(22, color: _border, w: FontWeight.w500)), Text('$streak／3 回', style: _t(30, w: FontWeight.w500))])),
            ]),
            const Spacer(),
            Text('難度：Lv $lv（${hideAllSame ? '全同色' : '有提示'}）', style: _t(21, color: _primary, w: FontWeight.w500)),
            Text(mistakes > 0 ? '下回合會簡單一點' : '再全對 ${3 - streak} 回就升級', style: _t(21, color: _primary, w: FontWeight.w500)),
          ]),
        ),
      );

  Widget tile(int i) {
    final n = pos[i];
    final isCorrect = correct.contains(i);
    final isHint = hintTile == i;
    final showNum = n != null && (phase == 'memorize' || phase == 'peek' || phase == 'gameover' || isCorrect || isHint);
    // 單維度漸進鷹架：奇數級（!hideAllSame）空格保留淺米色提示；偶數級（hideAllSame）蓋牌後 9 格全同色
    final coverAsWood = phase == 'recall' && !isCorrect && !isHint && (hideAllSame || n != null);
    Color bg, bd;
    double bw = 3;
    if (isHint) {
      bg = _hintL;
      bd = _hint;
      bw = 5;
    } else if (isCorrect) {
      bg = _successL;
      bd = _success;
      bw = 5;
    } else if (coverAsWood) {
      bg = _wood;
      bd = _border;
    } else if (n == null) {
      bg = _wall;
      bd = _floor;
    } else if (showNum) {
      bg = _card;
      bd = (phase == 'memorize' && n == 1) ? _primary : _border;
      bw = (phase == 'memorize' && n == 1) ? 6 : 3;
    } else {
      bg = _wood;
      bd = _border;
    }
    return GestureDetector(
      onTap: () => tapTile(i),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        width: 184,
        height: 112,
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(22), border: Border.all(color: bd, width: bw)),
        child: Stack(children: [
          if (coverAsWood)
            Positioned.fill(child: Container(margin: const EdgeInsets.all(10), decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), border: Border.all(color: _card.withValues(alpha: .6), width: 2)))),
          if (showNum) Center(child: Text('$n', style: TextStyle(fontSize: 64, fontFamily: 'Noto Sans TC', fontWeight: FontWeight.w700, color: isCorrect ? _success : _text))),
          if (isCorrect) Positioned(right: -2, top: -2, child: _badge('✓', _success)),
          if (isHint) Positioned(right: -2, top: -2, child: _badge('?', _hint)),
        ]),
      ),
    );
  }

  Widget _badge(String s, Color c) => Container(width: 38, height: 38, alignment: Alignment.center, decoration: BoxDecoration(color: c, shape: BoxShape.circle), child: Text(s, style: _t(22, color: _card)));

  Widget messageBanner() {
    final bg = bannerKind == 'ok' ? _successL : (bannerKind == 'warn' ? _hintL : _card);
    final bd = bannerKind == 'ok' ? _success : (bannerKind == 'warn' ? _hint : _border);
    return Positioned(
      left: 352,
      top: 478, // 478+122=600，完整在 625 畫布內
      child: Container(
        width: 580,
        height: 122,
        padding: const EdgeInsets.fromLTRB(14, 8, 18, 8),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(28), border: Border.all(color: bd, width: 3)),
        child: Row(children: [
          avatarImage(HubStore.companionExpr(bannerKind == 'warn' ? 'comfort' : bannerKind == 'ok' ? 'celebrate' : 'thinking'), height: 100),
          const SizedBox(width: 10),
          Expanded(child: Text(banner, style: _t(26, w: FontWeight.w500))),
        ]),
      ),
    );
  }

  Widget resultCard() {
    final perfect = mistakes == 0;
    final nextDesc = '$numCount個・${hideAllSame ? '全同色' : '有提示'}';
    final levelText = lastLevelChange > 0
        ? '升級 ↑ $nextDesc'
        : (lastLevelChange < 0 ? '調整 ↓ $nextDesc' : '維持 $nextDesc');
    return Positioned(
      left: 250,
      top: 88, // 88+504=592，底部按鈕完整在 625 畫布內
      child: Container(
        width: 500,
        height: 504,
        padding: const EdgeInsets.fromLTRB(26, 18, 26, 22),
        decoration: BoxDecoration(color: _card, borderRadius: BorderRadius.circular(28), border: Border.all(color: _border, width: 3)),
        child: Column(children: [
          Text(perfect ? '這一回合全對！' : '這一回合完成了！', style: _t(44, serif: true)),
          const SizedBox(height: 6),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [for (int s = 0; s < 3; s++) _StarPop(on: s < stars, delay: s * 250, g: g)]),
          const SizedBox(height: 10),
          Wrap(runSpacing: 6, children: [
            _stat('本回得分', '+$roundScore', _primary),
            _stat('記憶長度', '$prevNum 個數字', _text),
            _stat('用時', '${roundSec.round()} 秒', _text),
            _stat('正確率', '${(prevNum * 100 / (prevNum + mistakes)).round()}%', _text),
            _stat('連續全對', '${perfect ? (streak == 0 ? 3 : streak) : 0}／3 回', _text),
            _stat('難度調整', levelText, lastLevelChange >= 0 ? _success : _hint),
          ]),
          const Spacer(),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            btn('下一回合', newRound, w: 210),
            btn('看成績', summary, primary: false, w: 210),
          ]),
        ]),
      ),
    );
  }

  Widget _stat(String l, String v, Color c) => SizedBox(
        width: 210,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(l, style: _t(22, color: _border, w: FontWeight.w500)), FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(v, maxLines: 1, style: _t(30, color: c, w: FontWeight.w500)))]), // 一行放不下就縮小，不換行把按鈕推出畫面
      );

  Widget introCard() => Positioned(
        left: 220,
        top: 92,
        child: Container(
          width: 560,
          height: 472, // 92+472=564，開始按鈕不貼底
          padding: const EdgeInsets.fromLTRB(36, 24, 36, 24),
          decoration: BoxDecoration(color: _card, borderRadius: BorderRadius.circular(28), border: Border.all(color: _border, width: 3)),
          child: Column(children: [
            Text('數字記憶', style: _t(44, serif: true)),
            const SizedBox(height: 10),
            for (final r in const ['先記住數字的位置', '點 1，其他數字會蓋住', '接著依序點 2、3…', '點錯會提示，可試三次'].asMap().entries)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(children: [
                  Container(width: 40, height: 40, alignment: Alignment.center, decoration: const BoxDecoration(color: _primary, shape: BoxShape.circle), child: Text('${r.key + 1}', style: _t(24, color: _card))),
                  const SizedBox(width: 14),
                  Expanded(child: Text(r.value, style: _t(26, w: FontWeight.w500))),
                ]),
              ),
            const Spacer(),
            btn('開始練習', newRound, w: 260),
          ]),
        ),
      );

  Widget summaryCard() {
    final acc = taps == 0 ? 0 : (rightTaps * 100 / taps).round();
    final avg = gaps.isEmpty ? 0.0 : gaps.reduce((a, b) => a + b) / gaps.length;
    final prev = HubStore.last['number'];
    final diff = prev == null ? null : roundsDone - (prev['rounds'] as int? ?? 0);
    return Positioned(
      left: 250,
      top: 88, // 88+504=592，底部按鈕完整在 625 畫布內
      child: Container(
        width: 500,
        height: 504,
        padding: const EdgeInsets.fromLTRB(26, 18, 26, 22),
        decoration: BoxDecoration(color: _card, borderRadius: BorderRadius.circular(28), border: Border.all(color: _border, width: 3)),
        child: Column(children: [
          Text('今天辛苦了！', style: _t(44, serif: true)),
          Text('今天練習了 $roundsDone 回', style: _t(30, color: _primary)),
          const Divider(color: _floor, thickness: 2),
          Wrap(runSpacing: 6, children: [
            _stat('總分', '$score', _text),
            _stat('正確率', '$acc%', _text),
            _stat('平均反應', '${avg.toStringAsFixed(1)} 秒', _text),
            _stat('最長記憶', '$longest 個數字', _text),
            _stat('最多連續全對', '$bestStreak 回', _text),
            _stat('和上次比', diff == null ? '第一次' : (diff >= 0 ? '多 $diff 回 ↑' : '少 ${-diff} 回'), _success),
          ]),
          const Spacer(),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            btn('再玩一次', () {
              setState(() {
                lives = 3;
                round = 0;
                score = 0;
              });
              newRound();
            }, w: 210),
            btn('完成', finishSession, primary: false, w: 210),
          ]),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final playing = ['memorize', 'recall', 'peek', 'gameover'].contains(phase);
    return SizedBox.expand(
      child: Container(
        color: _wall,
        child: FittedBox(
          child: SizedBox(
            width: 1000,
            height: 625,
            child: Stack(children: [
              Positioned.fill(child: avatarImage('lib/assets/images/background_garden.jpg', fit: BoxFit.cover)),
              Positioned.fill(child: Container(color: _card.withValues(alpha: playing ? .7 : .45))),
              TopBar(g, '數字記憶', clock: clock, howToKey: 'number',
                howTo: const ['先看清楚每個數字的位置。','從 1 開始，照順序點數字。','點錯時會再顯示一次，慢慢看就好。'],
                onHome: () {
                  HubStore.queue = [];
                  goHub(g);
                }),
              if (playing && roundsDone > 0) Positioned(right: 392, top: 14, child: BigBtn(g, '結算', width: 132, height: 66, size: 25, onTap: summary)),
              if (phase == 'intro') ...[
                Positioned(left: 20, bottom: 0, child: avatarImage('lib/assets/images/shop_aunt_happy.png', height: 190)),
                Positioned(left: 110, bottom: 0, child: avatarImage(HubStore.companionAsset(1), height: 150)),
                Positioned(right: 30, bottom: 0, child: avatarImage('lib/assets/images/shop_uncle_happy.png', height: 220)),
                introCard(),
              ],
              if (playing) ...[
                statusPanel(),
                for (int i = 0; i < 9; i++) Positioned(left: 352 + 198.0 * (i % 3), top: 108 + 126.0 * (i ~/ 3), child: tile(i)),
                messageBanner(),
              ],
              if (phase == 'clear' || phase == 'summary') ...[
                Positioned(left: 20, bottom: 0, child: avatarImage('lib/assets/images/shop_aunt_happy.png', height: 200)),
                Positioned(right: 30, bottom: 0, child: avatarImage('lib/assets/images/shop_uncle_happy.png', height: 220)),
                if (phase == 'clear') resultCard() else summaryCard(),
              ],
            ]),
          ),
        ),
      ),
    );
  }
}

/// 星星一顆一顆亮起來＋音效
class _StarPop extends StatefulWidget {
  final bool on;
  final int delay;
  final MyStoreGame g;
  const _StarPop({required this.on, required this.delay, required this.g});
  @override
  State<_StarPop> createState() => _StarPopState();
}

class _StarPopState extends State<_StarPop> {
  bool lit = false;
  @override
  void initState() {
    super.initState();
    if (widget.on) {
      Timer(Duration(milliseconds: 400 + widget.delay), () {
        if (!mounted) return;
        Feel.sfx(widget.g, 'star');
        setState(() => lit = true);
      });
    }
  }

  @override
  Widget build(BuildContext context) => AnimatedScale(
        scale: lit ? 1.0 : .7,
        duration: const Duration(milliseconds: 300),
        curve: Curves.elasticOut,
        child: Icon(Icons.star_rounded, size: 60, color: lit ? _star : const Color(0xFFEAD9BF)),
      );
}
