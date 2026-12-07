// 【負責人：張芷瑜（共用檔案，大家都可以改，改之前在群組說一聲）】
import 'package:flame/game.dart';
import 'dart:math'; 
import 'package:mystore/games/happy_grid/store/recipe_data.dart'; 
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

class MyStoreGame extends FlameGame {
  Recipe? currentOrder;
  Recipe? selectedRecipe;
  List<Recipe> cookedDishes = []; 
  int currentDay = 1; // 改為從存檔讀取（第一次為 1）

  // ===== 新增：難度與遊玩紀錄 =====
  // 找食材難度：1＝原本玩法；2＝格子只有圖、沒有字；3＝只有圖＋每找到一樣就重新洗牌
  int findLevel = 1;
  int perfectStreak = 0;
  DateTime? memorizeStart;
  double memorizeSeconds = 0;
  // 12/7 新增：翻牌旁邊的小提示（要找哪幾樣）。長者連續 3 道菜都沒翻錯、沒看提示，孫子會問要不要收起來；收起來後隨時可以按回來
  bool sideHint = true;
  int hintOfferStreak = 0;
  bool offerHintOff = false; // 下一道菜開始時問一次
  /// 最高難度看食材圖夠不夠：12 種以上開 12 張、16 種以上開 16 張
  int get maxFindLevel {
    final n = allAvailableIngredients.length; // 配對翻牌：8 種開到 8 對（第 5 級）
    return n >= 8 ? 5 : (n >= 6 ? 4 : (n >= 5 ? 3 : 2));
  }
  int roundPairs = 3; // 這一局有幾對（升降級門檻跟著牌數調整）
  DateTime? cardStart;
  int roundWrong = 0;
  int roundHint = 0;
  List<Map<String, dynamic>> playLog = [];
  String? levelMessage; // 升降級時給孫子說的話
  bool isLargeFont = true; // 預設大字，長者不用自己調    
  bool isSoundOn = true;  
  bool isReadAloudOn = true;

  final Random _random = Random();

  //食材資料庫
  final List<Ingredient> allAvailableIngredients = [
    Ingredient(name: '番茄', imagePath: 'lib/assets/images/food_tomato.png'),
    Ingredient(name: '雞蛋', imagePath: 'lib/assets/images/food_egg.png'),
    Ingredient(name: '蔥', imagePath: 'lib/assets/images/food_green_onion.png'),
    Ingredient(name: '高麗菜', imagePath: 'lib/assets/images/food_cabbage.png'),
    Ingredient(name: '胡蘿蔔', imagePath: 'lib/assets/images/food_carrot.png'),
    Ingredient(name: '香菇', imagePath: 'lib/assets/images/food_mushroom.png'),
    Ingredient(name: '豆腐', imagePath: 'lib/assets/images/food_tofu.png'), 
    Ingredient(name: '茄子', imagePath: 'lib/assets/images/food_eggplant.png'),
    Ingredient(name: '玉米', imagePath: 'lib/assets/images/food_corn.png'),
    // 12/7 從 Figma「原始素材圖」裁出來的（同一套畫風）
    Ingredient(name: '青江菜', imagePath: 'lib/assets/images/food_bokchoy.png'),
    // 不是食材、只當翻牌的干擾牌（店裡本來就有的東西）；湊滿 12 種才能開 12 張牌
    Ingredient(name: '種子袋', imagePath: 'lib/assets/images/item_seed_bag.png'),
    Ingredient(name: '澆水壺', imagePath: 'lib/assets/images/item_watering_can.png'),
  ];
  
  // 食譜資料庫
  final List<Recipe> allRecipes = [
    Recipe(
      id: '001',
      name: '番茄炒蛋',
      dishImagePath: 'lib/assets/images/dish_tomato_egg.png', 
      recipeImagePath: 'lib/assets/images/recipe_tomato_egg.png',
      ingredients: [
        Ingredient(name: '番茄', imagePath: 'lib/assets/images/food_tomato.png'),
        Ingredient(name: '雞蛋', imagePath: 'lib/assets/images/food_egg.png'),
        Ingredient(name: '蔥', imagePath: 'lib/assets/images/food_green_onion.png'),
      ],
      description: '家常味道，慢慢煮也很好。'
    ),
    Recipe(
      id: '002',
      name: '炒高麗菜',
      dishImagePath: 'lib/assets/images/dish_fried_cabbage.png',
      recipeImagePath: 'lib/assets/images/recipe_fried_cabbage.png',
      ingredients: [
        Ingredient(name: '高麗菜', imagePath: 'lib/assets/images/food_cabbage.png'),
        Ingredient(name: '胡蘿蔔', imagePath: 'lib/assets/images/food_carrot.png'),
        Ingredient(name: '香菇', imagePath: 'lib/assets/images/food_mushroom.png'),
      ],
      description: '鮮甜高麗菜，慢炒越炒越香。'
    ),
    Recipe(
      id: '003',
      name: '蔥花蛋',
      dishImagePath: 'lib/assets/images/dish_onion_egg.png',
      recipeImagePath: 'lib/assets/images/recipe_onion_egg.png',
      ingredients: [
        Ingredient(name: '雞蛋', imagePath: 'lib/assets/images/food_egg.png'),
        Ingredient(name: '蔥', imagePath: 'lib/assets/images/food_green_onion.png'),
        Ingredient(name: '香菇', imagePath: 'lib/assets/images/food_mushroom.png'),
      ],
      description: '經典家常菜，簡單又美味。'
    ),
    // 12/7 新增：菜圖從 Figma「原始素材圖」裁出來；一道菜要找幾樣不一定是 3 樣
    Recipe(
      id: '004',
      name: '炒青江菜',
      dishImagePath: 'lib/assets/images/dish_bokchoy.png',
      recipeImagePath: 'lib/assets/images/recipe_bokchoy.png',
      ingredients: [
        Ingredient(name: '青江菜', imagePath: 'lib/assets/images/food_bokchoy.png'),
      ],
      description: '自己種的青江菜，清炒最對味。'
    ),
  ];

  // 隨機抽單
  void generateNewOrder() {
    final random = Random();
    int randomIndex = random.nextInt(allRecipes.length);
    currentOrder = allRecipes[randomIndex];
    print('孫子點了：${currentOrder!.name}');
  }

  // ===== 新增：存檔 =====
  static const _key = 'mystore_progress_v1';

  Future<void> loadProgress() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_key);
      if (raw == null) return;
      final d = jsonDecode(raw) as Map<String, dynamic>;
      currentDay = d['day'] ?? 1;
      findLevel = d['findLevel'] ?? 1;
      sideHint = d['sideHint'] ?? true;
      hintOfferStreak = d['hintOfferStreak'] ?? 0;
      perfectStreak = d['perfectStreak'] ?? 0;
      isLargeFont = d['largeFont'] ?? true;
      isSoundOn = d['sound'] ?? true;
      isReadAloudOn = d['readAloud'] ?? true;
      final counts = Map<String, dynamic>.from(d['counts'] ?? {});
      for (final r in allRecipes) {
        r.completedCount = counts[r.id] ?? 0;
      }
      playLog = (d['log'] as List? ?? []).map((e) => Map<String, dynamic>.from(e)).toList();
    } catch (e) {
      print('讀取存檔失敗：$e');
    }
  }

  Future<void> saveProgress() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key, jsonEncode({
        'day': currentDay,
        'findLevel': findLevel,
        'sideHint': sideHint,
      'pairs': roundPairs,
        'hintOfferStreak': hintOfferStreak,
        'perfectStreak': perfectStreak,
        'largeFont': isLargeFont,
        'sound': isSoundOn,
        'readAloud': isReadAloudOn,
        'counts': {for (final r in allRecipes) r.id: r.completedCount},
        'log': playLog,
      }));
    } catch (e) {
      print('存檔失敗：$e');
    }
  }

  // 每完成一道菜記錄一筆，並依表現調整難度
  void finishRound(Recipe recipe) {
    final now = DateTime.now();
    final findSec = cardStart == null ? 0 : now.difference(cardStart!).inMilliseconds / 1000;
    playLog.add({
      'time': now.toIso8601String(),
      'day': currentDay,
      'recipe': recipe.name,
      'level': findLevel,
      'memorizeSec': double.parse(memorizeSeconds.toStringAsFixed(1)),
      'findSec': double.parse(findSec.toStringAsFixed(1)),
      'wrong': roundWrong,
      'hint': roundHint,
      'sideHint': sideHint,
    });
    levelMessage = null;
    // 12/7 配對翻牌：配錯次數跟牌數有關，所以門檻跟著對數調整：
    //   配錯「對數的三分之一」以內、沒看提示 → 順利（連 2 道升一級）；配錯次數比對數還多 → 降一級
    final smooth = roundWrong <= roundPairs ~/ 3 && roundHint == 0;
    if (smooth) {
      perfectStreak++;
      if (perfectStreak >= 2 && findLevel < maxFindLevel) {
        findLevel++;
        perfectStreak = 0;
        levelMessage = '好厲害！這次牌變多了，';
      }
    } else {
      perfectStreak = 0;
      if (roundWrong > roundPairs && findLevel > 1) {
        findLevel--;
        levelMessage = '這次牌少一點，慢慢來。';
      }
    }
    // 旁邊提示：開著提示、這道菜沒翻錯也沒看提示 → 連續 3 道就問要不要收起來
    if (sideHint && smooth) {
      hintOfferStreak++;
      if (hintOfferStreak >= 3) offerHintOff = true;
    } else {
      hintOfferStreak = 0;
    }
    saveProgress();
  }

  String exportLog() => const JsonEncoder.withIndent('  ').convert(playLog);

  @override
  Future<void> onLoad() async {
    super.onLoad();
    await loadProgress();
    // 其他初始化...
  }
}