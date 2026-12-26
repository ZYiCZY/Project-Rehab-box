// 【負責人：張芷瑜（共用檔案，大家都可以改，改之前在群組說一聲）】
import 'package:flame/game.dart';
import 'dart:math'; 
import 'package:mystore/games/happy_grid/store/recipe_data.dart'; 
import 'dart:convert';
import 'package:mystore/core/hub_store.dart';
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
  /// 配對翻牌：3 → 4 → 5 → 6 → 8 對（牌上只有這道菜的食材，份量變多）
  int get maxFindLevel => 5;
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
  ];

  // 隨機抽單
  void generateNewOrder() {
    final random = Random();
    int randomIndex = random.nextInt(allRecipes.length);
    currentOrder = allRecipes[randomIndex];
    print('孫子點了：${currentOrder!.name}');
  }

  // ===== 新增：存檔 =====
  String? _owner;

  Future<void> loadProgress(String id) async {
    final prefs = await SharedPreferences.getInstance();
    if (HubStore.profileId != id) return;
    _owner = id;
    currentOrder = selectedRecipe = null;
    cookedDishes.clear();
    currentDay = findLevel = 1;
    perfectStreak = roundWrong = roundHint = 0;
    levelMessage = null;
    cardStart = memorizeStart = null;
    isLargeFont = isSoundOn = isReadAloudOn = true;
    playLog = [];
    for (final recipe in allRecipes) {
      recipe.completedCount = 0;
    }
    try {
      final raw = prefs.getString(HubStore.cookingKey(id));
      final d = jsonDecode(raw ?? '{}') as Map<String, dynamic>;
      final defaults = jsonDecode(prefs.getString('cooking_device') ?? '{}') as Map;
      currentDay = d['day'] ?? 1;
      findLevel = ((d['findLevel'] ?? 1) as int).clamp(1, maxFindLevel);
      perfectStreak = d['perfectStreak'] ?? 0;
      isLargeFont = d['largeFont'] ?? defaults['largeFont'] ?? true;
      isSoundOn = d['sound'] ?? defaults['sound'] ?? true;
      isReadAloudOn = d['readAloud'] ?? defaults['readAloud'] ?? true;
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
      final id = _owner;
      if (id == null || id != HubStore.profileId) return;
      final snapshot = jsonEncode({
        'day': currentDay,
        'findLevel': findLevel,
        'perfectStreak': perfectStreak,
        'largeFont': isLargeFont,
        'sound': isSoundOn,
        'readAloud': isReadAloudOn,
        'counts': {for (final r in allRecipes) r.id: r.completedCount},
        'log': playLog,
      });
      final prefs = await SharedPreferences.getInstance();
      if (HubStore.profiles.any((p) => p['id'] == id)) {
        await prefs.setString(HubStore.cookingKey(id), snapshot);
      }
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
      'pairs': roundPairs,
    });
    levelMessage = null;
    // 依報告的統一規則（同 lib/core/adaptive.dart）：答錯降一級、連續答對三次升一級。
    //   這一道「答對」＝配錯在對數的三分之一以內、而且沒看提示；否則算答錯。
    final smooth = roundWrong <= roundPairs ~/ 3 && roundHint == 0;
    final from = findLevel;
    if (smooth) {
      perfectStreak++;
      if (perfectStreak >= 3 && findLevel < maxFindLevel) {
        findLevel++;
        perfectStreak = 0;
        levelMessage = '好厲害！這次牌變多了，';
      }
    } else {
      perfectStreak = 0;
      if (findLevel > 1) {
        findLevel--;
        levelMessage = '這次牌少一點，慢慢來。';
      }
    }
    if (findLevel != from) {
      HubStore.level['find'] = findLevel;
      HubStore.log.add({'time': now.toIso8601String(), 'game': 'find_level', 'from': from, 'to': findLevel});
    }
    saveProgress();
  }

  String exportLog() => const JsonEncoder.withIndent('  ').convert(playLog);


}