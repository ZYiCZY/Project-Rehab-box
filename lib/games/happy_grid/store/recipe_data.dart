// 【負責人：張芷瑜（12/7 起接手快樂格，原本朱俞璇）】

// 定義食材
class Ingredient {
  final String name;       // 食材名稱 (例如: 番茄)
  final String imagePath;  // 食材圖片路徑；備料新食材暫無圖，空字串=只顯示文字
  final String category;   // 類別（蔬菜/蛋豆/菇類/辛香/根莖…），干擾策略 B 用

  Ingredient({required this.name, required this.imagePath, this.category = ''});
}

// 定義食譜
class Recipe {
  final String id;
  final String name;
  final String dishImagePath;
  final String recipeImagePath;
  final List<Ingredient> ingredients;
  /// 這道菜其他版本會用的食材名：干擾項不得選這些（選了其實也算對，會污染計分）。
  final List<String> variantIngredientNames;
  final String description;
  int completedCount;

  Recipe({
    required this.id,
    required this.name,
    required this.dishImagePath,
    required this.recipeImagePath,
    required this.ingredients,
    this.variantIngredientNames = const [],
    required this.description,
    this.completedCount = 0, 
  });
}

// ===== 題目四「備料」示範資料（v4）=====
// 食材池擴到 15 種、菜 9 道（原 3 道 + 新 6 道組合），只供備料模式，
// 不影響原本翻牌/食譜選單。新食材暫無圖片，卡片顯示文字（不借用別的食材圖）。
Ingredient _ing(String name, String cat, [String img = '']) =>
    Ingredient(name: name, category: cat, imagePath: img);

final prepIngredients = <Ingredient>[
  _ing('番茄', '蔬菜', 'lib/assets/images/food_tomato.png'),
  _ing('雞蛋', '蛋豆', 'lib/assets/images/food_egg.png'),
  _ing('蔥', '辛香', 'lib/assets/images/food_green_onion.png'),
  _ing('高麗菜', '蔬菜', 'lib/assets/images/food_cabbage.png'),
  _ing('胡蘿蔔', '根莖', 'lib/assets/images/food_carrot.png'),
  _ing('香菇', '菇類', 'lib/assets/images/food_mushroom.png'),
  _ing('豆腐', '蛋豆', 'lib/assets/images/food_tofu.png'),
  _ing('茄子', '蔬菜', 'lib/assets/images/food_eggplant.png'),
  _ing('玉米', '蔬菜', 'lib/assets/images/food_corn.png'),
  _ing('青江菜', '蔬菜'),
  _ing('菠菜', '蔬菜'),
  _ing('洋蔥', '辛香'),
  _ing('馬鈴薯', '根莖'),
  _ing('紅椒', '蔬菜'),
  _ing('蒜頭', '辛香'),
];

Ingredient prepIngredient(String name) =>
    prepIngredients.firstWhere((e) => e.name == name);

Recipe _prepRecipe(String id, String name, List<String> ings,
        {List<String> variants = const []}) =>
    Recipe(
      id: id, name: name, dishImagePath: '', recipeImagePath: '',
      ingredients: [for (final n in ings) prepIngredient(n)],
      variantIngredientNames: variants,
      description: '備料示範設定',
    );

final prepRecipes = <Recipe>[
  _prepRecipe('p01', '番茄炒蛋', ['番茄', '雞蛋', '蔥'], variants: ['洋蔥']),
  _prepRecipe('p02', '炒高麗菜', ['高麗菜', '胡蘿蔔', '香菇'], variants: ['蒜頭']),
  _prepRecipe('p03', '蔥花蛋', ['雞蛋', '蔥', '香菇']),
  _prepRecipe('p04', '玉米炒蛋', ['玉米', '雞蛋', '蔥'], variants: ['胡蘿蔔']),
  _prepRecipe('p05', '茄子炒豆腐', ['茄子', '豆腐', '蒜頭'], variants: ['蔥']),
  _prepRecipe('p06', '菠菜炒香菇', ['菠菜', '香菇', '蒜頭']),
  _prepRecipe('p07', '馬鈴薯炒胡蘿蔔', ['馬鈴薯', '胡蘿蔔', '洋蔥']),
  _prepRecipe('p08', '青江菜炒豆腐', ['青江菜', '豆腐', '蒜頭'], variants: ['香菇']),
  _prepRecipe('p09', '紅椒炒玉米', ['紅椒', '玉米', '洋蔥']),
];

/// 手寫小相似度表（0–1，示範設定、非量測值）：外觀/類別相近、容易混淆的配對。
const ingredientSimilarityTable = <String, double>{
  '番茄|紅椒': .85, '高麗菜|青江菜': .8, '青江菜|菠菜': .75,
  '蔥|蒜頭': .7, '蔥|洋蔥': .65, '洋蔥|蒜頭': .7,
  '胡蘿蔔|馬鈴薯': .65, '玉米|雞蛋': .55, '豆腐|雞蛋': .6,
  '茄子|香菇': .5, '高麗菜|菠菜': .6, '番茄|茄子': .55,
};

double ingredientSimilarity(Ingredient a, Ingredient b) {
  if (a.name == b.name) return 1;
  final v = ingredientSimilarityTable['${a.name}|${b.name}'] ??
      ingredientSimilarityTable['${b.name}|${a.name}'];
  if (v != null) return v;
  return (a.category.isNotEmpty && a.category == b.category) ? .45 : .1;
}
