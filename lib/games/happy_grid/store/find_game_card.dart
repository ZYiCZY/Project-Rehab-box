// 【負責人：朱俞璇】
import 'package:flutter/material.dart';
import 'package:mystore/main_game.dart';
import 'package:mystore/games/happy_grid/store/recipe_data.dart'; 
import 'dart:async';
import 'dart:math';
import 'dart:math' as math;
import 'package:mystore/core/feel.dart'; // 新增：音效與語音

class FindGameCard extends StatefulWidget {
  
  final MyStoreGame game;
  const FindGameCard({super.key, required this.game});
  
  @override
  State<FindGameCard> createState() => _FindGameCardState();
}

class _FindGameCardState extends State<FindGameCard> {

  static String? _lastOrderName;
  static List<Ingredient> gridItems = []; // 12/7 改成翻牌：每種食材兩張
  static int foundCount = 0; // 找到幾對「今天的菜」要用的食材
  static List<bool?> gridStatus = []; // 舊版用，翻牌版不用
  // 翻牌狀態：0＝蓋著、1＝翻開（還沒配對）、2＝配對成功（今天要用的）、3＝配對成功（今天用不到）
  static List<int> cardState = [];
  static List<int> openCards = []; // 目前翻開、還沒判斷的牌
  static bool previewing = true; // 一開始先看清楚位置，按「我記好了」才蓋牌
  static Set<int> peek = {}; // 「看提示」暫時翻開的那一對
  bool busy = false; // 兩張不一樣時，等一下再蓋回去，這段時間不能點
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
      openCards = [];
      peek = {};
      final lv = widget.game.levelMessage;
      currentFeedback = '${lv ?? ''}先記住食材在哪裡，記好了按「我記好了」。';
      widget.game.levelMessage = null;
      lastClickIsCorrect = null;
      hintIndex = null;

      _generateGridItems();
      Feel.say(widget.game, currentFeedback);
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

  // ===== 翻牌（12/7）=====
  // 玩法：今天的菜要 3 樣食材，每樣食材有兩張牌；先看清楚位置，蓋起來後翻兩張一樣的就配對成功。
  // 難度（findLevel，原本的自動升降規則照用）：
  //   第 1 級：3 對（6 張，只有今天要用的）
  //   第 2 級：4 對（8 張，多 1 對用不到的）
  //   第 3 級：6 對（12 張，多 3 對用不到的）
  // 不限時、不扣分；配到「用不到的」也不算錯，孫子只提醒一下。
  int get pairCount => switch (widget.game.findLevel) { 1 => 3, 2 => 4, _ => 6 };
  int get cols => pairCount == 3 ? 3 : 4;
  bool _needed(Ingredient i) => widget.game.currentOrder!.ingredients.any((c) => c.name == i.name);
  int get neededCount => widget.game.currentOrder!.ingredients.length;

  void _generateGridItems() {
    final correctIngredients = widget.game.currentOrder!.ingredients;
    final wrongIngredients = widget.game.allAvailableIngredients.where((i) => !correctIngredients.any((c) => c.name == i.name)).toList()..shuffle();
    final kinds = [...correctIngredients, ...wrongIngredients.take(pairCount - correctIngredients.length)];
    gridItems = [...kinds, ...kinds]..shuffle();
    cardState = List.filled(gridItems.length, 0);
  }

  // 「我記好了」：把牌蓋起來，開始翻
  void _coverShelf() {
    setState(() {
      previewing = false;
      isShelfCovered = true;
      widget.game.cardStart = DateTime.now(); // 找食材的時間從蓋牌開始算
      currentFeedback = '牌蓋起來囉！翻兩張一樣的，找出${widget.game.currentOrder!.ingredients.map((e) => e.name).join('、')}。';
      Feel.sfx(widget.game, 'tap');
      Feel.say(widget.game, currentFeedback);
    });
  }

  // 「看提示」：把一對還沒找到、今天要用的食材翻開一下
  void _showHint() {
    if (previewing || busy) return;
    final names = <String>{};
    for (int i = 0; i < gridItems.length; i++) {
      if (cardState[i] == 0 && _needed(gridItems[i])) names.add(gridItems[i].name);
    }
    if (names.isEmpty) return;
    final name = (names.toList()..shuffle()).first;
    setState(() {
      peek = {for (int i = 0; i < gridItems.length; i++) if (gridItems[i].name == name && cardState[i] == 0) i};
      widget.game.roundHint++;
      grandmaExpression = 0;
      boyExpression = 1;
      currentFeedback = '$name在亮起來的這兩張喔！';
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
      if (openCards.length == 1) {
        currentFeedback = '這張是${gridItems[index].name}，另一張${gridItems[index].name}在哪裡呢？';
      }
    });
    if (openCards.length < 2) return;

    final a = openCards[0], b = openCards[1];
    final item = gridItems[a];
    if (item.name == gridItems[b].name) {
      final needed = _needed(item);
      setState(() {
        openCards = [];
        cardState[a] = cardState[b] = needed ? 2 : 3;
        lastClickIsCorrect = true;
        if (needed) {
          foundCount++;
          grandmaExpression = 1;
          boyExpression = 1;
          final left = neededCount - foundCount;
          Feel.sfx(widget.game, left == 0 ? 'clear' : 'correct');
          currentFeedback = left > 0 ? '配對成功！${item.name}找到了，再找 $left 樣。' : '太棒了！全部都找齊囉！';
        } else {
          Feel.sfx(widget.game, 'correct');
          currentFeedback = '配對成功！不過${item.name}今天的菜用不到，先放旁邊。';
        }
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
      // 兩張不一樣：給長者看清楚 1.2 秒再蓋回去
      busy = true;
      widget.game.roundWrong++; // 配錯一次記一次（研究用；升降級規則見 main_game.finishRound）
      Feel.sfx(widget.game, 'wrong');
      setState(() {
        lastClickIsCorrect = false;
        grandmaExpression = 5;
        boyExpression = 0;
        currentFeedback = '一張${gridItems[a].name}、一張${gridItems[b].name}，不一樣喔，再試一次！';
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
        color: st == 2 ? const Color(0xFFDCEBD3) : (st == 3 ? const Color(0xFFEDE6D8) : const Color(0xFFFFFDF5)),
        shape: RoundedRectangleBorder(
          side: BorderSide(width: (st == 2 || lit) ? 6 : 3, color: lit ? const Color(0xFFE3A72F) : (st == 2 ? const Color(0xFF3F7A4A) : const Color(0xFF7A5233))),
          borderRadius: BorderRadius.circular(20),
        ),
      ),
      child: Opacity(
        opacity: st == 3 ? .5 : 1,
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          SizedBox(width: h * .52, height: h * .52, child: Image.asset(item.imagePath, fit: BoxFit.contain)),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(item.name, style: TextStyle(color: const Color(0xFF4A3222), fontSize: widget.game.isLargeFont ? 30 : 26, fontFamily: 'Noto Serif TC', fontWeight: FontWeight.w700, height: 1.2)),
          ),
        ]),
      ),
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
                    previewing ? '先記住食材在哪裡' : '翻兩張一樣的食材',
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
              
              // 翻牌區：第 1 級 3×2、第 2 級 4×2、第 3 級 4×3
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
                          _card(i, ((600 - 14 * (cols - 1)) / cols).floorToDouble(), pairCount == 6 ? 112 : 150),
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
                          previewing ? '先記住位置' : '還要找 ${neededCount - foundCount} 樣',
                          style: TextStyle(
                            color: const Color(0xFF4A3222) /* color-text */,
                            fontSize: widget.game.isLargeFont ? 36 : 30,
                            fontFamily: 'Noto Sans TC',
                            fontWeight: FontWeight.w500,
                            height: 1.50,
                          ),
                        ),
                      ),
                      Positioned(
                        left: 30,
                        top: 176,
                        child: Row(
                          children: List.generate(3, (index) {
                            bool isFound = index < foundCount;
                            return Container(
                              margin: const EdgeInsets.only(right: 12), 
                              width: 30,
                              height: 30,
                              decoration: ShapeDecoration(
                                color: isFound ? const Color(0xFF3F7A4A) : const Color(0xFFFFFDF5),
                                shape: OvalBorder(
                                  side: BorderSide(
                                    width: 3,
                                    color: isFound ? const Color(0xFF3F7A4A) : const Color(0xFF7A5233),
                                  ),
                                ),
                              ),
                            );
                          }),
                        ),
                      ),
                      Positioned(
                        left: 84.88,
                        top: 325.86,
                        child: Container(
                          width: 130.24,
                          height: 156.14,
                          child: Image.asset(
                            'lib/assets/images/grandma_$grandmaExpression.png', 
                            fit: BoxFit.contain,
                          ),
                        ),
                      ),
                      Positioned(
                        left: 28,
                        top: 228,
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