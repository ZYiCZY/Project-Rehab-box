// 【負責人：張芷瑜（12/7 起接手快樂格，原本朱俞璇）】
import 'package:flutter/material.dart';
import 'package:mystore/main_game.dart';
import 'package:mystore/games/happy_grid/store/recipe_data.dart'; 
import 'dart:async';
import 'dart:math';
import 'dart:math' as math;
import 'package:mystore/core/feel.dart'; // 新增：音效與語音
import 'package:mystore/core/ui.dart';

class FindGameCard extends StatefulWidget {
  
  final MyStoreGame game;
  const FindGameCard({super.key, required this.game});
  
  @override
  State<FindGameCard> createState() => _FindGameCardState();
}

class _FindGameCardState extends State<FindGameCard> {

  static String? _lastOrderName;
  static List<Ingredient> gridItems = [];
  static int foundCount = 0; // 找到幾樣孫子點的食材
  static List<bool?> gridStatus = []; // 舊版用，翻牌版不用
  // 翻牌狀態：0＝蓋著、1＝翻錯（亮一下再蓋回去）、2＝找到了
  static List<int> cardState = [];
  static bool previewing = true; // 一開始先看清楚位置，按「我記好了」才蓋牌
  static Set<int> peek = {}; // 「看提示」暫時亮起來的那張
  bool busy = false; // 翻錯時等一下再蓋回去，這段時間不能點
  static String currentFeedback = '';
  static bool? lastClickIsCorrect;
  static int? hintIndex; // 新增：「看提示」亮起的格子
  static bool isShelfCovered = false; // 新增：進階難度（findLevel >= 3）貨架蓋牌記位置（A07）

  int grandmaExpression = 0;
  int boyExpression = 0;
  Timer? _grandmaTimer;
  final Random _random = Random();

  bool get _isCoverMode => widget.game.findLevel >= 3;

  @override
  void initState() {
    super.initState();
    final currentOrder = widget.game.currentOrder!;

    if (_lastOrderName != currentOrder.name) {
      _lastOrderName = currentOrder.name;
      foundCount = 0;
      isShelfCovered = false;
      previewing = true;
      peek = {};
      final lv = widget.game.levelMessage;
      currentFeedback = '${lv ?? ''}先記住食材在哪裡，記好了按「我記好了」。';
      widget.game.levelMessage = null;
      lastClickIsCorrect = null;
      hintIndex = null;

      _generateGridItems();
      Feel.say(widget.game, currentFeedback);
      if (widget.game.offerHintOff && widget.game.sideHint) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _askHintOff());
      }
    }

    void scheduleGrandmaNext() {
      if (grandmaExpression == 5) {
        int longWait = 4 + _random.nextInt(5); 
        _grandmaTimer = Timer(Duration(seconds: longWait), () {
          if (!mounted) return;
          setState(() {
            grandmaExpression = 0; 
          });
          scheduleGrandmaNext();
        });
      } else {
        int shortWait = 2 + _random.nextInt(3); 
        _grandmaTimer = Timer(Duration(seconds: shortWait), () {
          if (!mounted) return;
          setState(() {
            grandmaExpression = 5; 
          });
          scheduleGrandmaNext();
        });
      }
    }

    scheduleGrandmaNext();
  }

  @override
  void dispose() {
    _grandmaTimer?.cancel();
    super.dispose();
  }

  // ===== 翻牌找食材（12/7，照 UI 需求「全部翻開看 → 蓋起來 → 翻出孫子點的食材」）=====
  // 玩法：九宮格的食材先全部翻開給長者看；按「我記好了」全部蓋起來（牌背一模一樣）；
  //       再一張一張翻，翻出孫子點的那幾樣。翻錯的那張亮一下（讓長者知道是什麼）再蓋回去。
  // 不是「兩張配對」：文獻整理裡翻牌配對沒有訓練效果的研究，所以不做配對。
  // 難度（findLevel，原本的自動升降規則照用；一道菜要找幾樣看食譜，2–4 樣都可以）：
  //   第 1 級：6 張（3×2），看的時候有圖有字
  //   第 2 級：9 張（3×3），看的時候有圖有字
  //   第 3 級：9 張（3×3），看的時候只有圖、沒有字
  //   第 4 級：12 張（4×3）、第 5 級：16 張（4×4），只有圖；要有 12／16 種以上的食材圖才會開（main_game.maxFindLevel）
  int get cardCount {
    final want = const {1: 6, 2: 9, 3: 9, 4: 12, 5: 16}[widget.game.findLevel] ?? 9;
    return want.clamp(neededCount + 2, widget.game.allAvailableIngredients.length);
  }
  int get cols => cardCount <= 9 ? 3 : 4;
  double get cardW => cols == 3 ? 184 : 139;
  double get cardH => switch (cardCount) { <= 6 => 150, <= 12 => 112, _ => 82 };
  bool get showNames => widget.game.findLevel < 3;
  bool _needed(Ingredient i) => widget.game.currentOrder!.ingredients.any((c) => c.name == i.name);
  int get neededCount => widget.game.currentOrder!.ingredients.length;

  void _generateGridItems() {
    final correctIngredients = widget.game.currentOrder!.ingredients;
    final wrongIngredients = widget.game.allAvailableIngredients.where((i) => !correctIngredients.any((c) => c.name == i.name)).toList()..shuffle();
    gridItems = [...correctIngredients, ...wrongIngredients.take(cardCount - correctIngredients.length)]..shuffle();
    cardState = List.filled(gridItems.length, 0);
  }

  // 連續 3 道菜都沒翻錯、沒看提示：問長者要不要把旁邊的提示收起來（長者自己決定，收起來也隨時能按回來）
  Future<void> _askHintOff() async {
    final g = widget.game;
    g.offerHintOff = false;
    if (!mounted) return;
    const ask = '好厲害！連續 3 道菜都找得很順。要不要把旁邊的提示收起來，挑戰看看？收起來之後，想看隨時按「顯示提示」。';
    Feel.say(g, ask);
    await canvasDialog(
      context,
      Panel(
        padding: const EdgeInsets.fromLTRB(26, 18, 26, 22),
        child: SizedBox(
          width: 720,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Row(children: [
              Image.asset('lib/assets/images/boy_1.png', height: 140),
              const SizedBox(width: 16),
              Expanded(child: Text(ask, style: ts(g, 28, w: FontWeight.w800).copyWith(height: 1.5))),
            ]),
            const SizedBox(height: 16),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              BigBtn(g, '好，收起來', primary: true, width: 280, onTap: () {
                g.sideHint = false;
                g.hintOfferStreak = 0;
                g.saveProgress();
                Navigator.of(context).pop();
              }),
              const SizedBox(width: 20),
              BigBtn(g, '先留著', quiet: true, width: 240, onTap: () {
                g.hintOfferStreak = 0;
                g.saveProgress();
                Navigator.of(context).pop();
              }),
            ]),
          ]),
        ),
      ),
    );
    if (!mounted) return;
    setState(() {
      currentFeedback = g.sideHint
          ? '好，提示先留著。先記住食材在哪裡，記好了按「我記好了」。'
          : '提示收起來了！這道菜要找：${g.currentOrder!.ingredients.map((e) => e.name).join('、')}，記住位置喔。';
    });
    Feel.say(g, currentFeedback);
  }

  // 「我記好了」：全部蓋起來，開始翻
  void _coverShelf() {
    setState(() {
      previewing = false;
      isShelfCovered = true;
      widget.game.cardStart = DateTime.now(); // 找食材的時間從蓋牌開始算
      currentFeedback = '牌蓋起來囉！翻出${widget.game.currentOrder!.ingredients.map((e) => e.name).join('、')}。';
      Feel.sfx(widget.game, 'tap');
      Feel.say(widget.game, currentFeedback);
    });
  }

  // 「看提示」：一張還沒翻到、孫子點的食材亮起來一下
  void _showHint() {
    if (previewing || busy) return;
    final remaining = [for (int i = 0; i < gridItems.length; i++) if (cardState[i] == 0 && _needed(gridItems[i])) i]..shuffle();
    if (remaining.isEmpty) return;
    final i = remaining.first;
    setState(() {
      peek = {i};
      widget.game.roundHint++;
      grandmaExpression = 0;
      boyExpression = 1;
      currentFeedback = '${gridItems[i].name}在亮起來的那張喔！';
      Feel.say(widget.game, currentFeedback);
    });
    Timer(const Duration(milliseconds: 1600), () {
      if (mounted) setState(() => peek = {});
    });
  }

  void _onIngredientTap(int index) {
    if (previewing || busy) return;
    if (cardState[index] != 0) return;
    final item = gridItems[index];
    if (_needed(item)) {
      setState(() {
        peek = {};
        cardState[index] = 2;
        foundCount++;
        lastClickIsCorrect = true;
        grandmaExpression = 1;
        boyExpression = 1;
        final left = neededCount - foundCount;
        Feel.sfx(widget.game, left == 0 ? 'clear' : 'correct');
        currentFeedback = left > 0 ? '答對了！${item.name}找到了，再找 $left 樣。' : '太棒了！全部都找齊囉！';
        Feel.say(widget.game, currentFeedback);
      });
      if (foundCount >= neededCount) {
        Timer(const Duration(milliseconds: 900), () {
          if (!mounted) return;
          _lastOrderName = null; // 下一道菜就算同名，也重新洗牌
          final finishedRecipe = widget.game.currentOrder!;
          widget.game.cookedDishes.add(finishedRecipe);
          final isFirstTime = finishedRecipe.completedCount == 0;
          finishedRecipe.completedCount++;
          widget.game.finishRound(finishedRecipe); // 記錄這一局、調整難度、存檔
          widget.game.overlays.remove('FindGameCard');
          widget.game.overlays.add(isFirstTime ? 'FindRecipeFirstUnlock' : 'FindGameCook');
        });
      }
    } else {
      // 翻錯：亮 1.2 秒讓長者看到是什麼，再蓋回去
      busy = true;
      widget.game.roundWrong++;
      Feel.sfx(widget.game, 'wrong');
      final left = widget.game.currentOrder!.ingredients.where((c) => !gridItems.asMap().entries.any((e) => e.value.name == c.name && cardState[e.key] == 2)).map((c) => c.name).toList()..shuffle();
      setState(() {
        peek = {};
        cardState[index] = 1;
        lastClickIsCorrect = false;
        grandmaExpression = 5;
        boyExpression = 0;
        currentFeedback = '這張是${item.name}喔，再找找看${left.isNotEmpty ? left.first : ''}在哪裡！';
      });
      Timer(const Duration(milliseconds: 1200), () {
        if (!mounted) return;
        setState(() {
          cardState[index] = 0;
          busy = false;
        });
      });
    }
  }

  /// 一張牌：蓋著是木頭背面＋「？」，翻開是食材圖和名字；翻牌有轉一下的動畫
  Widget _card(int index, double w, double h) {
    final item = gridItems[index];
    final st = cardState[index];
    final up = previewing || st != 0 || peek.contains(index);
    final lit = peek.contains(index);
    final face = Container(
      width: w,
      height: h,
      decoration: ShapeDecoration(
        color: st == 2 ? const Color(0xFFDCEBD3) : (st == 1 ? const Color(0xFFF3D5B5) : const Color(0xFFFFFDF5)),
        shape: RoundedRectangleBorder(
          side: BorderSide(width: (st == 2 || lit) ? 6 : 3, color: lit ? const Color(0xFFE3A72F) : (st == 2 ? const Color(0xFF3F7A4A) : (st == 1 ? const Color(0xFFB84E14) : const Color(0xFF7A5233)))),
          borderRadius: BorderRadius.circular(20),
        ),
      ),
      // 第 3 級看的時候只有圖；翻到之後才顯示名字
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        SizedBox(width: (showNames || st != 0) ? h * .52 : h * .72, height: (showNames || st != 0) ? h * .52 : h * .72, child: Image.asset(item.imagePath, fit: BoxFit.contain)),
        if (showNames || st != 0)
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(item.name, style: TextStyle(color: const Color(0xFF4A3222), fontSize: h < 100 ? 20 : (widget.game.isLargeFont ? 30 : 26), fontFamily: 'Noto Serif TC', fontWeight: FontWeight.w700, height: 1.2)),
          ),
      ]),
    );
    final back = Container(
      width: w,
      height: h,
      decoration: BoxDecoration(color: const Color(0xFFA9783F), borderRadius: BorderRadius.circular(20), border: Border.all(color: const Color(0xFF7A5233), width: 3)),
      child: Container(
        margin: const EdgeInsets.all(10),
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), border: Border.all(color: const Color(0xFFFFFDF5).withValues(alpha: .6), width: 2)),
        alignment: Alignment.center,
        child: const Text('？', style: TextStyle(color: Color(0xFFFFFDF5), fontSize: 44, fontFamily: 'Noto Serif TC', fontWeight: FontWeight.w700)),
      ),
    );
    return GestureDetector(
      onTap: () => _onIngredientTap(index),
      child: Stack(clipBehavior: Clip.none, children: [
        TweenAnimationBuilder<double>(
          tween: Tween(end: up ? 1 : 0),
          duration: const Duration(milliseconds: 260),
          builder: (context, v, _) => Transform(
            alignment: Alignment.center,
            transform: Matrix4.identity()
              ..setEntry(3, 2, .001)
              ..rotateY(math.pi * (1 - v)),
            child: v >= .5 ? face : Transform(alignment: Alignment.center, transform: Matrix4.rotationY(math.pi), child: back),
          ),
        ),
        if (st == 2)
          Positioned(
            right: -8,
            top: -10,
            child: Container(
              width: 40,
              height: 40,
              decoration: const BoxDecoration(color: Color(0xFF3F7A4A), shape: BoxShape.circle),
              child: const Center(child: Text('✓', style: TextStyle(color: Color(0xFFFFFDF5), fontSize: 24, fontWeight: FontWeight.w700))),
            ),
          ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox.expand(
      child: FittedBox(
        fit: BoxFit.contain,
        child: Container(
          width: 1000,
          height: 625,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(),
          child: Stack(
            children: [
              Positioned(
                left: 0,
                top: 0,
                child: Container(
                  width: 1000,
                  height: 625,
                  child: Stack(
                    children: [
                      Positioned(
                        left: 0,
                        top: 0,
                        child: Container(
                          width: 1000,
                          height: 625,
                          decoration: BoxDecoration(
                            color: const Color(0xFFEBDAB6) /* color-wall */,
                          ),
                        ),
                      ),
                      Positioned(
                        left: 0,
                        top: 0,
                        child: Container(
                          width: 1000,
                          height: 625,
                          decoration: BoxDecoration(
                            image: DecorationImage(
                              image: AssetImage("lib/assets/images/background_0.png"),
                              fit: BoxFit.cover,
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        left: 0,
                        top: 0,
                        child: Opacity(
                          opacity: 0.50,
                          child: Container(
                            width: 1000,
                            height: 625,
                            decoration: BoxDecoration(
                              color: const Color(0xFFFFFDF5) /* color-card */,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Positioned(
                left: 352,
                top: 494,
                child: SizedBox(
                  width: 580,
                  child: Text(
                    previewing ? '先記住食材在哪裡' : '翻出孫子點的食材',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: const Color(0xFF4A3222) /* color-text */,
                      fontSize: widget.game.isLargeFont ? 34 : 26,
                      fontFamily: 'Noto Sans TC',
                      fontWeight: FontWeight.w500,
                      height: 1.50,
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 456,
                top: 10,
                child: GestureDetector(
                  onTap: () {
                    widget.game.overlays.add('FindSettingMenu');
                  },
                  child: Container(
                    width: 200,
                    height: 76,
                    child: Stack(
                      children: [
                        Positioned(
                          left: 0,
                          top: 0,
                          child: Container(
                            width: 200,
                            height: 76,
                            decoration: ShapeDecoration(
                              color: const Color(0xFFFFFDF5) /* color-card */,
                              shape: RoundedRectangleBorder(
                                side: BorderSide(
                                  width: 3,
                                  color: const Color(0xFF7A5233) /* color-border */,
                                ),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              shadows: [
                                BoxShadow(
                                  color: Color(0xFF7A5233),
                                  blurRadius: 0,
                                  offset: Offset(0, 5),
                                  spreadRadius: 0,
                                )
                              ],
                            ),
                          ),
                        ),
                        Positioned(
                          child: Container(
                            alignment: Alignment.center,
                            width: 200,
                            height: 76,
                            child: Text(
                              '設定',
                              style: TextStyle(
                                color: const Color(0xFF4A3222),
                                fontSize: widget.game.isLargeFont ? 38 : 30,
                                fontFamily: 'Noto Sans TC',
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 770,
                top: 10,
                child: GestureDetector(
                  onTap: () {
                    widget.game.overlays.add('FindRecipeMenu');
                  },
                  child: Container(
                    width: 206,
                    height: 76,
                    child: Stack(
                      children: [
                        Positioned(
                          left: 0,
                          top: 0,
                          child: Container(
                            width: 206,
                            height: 76,
                            decoration: ShapeDecoration(
                              color: const Color(0xFFFFFDF5) /* color-card */,
                              shape: RoundedRectangleBorder(
                                side: BorderSide(
                                  width: 3,
                                  color: const Color(0xFF7A5233) /* color-border */,
                                ),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              shadows: [
                                BoxShadow(
                                  color: Color(0xFF7A5233),
                                  blurRadius: 0,
                                  offset: Offset(0, 5),
                                  spreadRadius: 0,
                                )
                              ],
                            ),
                          ),
                        ),
                        Positioned(
                          child: Container(
                            alignment: Alignment.center,
                            width: 200,
                            height: 76,
                            child: Text(
                              '菜品圖鑑',
                              style: TextStyle(
                                color: const Color(0xFF4A3222),
                                fontSize: widget.game.isLargeFont ? 38 : 30,
                                fontFamily: 'Noto Sans TC',
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              
              // 翻牌區：第 1 級 3×2、第 2、3 級 3×3、第 4 級 4×3、第 5 級 4×4
              Positioned(
                left: 352,
                top: 104,
                child: SizedBox(
                  width: 600,
                  height: 372,
                  child: Center(
                    child: Wrap(
                      spacing: 14,
                      runSpacing: 14,
                      children: [
                        for (int i = 0; i < gridItems.length; i++)
                          _card(i, cardW, cardH),
                      ],
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 24,
                top: 12,
                child: Container(
                  width: 318,
                  height: 72,
                  child: Stack(
                    children: [
                      Positioned(
                        left: 0,
                        top: 0,
                        child: Container(
                          width: 318,
                          height: 72,
                          decoration: ShapeDecoration(
                            color: const Color(0xFFFFFDF5) /* color-card */,
                            shape: RoundedRectangleBorder(
                              side: BorderSide(
                                width: 3,
                                color: const Color(0xFF7A5233) /* color-border */,
                              ),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            shadows: [
                              BoxShadow(
                                color: Color(0x2D4A3222),
                                blurRadius: 18,
                                offset: Offset(0, 6),
                                spreadRadius: 0,
                              )
                            ],
                          ),
                        ),
                      ),
                      Positioned(
                          right: 50,
                          top: -2,
                          child: Container(
                            width: 318,
                            height: 72,
                            alignment: Alignment.center,
                            child: Text(
                              '巷口柑仔店',
                              style: TextStyle(
                                color: const Color(0xFF4A3222) /* color-text */,
                                fontSize: widget.game.isLargeFont ? 37 : 34,
                                fontFamily: 'Noto Serif TC',
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                        Positioned(
                          left: 95,
                          child: Container(
                            width: 318,
                            height: 72,
                            alignment: Alignment.center,
                            child: Text(
                              '第 ${widget.game.currentDay} 天',
                              style: TextStyle(
                                color: const Color(0xFFA9783F) /* color-wood */,
                                fontSize: widget.game.isLargeFont ? 30 : 26,
                                fontFamily: 'Noto Sans TC',
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              Positioned(
                left: 24,
                top: 108,
                child: Container(
                  width: 300,
                  height: 492,
                  child: Stack(
                    children: [
                      Positioned(
                        left: 0,
                        top: 0,
                        child: Container(
                          width: 300,
                          height: 492,
                          decoration: ShapeDecoration(
                            color: const Color(0xFFFFFDF5) /* color-card */,
                            shape: RoundedRectangleBorder(
                              side: BorderSide(
                                width: 3,
                                color: const Color(0xFF7A5233) /* color-border */,
                              ),
                              borderRadius: BorderRadius.circular(28),
                            ),
                            shadows: [
                              BoxShadow(
                                color: Color(0x2D4A3222),
                                blurRadius: 18,
                                offset: Offset(0, 6),
                                spreadRadius: 0,
                              )
                            ],
                          ),
                        ),
                      ),
                      Positioned(
                        left: 28,
                        top: 17,
                        child: Text(
                          '今天的菜',
                          style: TextStyle(
                            color: const Color(0xFF7A5233) /* color-border */,
                            fontSize: widget.game.isLargeFont ? 30 : 22,
                            fontFamily: 'Noto Sans TC',
                            fontWeight: FontWeight.w500,
                            height: 1.45,
                          ),
                        ),
                      ),
                      Positioned(
                        left: 28,
                        top: 52,
                        child: Text(
                          widget.game.currentOrder?.name ?? '',
                          style: TextStyle(
                            color: const Color(0xFF4A3222) /* color-text */,
                            fontSize: widget.game.isLargeFont ? 50 : 44,
                            fontFamily: 'Noto Serif TC',
                            fontWeight: FontWeight.w700,
                            height: 1.30,
                          ),
                        ),
                      ),
                      Positioned(
                        left: 28,
                        top: 122,
                        child: Text(
                          previewing ? (widget.game.sideHint ? '要記住這幾樣' : '先記住位置') : '還要找 ${neededCount - foundCount} 樣',
                          style: TextStyle(
                            color: const Color(0xFF4A3222) /* color-text */,
                            fontSize: widget.game.isLargeFont ? 36 : 30,
                            fontFamily: 'Noto Sans TC',
                            fontWeight: FontWeight.w500,
                            height: 1.50,
                          ),
                        ),
                      ),
                      // 旁邊的小提示：要記、要找的是哪幾樣（找到的變綠色打勾）；收起來時換成「顯示提示」按鈕
                      Positioned(
                        left: 22,
                        top: 170,
                        child: widget.game.sideHint ? Row(
                          children: [
                            for (final ing in widget.game.currentOrder!.ingredients)
                              () {
                                final n = neededCount;
                                final w = ((256 - 8 * (n - 1)) / n).clamp(56.0, 78.0);
                                final found = gridItems.asMap().entries.any((e) => e.value.name == ing.name && cardState.length > e.key && cardState[e.key] == 2);
                                return Container(
                                  margin: const EdgeInsets.only(right: 8),
                                  width: w,
                                  height: 92,
                                  decoration: BoxDecoration(
                                    color: found ? const Color(0xFFDCEBD3) : const Color(0xFFFFFDF5),
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(width: found ? 4 : 2, color: found ? const Color(0xFF3F7A4A) : const Color(0xFF7A5233)),
                                  ),
                                  child: Stack(clipBehavior: Clip.none, children: [
                                    Center(
                                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                                        SizedBox(width: 46, height: 46, child: Image.asset(ing.imagePath, fit: BoxFit.contain)),
                                        FittedBox(fit: BoxFit.scaleDown, child: Text(ing.name, style: const TextStyle(color: Color(0xFF4A3222), fontSize: 20, fontFamily: 'Noto Serif TC', fontWeight: FontWeight.w700))),
                                      ]),
                                    ),
                                    if (found)
                                      const Positioned(right: -6, top: -8, child: CircleAvatar(radius: 13, backgroundColor: Color(0xFF3F7A4A), child: Text('✓', style: TextStyle(color: Color(0xFFFFFDF5), fontSize: 16, fontWeight: FontWeight.w700)))),
                                  ]),
                                );
                              }(),
                          ],
                        ) : GestureDetector(
                          onTap: () {
                            setState(() {
                              widget.game.sideHint = true;
                              widget.game.hintOfferStreak = 0;
                              currentFeedback = '好，提示開回來了，旁邊看得到要找哪幾樣。';
                            });
                            widget.game.saveProgress();
                            Feel.say(widget.game, currentFeedback);
                          },
                          child: Container(
                            width: 256,
                            height: 86,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: const Color(0xFFFFFDF5),
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(width: 3, color: const Color(0xFF7A5233)),
                            ),
                            child: const Column(mainAxisSize: MainAxisSize.min, children: [
                              Text('顯示提示', style: TextStyle(color: Color(0xFF4A3222), fontSize: 28, fontFamily: 'Noto Sans TC', fontWeight: FontWeight.w700)),
                              Text('旁邊列出要找哪幾樣', style: TextStyle(color: Color(0xFF7A5233), fontSize: 18, fontFamily: 'Noto Sans TC')),
                            ]),
                          ),
                        ),
                      ),
                      Positioned(
                        left: 92,
                        top: 356,
                        child: Container(
                          width: 116,
                          height: 128,
                          child: Image.asset(
                            'lib/assets/images/grandma_$grandmaExpression.png', 
                            fit: BoxFit.contain,
                          ),
                        ),
                      ),
                      Positioned(
                        left: 28,
                        top: 274,
                        child: GestureDetector(
                          onTap: previewing ? _coverShelf : _showHint,
                          child: Container(
                          width: 244,
                          height: 76,
                          child: Stack(
                            children: [
                              Positioned(
                                left: 0,
                                top: 0,
                                child: Container(
                                  width: 244,
                                  height: 76,
                                  decoration: ShapeDecoration(
                                    color: previewing
                                        ? const Color(0xFFB84E14)
                                        : const Color(0xFFFFFDF5) /* color-card */,
                                    shape: RoundedRectangleBorder(
                                      side: BorderSide(
                                        width: 3,
                                        color: previewing
                                            ? const Color(0xFFB84E14)
                                            : const Color(0xFF7A5233) /* color-border */,
                                      ),
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                    shadows: [
                                      BoxShadow(
                                        color: previewing
                                            ? const Color(0xFF7E3209)
                                            : const Color(0xFF7A5233),
                                        blurRadius: 0,
                                        offset: const Offset(0, 5),
                                        spreadRadius: 0,
                                      )
                                    ],
                                  ),
                                ),
                              ),
                              Positioned(
                                child: Container(
                                  alignment: Alignment.center,
                                  child: Text(
                                    previewing ? '我記好了' : '看提示',
                                    style: TextStyle(
                                      color: previewing
                                          ? const Color(0xFFFFFDF5)
                                          : const Color(0xFF4A3222) /* color-text */,
                                      fontSize: widget.game.isLargeFont ? 36 : 30,
                                      fontFamily: 'Noto Sans TC',
                                      fontWeight: FontWeight.w700,
                                      height: 1.20,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // 孫子的提示框 (有文字時才顯示)
              if (currentFeedback.isNotEmpty)
                Positioned(
                  left: 352,
                  top: 486,
                  child: Container(
                    width: 580,
                    height: 123,
                    decoration: ShapeDecoration(
                      // 對的時候綠底，錯的時候橘底
                      color: lastClickIsCorrect == true 
                             ? const Color(0xFFDCEBD3) 
                             : const Color(0xFFF3D5B5),
                      shape: RoundedRectangleBorder(
                        side: BorderSide(
                          width: 3,
                          color: lastClickIsCorrect == true 
                                 ? const Color(0xFF3F7A4A) 
                                 : const Color(0xFFB84E14),
                        ),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      shadows: const [
                        BoxShadow(
                          color: Color(0x2D4A3222),
                          blurRadius: 18,
                          offset: Offset(0, 6),
                          spreadRadius: 0,
                        )
                      ],
                    ),
                    child: Row(
                      children: [
                        // 👇 關鍵修正：拔掉 Positioned，直接用 Container，並用 margin 替代 left 和 top
                        Container(
                          margin: const EdgeInsets.only(left: 10, top: 7, right: 15), 
                          width: 96.72,
                          height: 115.94,
                          child: Image.asset(
                            'lib/assets/images/boy_$boyExpression.png', 
                            fit: BoxFit.contain,
                          ),
                        ),
                        Expanded(
                          child: Text(
                            currentFeedback,
                            style: TextStyle(
                              color: const Color(0xFF4A3222),
                              fontSize: widget.game.isLargeFont ? 30 : 22,
                              fontFamily: 'Noto Sans TC',
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
            
          ),
        ),
      ),
    );
  }
}