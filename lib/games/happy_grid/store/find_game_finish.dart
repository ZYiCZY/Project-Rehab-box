// 【負責人：張芷瑜（12/7 起接手快樂格，原本朱俞璇）】
import 'package:flutter/material.dart';
import 'package:mystore/core/avatar_images.dart';
import 'package:mystore/core/hub_store.dart';
import 'package:mystore/main_game.dart';
import 'package:mystore/home/hub_menu.dart';
import 'dart:async';
import 'dart:math';

class FindGameFinish extends StatefulWidget {

  final MyStoreGame game;
  const FindGameFinish({super.key, required this.game});

  @override
  State<FindGameFinish> createState() => _FindGameFinishState();
}

class _FindGameFinishState extends State<FindGameFinish> {
  int oneExpression = 1;
  int twoExpression = 0;

  Timer? _oneTimer;
  Timer? _twoTimer;
  final Random _random = Random();

  @override
  void initState() {
    super.initState();
    
    void scheduleOneNext() {
      if (oneExpression == 1) {
        int longWait = 6 + _random.nextInt(5); 
        _oneTimer = Timer(Duration(seconds: longWait), () {
          if (!mounted) return;
          setState(() {
            oneExpression = 0; 
          });
          scheduleOneNext();
        });
      } else {
        int shortWait = 2 + _random.nextInt(2); 
        _oneTimer = Timer(Duration(seconds: shortWait), () {
          if (!mounted) return;
          setState(() {
            oneExpression = 1; 
          });
          scheduleOneNext();
        });
      }
    }

    void scheduleTwoNext() {
      if (twoExpression == 0) {
        int longWait = 4 + _random.nextInt(4); 
        _twoTimer = Timer(Duration(seconds: longWait), () {
          if (!mounted) return;
          setState(() {
            twoExpression = 1; 
          });
          scheduleTwoNext();
        });
      } else {
        int shortWait = 2 + _random.nextInt(3); 
        _twoTimer = Timer(Duration(seconds: shortWait), () {
          if (!mounted) return;
          setState(() {
            twoExpression = 0; 
          });
          scheduleTwoNext();
        });
      }
    }

    scheduleOneNext();
    scheduleTwoNext();
  }

  @override
  void dispose() {
    _oneTimer?.cancel();
    _twoTimer?.cancel();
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
                            opacity: 0.45,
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
                  left: 95.28,
                  top: 436.54,
                  child: Container(
                    width: 151.36,
                    height: 181.46,
                    child: avatarImage(
                      shopAuntAsset(oneExpression), 
                      fit: BoxFit.contain,
                    ),
                  ),
                ),
                Positioned(
                  left: 254.64,
                  top: 399.56,
                  child: Container(
                    width: 182.32,
                    height: 218.44,
                    child: avatarImage(
                      shopUncleAsset(twoExpression), 
                      fit: BoxFit.contain,
                    ),
                  ),
                ),
                Positioned(
                  left: 444.96,
                  top: 457.18,
                  child: Container(
                    width: 134.16,
                    height: 160.82,
                    child: avatarImage(
                      HubStore.companionAsset(twoExpression), 
                      fit: BoxFit.contain,
                    ),
                  ),
                ),
                Positioned(
                  left: 587.12,
                  top: 457.18,
                  child: Container(
                    width: 134.16,
                    height: 160.82,
                    child: avatarImage(
                      companionGirlAsset(oneExpression), 
                      fit: BoxFit.contain,
                    ),
                  ),
                ),
                Positioned(
                  left: 729.28,
                  top: 407.30,
                  child: Container(
                    width: 175.44,
                    height: 210.70,
                    child: avatarImage(
                      'lib/assets/images/avatar_7.png', 
                      fit: BoxFit.contain,
                    ),
                  ),
                ),
                Positioned(
                  left: 760,
                  top: 530,
                  child: GestureDetector(
                    onTap: () {
                      widget.game.overlays.add('FindRecipeMenu'); 
                    },
                    child: Container(
                      width: 220,
                      height: 76,
                      child: Stack(
                        children: [
                          Positioned(
                            left: 0,
                            top: 0,
                            child: Container(
                              width: 220,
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
                            left: 10,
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
                  left: 120,
                  top: 22,
                  child: Container(
                    width: 760,
                    height: 370,
                    child: Stack(
                      children: [
                        Positioned(
                          left: 0,
                          top: 0,
                          child: Container(
                            width: 760,
                            height: 370,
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
                          top: 22,
                          child: SizedBox(
                            width: 760,
                            child: Text(
                              '今天辛苦了！',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: const Color(0xFF4A3222) /* color-text */,
                                fontSize: widget.game.isLargeFont ? 50 : 44,
                                fontFamily: 'Noto Sans TC',
                                fontWeight: FontWeight.w700,
                                height: 1.30,
                              ),
                            ),
                          ),
                        ),
                        Positioned(
                          left: 10,
                          top: 82,
                          child: SizedBox(
                            width: 760,
                            child: Text(
                              '今天煮了 ${widget.game.cookedDishes.length} 道菜，${HubStore.companionLabel}吃得好開心。',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: const Color(0xFF4A3222) /* color-text */,
                                fontSize: widget.game.isLargeFont ? 38 : 30,
                                fontFamily: 'Noto Sans TC',
                                fontWeight: FontWeight.w500,
                                height: 1.50,
                              ),
                            ),
                          ),
                        ),
                        Positioned(
                          left: 30,
                          top: 135,
                          child: SizedBox(
                            width: 700,
                            child: SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(minWidth: 700),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: widget.game.cookedDishes.map((recipe) {
                                    return Padding(
                                      padding: const EdgeInsets.symmetric(horizontal: 30), 
                                      child: Column(
                                        children: [
                                          // 料理圖片
                                          Container(
                                            width: 100,
                                            height: 100,
                                            decoration: const BoxDecoration(
                                              shape: BoxShape.circle,
                                              color: Color(0xFFFFFDF5),
                                            ),
                                            child: avatarImage(recipe.dishImagePath, fit: BoxFit.contain),
                                          ),
                                          const SizedBox(height: 10),
                                          // 料理名稱
                                          Text(
                                            recipe.name,
                                            style:  TextStyle(
                                              color: const Color(0xFF4A3222),
                                              fontSize: widget.game.isLargeFont ? 30 : 25,
                                              fontFamily: 'Noto Sans TC',
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ],
                                      ),
                                    );
                                  }).toList(),
                                ),
                              ),
                            ),
                          ),
                        ),
                        Positioned(
                          left: 240,
                          top: 288,
                          child: GestureDetector(
                            onTap: () {
                              // 12/7：做完不回柑仔店選單，改成跟其他遊戲一樣：孫子講評的成果頁 → 回首頁，也算進今天的集點
                              final g = widget.game;
                              final dishes = g.cookedDishes.map((r) => r.name).toList();
                              final rounds = g.playLog.length >= dishes.length ? g.playLog.sublist(g.playLog.length - dishes.length) : g.playLog;
                              final secs = rounds.map((e) => (e['findSec'] as num?)?.toDouble() ?? 0).toList();
                              final avg = secs.isEmpty ? 0.0 : secs.reduce((a, b) => a + b) / secs.length;
                              final wrong = rounds.fold<int>(0, (a, e) => a + ((e['wrong'] as num?)?.toInt() ?? 0));
                              final hints = rounds.fold<int>(0, (a, e) => a + ((e['hint'] as num?)?.toInt() ?? 0));
                              g.cookedDishes.clear();
                              g.currentDay++;
                              g.saveProgress(); // 新增：存檔
                              showResult(g, 'store', '今天的菜都煮好了！', [
                                ['煮好的菜', dishes.isEmpty ? '—' : dishes.join('、')],
                                ['找食材平均', '${avg.toStringAsFixed(1)} 秒'],
                                ['翻錯', '$wrong 次'],
                                ['難度', '第 ${g.findLevel} 級'],
                              ], {
                                'sec': double.parse(avg.toStringAsFixed(1)),
                                'dishes': dishes,
                                'hints': hints,
                                'wrong': wrong,
                                'level': g.findLevel,
                              }, (p) {
                                if (p == null) return '這是第一次的紀錄，下次可以跟今天比一比！';
                                if (avg > 0 && avg < ((p['sec'] as num?)?.toDouble() ?? 999)) return '找食材比上次快了 ${(((p['sec'] as num).toDouble()) - avg).toStringAsFixed(1)} 秒！';
                                if (wrong < ((p['wrong'] as num?)?.toInt() ?? 0)) return '翻錯比上次少了 ${(p['wrong'] as num).toInt() - wrong} 次！';
                                return '跟上次差不多，每天練習都算數！';
                              });
                            },
                            child: Container(
                              width: 270,
                              height: 66,
                              child: Stack(
                                children: [
                                  Positioned(
                                    left: 0,
                                    top: 0,
                                    child: Container(
                                      width: 270,
                                      height: 66,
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
                                        '完成',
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