// 【負責人：朱俞璇】
import 'package:flutter/material.dart';
import 'package:mystore/main_game.dart';
import 'package:mystore/games/happy_grid/store/recipe_data.dart'; 
import 'dart:async';
import 'dart:math';
import 'package:mystore/core/feel.dart'; // 新增：音效與語音

class FindGameCard extends StatefulWidget {
  
  final MyStoreGame game;
  const FindGameCard({super.key, required this.game});
  
  @override
  State<FindGameCard> createState() => _FindGameCardState();
}

class _FindGameCardState extends State<FindGameCard> {

  static String? _lastOrderName;
  static List<Ingredient> gridItems = []; 
  static int foundCount = 0; 
  static List<bool?> gridStatus = [];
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
      gridStatus = List.filled(9, null);
      isShelfCovered = false;
      currentFeedback = _isCoverMode
          ? '進階挑戰！先記住貨架上食材的位置，記好了按「我記好了」喔！'
          : (widget.game.levelMessage ?? ''); // 新增：升降級時孫子說一句
      widget.game.levelMessage = null;
      lastClickIsCorrect = null;
      hintIndex = null;
      
      _generateGridItems();
      if (_isCoverMode) Feel.say(widget.game, currentFeedback);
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

  //生成九宮格
  void _generateGridItems() {
    final correctIngredients = widget.game.currentOrder!.ingredients;

    List<Ingredient> wrongIngredients = widget.game.allAvailableIngredients
        .where((i) => !correctIngredients.any((c) => c.name == i.name))
        .toList();
    
    wrongIngredients.shuffle(); 

    gridItems = [
      ...correctIngredients,
      ...wrongIngredients.take(6)
    ];
    gridItems.shuffle();
  }

  // 新增：「看提示」——讓一樣還沒找到的食材亮起來
  void _showHint() {
    final order = widget.game.currentOrder!.ingredients;
    final remaining = <int>[];
    for (int i = 0; i < gridItems.length; i++) {
      if (gridStatus[i] != true && order.any((o) => o.name == gridItems[i].name)) remaining.add(i);
    }
    if (remaining.isEmpty) return;
    remaining.shuffle();
    setState(() {
      hintIndex = remaining.first;
      widget.game.roundHint++;
      grandmaExpression = 0;
      boyExpression = 1;
      currentFeedback = '找找看亮起來的那一格，是不是「${gridItems[hintIndex!].name}」？';
      Feel.say(widget.game, currentFeedback);
    });
  }

  // 新增：進階難度開始蓋牌記位置
  void _coverShelf() {
    setState(() {
      isShelfCovered = true;
      currentFeedback = '貨架蓋起來囉！憑記憶點出今天的食材在哪一格吧！';
      Feel.sfx(widget.game, 'tap');
      Feel.say(widget.game, currentFeedback);
    });
  }

  // 點擊格子
  void _onIngredientTap(int index) {
    if (_isCoverMode && !isShelfCovered) return; // 進階模式預覽中先不扣分
    if (gridStatus[index] != null) return;

    final clickedIngredient = gridItems[index];
    final orderIngredients = widget.game.currentOrder!.ingredients;
    final isCorrect = orderIngredients.any((i) => i.name == clickedIngredient.name);

    setState(() {
      lastClickIsCorrect = isCorrect;
      
      if (index == hintIndex) hintIndex = null;
      if (isCorrect) {
        Feel.sfx(widget.game, foundCount == 2 ? 'clear' : 'correct'); // 新增
        gridStatus[index] = true;
        foundCount++;
        int leftCount = 3 - foundCount;

        grandmaExpression = 1;
        boyExpression = 1;
        
        if (leftCount > 0) {
          currentFeedback = '答對了！${clickedIngredient.name}找到了，再找 $leftCount 樣。';
        } else {
          currentFeedback = '太棒了！全部都找齊囉！';
          
          final finishedRecipe = widget.game.currentOrder!;
          widget.game.cookedDishes.add(finishedRecipe);

          bool isFirstTime = finishedRecipe.completedCount == 0;
          finishedRecipe.completedCount++;
          widget.game.finishRound(finishedRecipe); // 新增：記錄這一局、調整難度、存檔
          if (isFirstTime) {
            print("首次完成！解鎖新圖鑑！");
            widget.game.overlays.remove('FindGameCard');
            widget.game.overlays.add('FindRecipeFirstUnlock');
          } else {
            widget.game.overlays.remove('FindGameCard');
            widget.game.overlays.add('FindGameCook');
          }
        }
      } else {
        gridStatus[index] = false;
        widget.game.roundWrong++; // 新增：記錄答錯次數
        Feel.sfx(widget.game, 'wrong');

        grandmaExpression = 5;
        boyExpression = 0;
        
        final orderIngredients = widget.game.currentOrder!.ingredients;

        List<String> remainingIngredientNames = [];
        for (var ingredient in orderIngredients) {
          int gridIndex = gridItems.indexWhere((item) => item.name == ingredient.name);
          if (gridIndex != -1 && gridStatus[gridIndex] != true) {
            remainingIngredientNames.add(ingredient.name);
          }
        }
        String hintName = "";
        if (remainingIngredientNames.isNotEmpty) {
           remainingIngredientNames.shuffle();
           hintName = remainingIngredientNames.first;
        }
        if (hintName.isNotEmpty) {
           currentFeedback = '這是${clickedIngredient.name}喔，再找找看有沒有$hintName！';
        } else {
           currentFeedback = '這是${clickedIngredient.name}喔，再檢查看看！';
        }
      }
    });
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
                    '點一下你覺得對的食材',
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
              
              Positioned(
                left: 352,
                top: 108,
                child: SizedBox(
                  width: 600,
                  child: Wrap(
                    spacing: 14,
                    runSpacing: 14, 
                    children: List.generate(9, (index) {
                      final item = gridItems[index];
                      final status = gridStatus[index];
                      return GestureDetector(
                        onTap: () => _onIngredientTap(index),
                        child: Stack(
                          clipBehavior: Clip.none, 
                          children: [
                            Container(
                              width: 184,
                              height: 112,
                              decoration: ShapeDecoration(
                                color: status == true 
                                       ? const Color(0xFFDCEBD3) 
                                       : (status == false ? const Color(0xFFF3D5B5) : const Color(0xFFFFFDF5)),
                                shape: RoundedRectangleBorder(
                                  side: BorderSide(
                                    width: (status == true || index == hintIndex) ? 6 : 3,
                                    color: index == hintIndex
                                           ? const Color(0xFFE3A72F)
                                           : status == true 
                                           ? const Color(0xFF3F7A4A) 
                                           : (status == false ? const Color(0xFFB84E14) : const Color(0xFF7A5233)),
                                  ),
                                  borderRadius: BorderRadius.circular(22),
                                ),
                              ),
                              child: (_isCoverMode && isShelfCovered && status == null)
                                  ? Container(
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFA9783F),
                                        borderRadius: BorderRadius.circular(18),
                                      ),
                                      child: Container(
                                        margin: const EdgeInsets.all(10),
                                        decoration: BoxDecoration(
                                          borderRadius: BorderRadius.circular(12),
                                          border: Border.all(color: const Color(0xFFFFFDF5).withValues(alpha: .6), width: 2),
                                        ),
                                        alignment: Alignment.center,
                                        child: Text(
                                          index == hintIndex ? '在這裡喔' : '？',
                                          style: TextStyle(
                                            color: const Color(0xFFFFFDF5),
                                            fontSize: index == hintIndex ? 26 : 44,
                                            fontFamily: 'Noto Serif TC',
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                    )
                                  : Stack(
                                      children: [
                                        Positioned(
                                          left: (widget.game.findLevel < 2 || status != null) ? 63 : 47,
                                          top: (widget.game.findLevel < 2 || status != null) ? 2 : 8,
                                          child: SizedBox(
                                            width: (widget.game.findLevel < 2 || status != null) ? 58 : 90,
                                            height: (widget.game.findLevel < 2 || status != null) ? 58 : 90,
                                            child: Image.asset(
                                              item.imagePath,
                                              fit: BoxFit.contain,
                                            ),
                                          ),
                                        ),
                                        if (widget.game.findLevel < 2 || status != null) Positioned(
                                          left: 0,
                                          top: 64,
                                          width: 184,
                                          child: Text(
                                            item.name,
                                            textAlign: TextAlign.center,
                                            style:  TextStyle(
                                              color:const Color(0xFF4A3222),
                                              fontSize: widget.game.isLargeFont ? 34 : 30,
                                              fontFamily: 'Noto Serif TC',
                                              fontWeight: FontWeight.w700,
                                              height: 1.35,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                            ),
                            
                            if (status != null)
                              Positioned(
                                right: -8, 
                                top: -10,
                                child: Container(
                                  width: 40,
                                  height: 40,
                                  decoration: BoxDecoration(
                                    color: status == true ? const Color(0xFF3F7A4A) : const Color(0xFFB84E14),
                                    shape: BoxShape.circle,
                                  ),
                                  child: Center(
                                    child: Text(
                                      status == true ? '✓' : '?',
                                      style: const TextStyle(
                                        color: Color(0xFFFFFDF5),
                                        fontSize: 24,
                                        fontFamily: 'Noto Sans TC',
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      );
                    }),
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
                          (_isCoverMode && !isShelfCovered) ? '先記貨架位置' : '還要找 ${3 - foundCount} 樣',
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
                          onTap: (_isCoverMode && !isShelfCovered) ? _coverShelf : _showHint,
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
                                    color: (_isCoverMode && !isShelfCovered)
                                        ? const Color(0xFFB84E14)
                                        : const Color(0xFFFFFDF5) /* color-card */,
                                    shape: RoundedRectangleBorder(
                                      side: BorderSide(
                                        width: 3,
                                        color: (_isCoverMode && !isShelfCovered)
                                            ? const Color(0xFFB84E14)
                                            : const Color(0xFF7A5233) /* color-border */,
                                      ),
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                    shadows: [
                                      BoxShadow(
                                        color: (_isCoverMode && !isShelfCovered)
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
                                    (_isCoverMode && !isShelfCovered) ? '我記好了' : '看提示',
                                    style: TextStyle(
                                      color: (_isCoverMode && !isShelfCovered)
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