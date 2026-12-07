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
  static int foundCount = 0; // 這道菜要用的食材配到幾樣
  static List<bool?> gridStatus = []; // 舊版用，翻牌版不用
  // 翻牌狀態：0＝蓋著、1＝翻開（還沒配對）、2＝配對成功
  static List<int> cardState = [];
  static bool previewing = true; // 一開始先看清楚位置，按「我記好了」才蓋牌
  static Set<int> peek = {}; // 「看提示」暫時翻開的那一對
  static List<int> openCards = []; // 目前翻開、還沒判斷的牌（最多兩張）
  bool busy = false; // 兩張不一樣時等一下再蓋回去，這段時間不能點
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

  // ===== 配對翻牌（12/7 定案）=====
  // 玩法：先全部翻開給長者看，按「我記好了」全部蓋起來（牌背一模一樣）；
  //       一次翻兩張，一樣就配對成功、留著不蓋；不一樣就亮一下再蓋回去。全部配完，這道菜就煮得出來。
  // 牌裡一定有這道菜要用的食材（旁邊的小提示會打勾），其他是店裡的別的東西。
  // 難度（findLevel，最少 3 對，越來越多）：
  //   第 1 級：3 對（6 張，3×2）　第 2 級：4 對（8 張，4×2）　第 3 級：5 對（10 張，5×2）
  //   第 4 級：6 對（12 張，4×3）　第 5 級：8 對（16 張，4×4）；第 3 級起看的時候只有圖、沒有字
  // 提醒：文獻整理裡「翻牌配對」沒有找到訓練效果的研究，報告只能寫「長者玩得來」，不能寫有效。
  int get pairCount {
    final want = const {1: 3, 2: 4, 3: 5, 4: 6, 5: 8}[widget.game.findLevel] ?? 3;
    return want.clamp(neededCount, widget.game.allAvailableIngredients.length);
  }
  int get cardCount => pairCount * 2;
  int get cols => switch (cardCount) { <= 6 => 3, 10 => 5, _ => 4 };
  double get cardW => ((600 - 14 * (cols - 1)) / cols).floorToDouble();
  double get cardH => switch (cardCount) { <= 10 => 150, <= 12 => 112, _ => 82 };
  bool get showNames => widget.game.findLevel < 3;
  bool _needed(Ingredient i) => widget.game.currentOrder!.ingredients.any((c) => c.name == i.name);
  int get neededCount => widget.game.currentOrder!.ingredients.length;
  int get pairsLeft => cardState.where((s) => s != 2).length ~/ 2;

  void _generateGridItems() {
    final correctIngredients = widget.game.currentOrder!.ingredients;
    final others = widget.game.allAvailableIngredients.where((i) => !correctIngredients.any((c) => c.name == i.name)).toList()..shuffle();
    final kinds = [...correctIngredients, ...others.take(pairCount - correctIngredients.length)];
    gridItems = [...kinds, ...kinds]..shuffle();
    cardState = List.filled(gridItems.length, 0);
    openCards = [];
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
          : '提示收起來了！先記住位置，再一次翻兩張找一樣的。';
    });
    Feel.say(g, currentFeedback);
  }

  // 「我記好了」：全部蓋起來，開始翻
  void _coverShelf() {
    setState(() {
      previewing = false;
      isShelfCovered = true;
      widget.game.cardStart = DateTime.now(); // 配對的時間從蓋牌開始算
      currentFeedback = '牌蓋起來囉！一次翻兩張，找出一樣的。';
      Feel.sfx(widget.game, 'tap');
      Feel.say(widget.game, currentFeedback);
    });
  }

  // 「看提示」：把一對還沒配到的牌翻開一下（優先這道菜要用的）
  void _showHint() {
    if (previewing || busy || openCards.isNotEmpty) return;
    final left = [for (int i = 0; i < gridItems.length; i++) if (cardState[i] == 0) gridItems[i].name].toSet().toList()..shuffle();
    if (left.isEmpty) return;
    left.sort((x, y) => (_needed(gridItems.firstWhere((g) => g.name == y)) ? 1 : 0) - (_needed(gridItems.firstWhere((g) => g.name == x)) ? 1 : 0));
    final name = left.first;
    setState(() {
      peek = {for (int i = 0; i < gridItems.length; i++) if (gridItems[i].name == name && cardState[i] == 0) i};
      widget.game.roundHint++;
      grandmaExpression = 0;
      boyExpression = 1;
      currentFeedback = '偷偷告訴您，$name在亮起來的這兩張！';
      Feel.say(widget.game, currentFeedback);
    });
    Timer(const Duration(milliseconds: 1600), () {
      if (mounted) setState(() => peek = {});
    });
  }

  void _onIngredientTap(int index) {
    if (previewing || busy) return;
    if (cardState[index] != 0 || openCards.contains(index)) return;
    Feel.sfx(widget.game, 'tap');
    setState(() {
      peek = {};
      cardState[index] = 1;
      openCards.add(index);
      if (openCards.length == 1) currentFeedback = '這張是${gridItems[index].name}，另一張${gridItems[index].name}在哪裡呢？';
    });
    if (openCards.length < 2) return;

    final a = openCards[0], b = openCards[1];
    final item = gridItems[a];
    if (item.name == gridItems[b].name) {
      final needed = _needed(item);
      setState(() {
        openCards = [];
        cardState[a] = 2;
        cardState[b] = 2;
        lastClickIsCorrect = true;
        grandmaExpression = 1;
        boyExpression = 1;
        if (needed) foundCount++;
        final left = pairsLeft;
        Feel.sfx(widget.game, left == 0 ? 'clear' : 'correct');
        currentFeedback = left == 0
            ? '太棒了！全部配對完成，可以煮${widget.game.currentOrder!.name}了！'
            : (needed ? '配對成功！${item.name}是這道菜要用的，還剩 $left 對。' : '配對成功！還剩 $left 對。');
        Feel.say(widget.game, currentFeedback);
      });
      if (pairsLeft == 0) {
        Timer(const Duration(milliseconds: 1100), () {
          if (!mounted) return;
          _lastOrderName = null; // 下一道菜就算同名，也重新洗牌
          final finishedRecipe = widget.game.currentOrder!;
          widget.game.cookedDishes.add(finishedRecipe);
          final isFirstTime = finishedRecipe.completedCount == 0;
          finishedRecipe.completedCount++;
          widget.game.roundPairs = pairCount;
          widget.game.finishRound(finishedRecipe); // 記錄這一局、調整難度、存檔
          widget.game.overlays.remove('FindGameCard');
          widget.game.overlays.add(isFirstTime ? 'FindRecipeFirstUnlock' : 'FindGameCook');
        });
      }
    } else {
      // 兩張不一樣：亮 1.2 秒讓長者看清楚，再蓋回去
      busy = true;
      widget.game.roundWrong++;
      Feel.sfx(widget.game, 'wrong');
      setState(() {
        lastClickIsCorrect = false;
        grandmaExpression = 5;
        boyExpression = 0;
        currentFeedback = '一張${gridItems[a].name}、一張${gridItems[b].name}，不一樣喔，記住位置再試一次！';
      });
      Timer(const Duration(milliseconds: 1200), () {
        if (!mounted) return;
        setState(() {
          cardState[a] = 0;
          cardState[b] = 0;
          openCards = [];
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
        color: st == 2 ? const Color(0xFFDCEBD3) : (st == 1 && busy ? const Color(0xFFF3D5B5) : const Color(0xFFFFFDF5)),
        shape: RoundedRectangleBorder(
          side: BorderSide(width: (st == 2 || lit) ? 6 : 3, color: lit ? const Color(0xFFE3A72F) : (st == 2 ? const Color(0xFF3F7A4A) : (st == 1 && busy ? const Color(0xFFB84E14) : const Color(0xFF7A5233)))),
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
    // 牌背：用 Figma「美術素材與匯出」頁的 obj_card_back（糖果紙圖案），每張一模一樣
    final back = ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: Image.asset('lib/assets/images/obj_card_back.png', width: w, height: h, fit: BoxFit.fill),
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
                    previewing ? '先記住食材在哪裡' : '一次翻兩張，找出一樣的',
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
              
              // 翻牌區：3 對 3×2、4 對 4×2、5 對 5×2、6 對 4×3、8 對 4×4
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
                          previewing ? '先記住位置' : '還剩 $pairsLeft 對',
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