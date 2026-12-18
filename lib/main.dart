// 【負責人：張芷瑜（共用檔案，大家都可以改，改之前在群組說一聲）】
import 'package:flutter/material.dart';
import 'package:flame/game.dart';
import 'package:mystore/main_game.dart'; 
import 'package:mystore/games/happy_grid/store/main_menu.dart'; 
import 'package:mystore/games/happy_grid/store/find_setting_menu.dart';
import 'package:mystore/games/happy_grid/store/find_tutorial_menu.dart';
import 'package:mystore/games/happy_grid/store/find_game_eat.dart';
import 'package:mystore/games/happy_grid/store/find_game_memorize.dart';
import 'package:mystore/games/happy_grid/store/find_game_card.dart';
import 'package:mystore/games/happy_grid/store/find_game_cook.dart';
import 'package:mystore/games/happy_grid/store/find_game_relax.dart';
import 'package:mystore/games/happy_grid/store/find_game_finish.dart';
import 'package:mystore/games/happy_grid/store/find_recipe_firstunlock.dart';
import 'package:mystore/games/happy_grid/store/find_recipe_menu.dart';
import 'package:mystore/games/happy_grid/store/find_recipe_detail.dart';
// 新增：四大模組
import 'package:mystore/home/hub_menu.dart';
import 'package:mystore/home/login_page.dart';
import 'package:mystore/home/family_page.dart';
import 'package:mystore/home/memory_short.dart';
import 'package:mystore/games/happy_grid/game_mole.dart';
import 'package:mystore/games/tea/game_tea.dart';
import 'package:mystore/games/puzzle/game_puzzle.dart';
import 'package:mystore/games/breath/game_breath.dart';
import 'package:mystore/games/happy_grid/game_number.dart';
import 'package:mystore/games/breath/game_balloon.dart';
import 'package:mystore/core/ui.dart';
void main() {
  runApp(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(fontFamily: 'Noto Sans TC', fontFamilyFallback: const ['PingFang TC', 'Microsoft JhengHei']),
      builder: (context, child) => LandscapeGuard(child: child!), // 新增：手機直拿時提醒橫過來
      home: Scaffold(
        body: GameWidget<MyStoreGame>(
          game: MyStoreGame(), 

          overlayBuilderMap: {
            'MainMenu': (context, game) => MainMenu(game: game as MyStoreGame),
            'FindSettingMenu': (context, game) => FindSettingMenu(game: game as MyStoreGame),
            'FindTutorialMenu': (context, game) => FindTutorialMenu(game: game as MyStoreGame),
            'FindGameEat': (context, game) => FindGameEat(game: game as MyStoreGame),
            'FindGameMemorize': (context, game) => FindGameMemorize(game: game as MyStoreGame),
            'FindGameCard': (context, game) => FindGameCard(key: UniqueKey(), game: game as MyStoreGame),
            'FindGameCook': (context, game) => FindGameCook(game: game as MyStoreGame),
            'FindGameRelax': (context, game) => FindGameRelax(game: game as MyStoreGame),
            'FindGameFinish': (context, game) => FindGameFinish(game: game as MyStoreGame),
            'FindRecipeFirstUnlock': (context, game) => FindRecipeFirstUnlock(game: game as MyStoreGame),
            'FindRecipeMenu': (context, game) => FindRecipeMenu(game: game as MyStoreGame),
            'FindRecipeDetail': (context, game) => FindRecipeDetail(game: game as MyStoreGame),
            // 新增：四大模組首頁與遊戲
            'HubMenu': (context, game) => HubMenu(game: game as MyStoreGame),
            'LoginPage': (context, game) => LoginPage(game: game as MyStoreGame),
            'FamilyPage': (context, game) => FamilyPage(game: game as MyStoreGame),
            'MyRecords': (context, game) => FamilyPage(game: game as MyStoreGame, personalOnly: true),
            'GamePicker': (context, game) => GamePicker(game: game as MyStoreGame),
            'HubResult': (context, game) => HubResult(game: game as MyStoreGame),
            'Letters': (context, game) => Letters(game: game as MyStoreGame),
            'MemoryShort': (context, game) => MemoryShort(key: UniqueKey(), game: game as MyStoreGame),
            'GameMole': (context, game) => GameMole(key: UniqueKey(), game: game as MyStoreGame),
            'GameTea': (context, game) => GameTea(key: UniqueKey(), game: game as MyStoreGame),
            'GamePuzzle': (context, game) => GamePuzzle(key: UniqueKey(), game: game as MyStoreGame),
            'GameBreath': (context, game) => GameBreath(key: UniqueKey(), game: game as MyStoreGame),
            'GameNumber': (context, game) => GameNumber(key: UniqueKey(), game: game as MyStoreGame),
            'GameBalloon': (context, game) => GameBalloon(key: UniqueKey(), game: game as MyStoreGame),
          },

          initialActiveOverlays: const ['LoginPage'], // 共用平板每次啟動先選人
        ),
      ),
    ),
  );
}