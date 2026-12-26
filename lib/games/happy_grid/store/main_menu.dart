// 【負責人：張芷瑜（12/7 起接手快樂格，原本朱俞璇）】
import 'package:flame/extensions.dart';
import 'package:mystore/core/avatar_images.dart';
import 'package:mystore/core/hub_store.dart';
import 'package:flutter/material.dart';
import 'package:mystore/main_game.dart';
import 'dart:async';
import 'dart:math';
import 'package:flutter/services.dart';

class MainMenu extends StatefulWidget {
  
  final MyStoreGame game;
  const MainMenu({super.key, required this.game});

  @override
  State<MainMenu> createState() => _MainMenuState();
}

class _MainMenuState extends State<MainMenu> {
  int auntExpression = 0;
  int boyExpression = 0;

  Timer? _auntTimer;
  Timer? _boyTimer;
  final Random _random = Random();

  @override
  void initState() {
    super.initState();
    
    void scheduleGrandmaNext() {
      if (auntExpression == 0) {
        int longWait = 15 + _random.nextInt(10); 
        _auntTimer = Timer(Duration(seconds: longWait), () {
          if (!mounted) return;
          setState(() {
            auntExpression = _random.nextBool() ? 1 : 3; 
          });
          scheduleGrandmaNext();
        });
      } else {
        int shortWait = 1 + _random.nextInt(1); 
        _auntTimer = Timer(Duration(seconds: shortWait), () {
          if (!mounted) return;
          setState(() {
            auntExpression = 0; 
          });
          scheduleGrandmaNext();
        });
      }
    }

    void scheduleBoyNext() {
      if (boyExpression == 0) {
        int longWait = 15 + _random.nextInt(10); 
        _boyTimer = Timer(Duration(seconds: longWait), () {
          if (!mounted) return;
          setState(() {
            boyExpression = _random.nextBool() ? 1 : 3; 
          });
          scheduleBoyNext();
        });
      } else {
        int shortWait = 1 + _random.nextInt(1); 
        _boyTimer = Timer(Duration(seconds: shortWait), () {
          if (!mounted) return;
          setState(() {
            boyExpression = 0; 
          });
          scheduleBoyNext();
        });
      }
    }

    scheduleGrandmaNext();
    scheduleBoyNext();
  }

  @override
  void dispose() {
    _auntTimer?.cancel();
    _boyTimer?.cancel();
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
                      ],
                    ),
                  ),
                ),
                Positioned(
                  left: 565,
                  top: 336.25,
                  child: Container(
                    width: 220,
                    height: 263.75,
                    child: avatarImage(
                      shopAuntAsset(auntExpression), 
                      fit: BoxFit.contain,
                    ),
                  ),
                ),
                Positioned(
                  left: 776,
                  top: 357,
                  child: Container(
                    width: 195,
                    height: 233.75,
                    child: avatarImage(
                      HubStore.companionAsset(boyExpression), 
                      fit: BoxFit.contain,
                    ),
                  ),
                ),


                // 新增：回到四大模組首頁
                Positioned(
                  left: 586,
                  top: 20,
                  child: GestureDetector(
                    onTap: () {
                      widget.game.overlays.clear();
                      widget.game.overlays.add('HubMenu');
                    },
                    child: Container(
                      width: 170,
                      height: 76,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFFDF5),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: const Color(0xFF7A5233), width: 3),
                        boxShadow: const [BoxShadow(color: Color(0xFF7A5233), offset: Offset(0, 5))],
                      ),
                      child: Text('回首頁', style: TextStyle(color: const Color(0xFF4A3222), fontSize: widget.game.isLargeFont ? 34 : 28, fontFamily: 'Noto Sans TC', fontWeight: FontWeight.w700)),
                    ),
                  ),
                ),

                //設定按鈕
                Positioned(
                  left: 776,
                  top: 20,
                  child: GestureDetector(
                    onTap: () {
                      print("點擊了設定"); 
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
                                color: const Color(0xFFFFFDF5),
                                shape: RoundedRectangleBorder(
                                  side: BorderSide(width: 3, color: const Color(0xFF7A5233)),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                shadows: [
                                  BoxShadow(color: Color(0xFF7A5233), offset: Offset(0, 5))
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
                  left: 56,
                  top: 42,
                  child: Container(
                    width: 500,
                    height: 540,
                    child: Stack(
                      children: [
                        Positioned(
                          left: 0,
                          top: 0,
                          child: Container(
                            width: 500,
                            height: 540,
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
                          left: 48,
                          top: 26,
                          // 新增：給研究者用——長按標題，把遊玩紀錄複製到剪貼簿
                          child: GestureDetector(
                            onLongPress: () async {
                              // 經使用者同意後才匯出（報告表 10）
                              final ok = await showDialog<bool>(context: context, builder: (c) => AlertDialog(
                                title: const Text('匯出研究資料'),
                                content: const Text('要把這台裝置上的柑仔店遊玩紀錄（成績、難度、時間）複製出來，提供給研究分析使用嗎？不含照片與錄音。'),
                                actions: [
                                  TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('不同意')),
                                  TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('我同意')),
                                ],
                              ));
                              if (ok != true || !context.mounted) return;
                              await Clipboard.setData(ClipboardData(text: widget.game.exportLog()));
                              if (!context.mounted) return;
                              ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                                content: Text('已複製 ${widget.game.playLog.length} 筆遊玩紀錄'),
                              ));
                            },
                          child: Text(
                            '巷口柑仔店',
                            style: TextStyle(
                              color: const Color(0xFF4A3222) /* color-text */,
                              fontSize: widget.game.isLargeFont ? 72 : 64,
                              fontFamily: 'Noto Sans TC',
                              fontWeight: FontWeight.w700,
                              height: 1.25,
                            ),
                          ),
                          ),
                        ),
                        Positioned(
                          left: 48,
                          top: 118,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                            decoration: BoxDecoration(
                              color: const Color(0xFFDCEBD3),
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(color: const Color(0xFF3F7A4A), width: 1.5),
                            ),
                            child: Text(
                              '練記憶・記住要買的東西',
                              style: TextStyle(
                                color: const Color(0xFF3F7A4A),
                                fontSize: widget.game.isLargeFont ? 22 : 19,
                                fontFamily: 'Noto Sans TC',
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                        Positioned(
                          left: 48,
                          top: 164,
                          child: SizedBox(
                            width: 420,
                            child: Text(
                              '今天，也來店裡坐坐吧。',
                              style: TextStyle(
                                color: const Color(0xFF4A3222) /* color-text */,
                                fontSize: widget.game.isLargeFont ? 32 : 28,
                                fontFamily: 'Noto Sans TC',
                                fontWeight: FontWeight.w500,
                                height: 1.35,
                              ),
                              textAlign: TextAlign.left,
                            ),
                          ),
                        ),


                        //開店囉按鈕
                        Positioned(
                          left: 48,
                          top: 236,
                          child: GestureDetector(
                            onTap: () {
                              widget.game.generateNewOrder();

                              widget.game.overlays.remove('MainMenu');
                              widget.game.overlays.add('FindGameEat');
                            },
                            child: Container(
                              width: 404,
                              height: 76,
                              child: Stack(
                                children: [
                                  Positioned(
                                    left: 0,
                                    top: 0,
                                    child: Container(
                                      width: 404,
                                      height: 76,
                                      decoration: ShapeDecoration(
                                        color: const Color(0xFFB84E14),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(20),
                                        ),
                                        shadows: [
                                          BoxShadow(color: Color(0xFF7A5233), offset: Offset(0, 5))
                                        ],
                                      ),
                                    ),
                                  ),
                                  Positioned(
                                    child: Container(
                                      alignment: Alignment.center,
                                      child: Text(
                                        '開店囉',
                                        style: TextStyle(
                                          color: const Color(0xFFFFFDF5),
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


                        // 備料挑戰按鈕（9 張選 3 張，入口要明顯，拍影片/問卷用）
                        Positioned(
                          left: 48,
                          top: 330,
                          child: GestureDetector(
                            onTap: () {
                              widget.game.generateNewOrder();
                              widget.game.overlays.remove('MainMenu');
                              widget.game.overlays.add('FindGamePrep');
                            },
                            child: Container(
                              width: 404,
                              height: 76,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: const Color(0xFFFFFDF5),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(color: const Color(0xFFB84E14), width: 4),
                                boxShadow: const [BoxShadow(color: Color(0xFF7A5233), offset: Offset(0, 5))],
                              ),
                              child: Text(
                                '備料挑戰（9 選 3）',
                                style: TextStyle(
                                  color: const Color(0xFFB84E14),
                                  fontSize: widget.game.isLargeFont ? 38 : 30,
                                  fontFamily: 'Noto Sans TC',
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                        ),

                        // 怎麼玩按鈕
                        Positioned(
                          left: 48,
                          top: 424,
                          child: GestureDetector(
                            onTap: () {
                              widget.game.overlays.remove('MainMenu');
                              widget.game.overlays.add('FindTutorialMenu'); 
                            },
                            child: Container(
                              width: 404,
                              height: 76,
                              child: Stack(
                                children: [
                                  Positioned(
                                    left: 0,
                                    top: 0,
                                    child: Container(
                                      width: 404,
                                      height: 76,
                                      decoration: ShapeDecoration(
                                        color: const Color(0xFFFFFDF5),
                                        shape: RoundedRectangleBorder(
                                          side: BorderSide(width: 3, color: const Color(0xFF7A5233)),
                                          borderRadius: BorderRadius.circular(20),
                                        ),
                                        shadows: [
                                          BoxShadow(color: Color(0xFF7A5233), offset: Offset(0, 5))
                                        ],
                                      ),
                                    ),
                                  ),
                                  Positioned(
                                    child: Container(
                                      alignment: Alignment.center,
                                      child: Text(
                                        '怎麼玩',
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