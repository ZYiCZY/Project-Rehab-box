// 【負責人：張芷瑜（12/7 起接手快樂格，原本朱俞璇）】
import 'package:flame/extensions.dart';
import 'package:mystore/core/avatar_images.dart';
import 'package:flutter/material.dart';
import 'package:mystore/main_game.dart';
import 'package:mystore/core/feel.dart'; // 新增
import 'dart:async';
import 'dart:math';

class FindGameMemorize extends StatefulWidget {

  final MyStoreGame game;
  const FindGameMemorize({super.key, required this.game});

  @override
  State<FindGameMemorize> createState() => _FindGameMemorizeState();
}


class _FindGameMemorizeState extends State<FindGameMemorize> {
  int grandmaExpression = 0;

  Timer? _grandmaTimer;
  final Random _random = Random();

  @override
  void initState() {
    super.initState();
    widget.game.memorizeStart = DateTime.now(); // 新增：開始記憶的時間
    final o = widget.game.currentOrder;
    if (o != null) Feel.say(widget.game, '${o.name}要用${o.ingredients.map((e) => e.name).join('、')}'); // 新增：唸出食材
    
    void scheduleGrandmaNext() {
      if (grandmaExpression == 0) {
        int longWait = 5 + _random.nextInt(5); 
        _grandmaTimer = Timer(Duration(seconds: longWait), () {
          if (!mounted) return;
          setState(() {
            grandmaExpression = 3; 
          });
          scheduleGrandmaNext();
        });
      } else {
        int shortWait = 1 + _random.nextInt(2); 
        _grandmaTimer = Timer(Duration(seconds: shortWait), () {
          if (!mounted) return;
          setState(() {
            grandmaExpression = 0; 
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
                                image: artImageProvider("lib/assets/images/background_0.jpg"),
                                fit: BoxFit.cover,
                              ),
                            ),
                          ),
                        ),
                        Positioned(
                          left: 0,
                          top: 0,
                          child: Opacity(
                            opacity: 0.35,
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
                  left: 26,
                  top: 401,
                  child: Container(
                    width: 176,
                    height: 211,
                    child: avatarImage(
                      'lib/assets/images/grandma_$grandmaExpression.png', 
                      fit: BoxFit.contain,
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
                                fontFamily: 'Noto Sans TC',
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
                  left: 230,
                  top: 116,
                  child: Container(
                    width: 730,
                    height: 470,
                    child: Stack(
                      children: [
                        Positioned(
                          left: 0,
                          top: 0,
                          child: Container(
                            width: 730,
                            height: 470,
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
                          left: 0,
                          top: 40,
                          child: SizedBox(
                            width: 730,
                            child: Text(
                              '${widget.game.currentOrder?.name ?? ""}要用這些：',
                              textAlign: TextAlign.center,
                              style:  TextStyle(
                                color:const Color(0xFF4A3222),
                                fontSize: widget.game.isLargeFont ? 50 : 44,
                                fontFamily: 'Noto Sans TC',
                                fontWeight: FontWeight.w700,
                                height: 1.30,
                              ),
                            ),
                          ),
                        ),
                        Positioned(
                          left: 0,
                          top: 315,
                          child: SizedBox(
                            width: 730,
                            child: Text(
                              '記好了再按，慢慢來沒關係。',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: const Color(0xFF7A5233) /* color-border */,
                                fontSize: widget.game.isLargeFont ? 34 : 26,
                                fontFamily: 'Noto Sans TC',
                                fontWeight: FontWeight.w500,
                                height: 1.50,
                              ),
                            ),
                          ),
                        ),
                        Positioned(
                          left: 24,
                          top: 368,
                          child: GestureDetector(
                            onTap: () {
                              // 新增：記錄看了幾秒才按「記住了」
                              final start = widget.game.memorizeStart;
                              widget.game.memorizeSeconds = start == null ? 0 : DateTime.now().difference(start).inMilliseconds / 1000;
                              widget.game.cardStart = DateTime.now();
                              widget.game.roundWrong = 0;
                              widget.game.roundHint = 0;
                              widget.game.overlays.remove('FindGameMemorize');
                              widget.game.overlays.add('FindGameCard');
                            },
                            child: Container(
                              width: 330,
                              height: 76,
                              child: Stack(
                                children: [
                                  Positioned(
                                    left: 0,
                                    top: 0,
                                    child: Container(
                                      width: 330, // 原本 360 被外框裁掉右邊圓角，旁邊加了備料按鈕後更明顯
                                      height: 76,
                                      decoration: ShapeDecoration(
                                        color: const Color(0xFFB84E14) /* color-primary */,
                                        shape: RoundedRectangleBorder(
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
                                      child: Text(
                                        '記住了，開始找',
                                        style: TextStyle(
                                          color: const Color(0xFFFFFDF5) /* color-card */,
                                          fontSize: widget.game.isLargeFont ? 38 : 30,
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
                        // v4 題目四：備料模式（9 選 3）與翻牌並列，示範設定
                        Positioned(
                          left: 376,
                          top: 368,
                          child: GestureDetector(
                            onTap: () {
                              final start = widget.game.memorizeStart;
                              widget.game.memorizeSeconds = start == null ? 0 : DateTime.now().difference(start).inMilliseconds / 1000;
                              widget.game.overlays.remove('FindGameMemorize');
                              widget.game.overlays.add('FindGamePrep');
                            },
                            child: Container(
                              width: 330,
                              height: 76,
                              alignment: Alignment.center,
                              decoration: ShapeDecoration(
                                color: const Color(0xFFFFFDF5),
                                shape: RoundedRectangleBorder(
                                  side: const BorderSide(width: 3, color: Color(0xFFB84E14)),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                              ),
                              child: Text(
                                '備料挑戰（9 選 3）',
                                style: TextStyle(
                                  color: const Color(0xFFB84E14),
                                  fontSize: widget.game.isLargeFont ? 34 : 28,
                                  fontFamily: 'Noto Sans TC',
                                  fontWeight: FontWeight.w700,
                                  height: 1.20,
                                ),
                              ),
                            ),
                          ),
                        ),
                        // 12/7：食材不一定是 3 樣（2–4 樣都可以），改成依食譜排一排
                        Positioned(
                          left: 20,
                          top: 132,
                          width: 690,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              for (final ing in widget.game.currentOrder!.ingredients)
                                Container(
                                  width: widget.game.currentOrder!.ingredients.length >= 4 ? 150 : 190,
                                  height: 150,
                                  margin: const EdgeInsets.symmetric(horizontal: 14),
                                  decoration: ShapeDecoration(
                                    color: const Color(0xFFFFFDF5),
                                    shape: RoundedRectangleBorder(side: const BorderSide(width: 3, color: Color(0xFF7A5233)), borderRadius: BorderRadius.circular(22)),
                                  ),
                                  child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                                    SizedBox(width: 58, height: 58, child: avatarImage(ing.imagePath, fit: BoxFit.contain)),
                                    const SizedBox(height: 4),
                                    FittedBox(fit: BoxFit.scaleDown, child: Text(ing.name, style: TextStyle(color: const Color(0xFF4A3222), fontSize: widget.game.isLargeFont ? 44 : 36, fontFamily: 'Noto Sans TC', fontWeight: FontWeight.w700, height: 1.2))),
                                  ]),
                                ),
                            ],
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