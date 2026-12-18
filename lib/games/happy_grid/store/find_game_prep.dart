// 題目四「備料」模式（v4）：看過食材後，9 張卡（3 正確 + 6 干擾）選出 3 張。
// 干擾策略為示範設定（非已驗證難度）：A 隨機 / B 同類別 / C 最容易混淆。
// 干擾項排除這道菜所有版本會用的食材。兩種計分都記錄：全對才給分、選對幾個給幾分。
import 'dart:math';
import 'package:mystore/core/avatar_images.dart';
import 'package:flutter/material.dart';
import 'package:mystore/main_game.dart';
import 'package:mystore/core/feel.dart';
import 'package:mystore/core/hub_store.dart';
import 'package:mystore/core/ui.dart';
import 'package:mystore/home/hub_menu.dart';
import 'package:mystore/games/happy_grid/store/recipe_data.dart';

enum PrepStrategy { random, sameCategory, confusable }

extension PrepStrategyLabel on PrepStrategy {
  String get code => switch (this) {
        PrepStrategy.random => 'A_random',
        PrepStrategy.sameCategory => 'B_same_category',
        PrepStrategy.confusable => 'C_confusable',
      };
  String get label => switch (this) {
        PrepStrategy.random => 'A 隨機',
        PrepStrategy.sameCategory => 'B 同類別',
        PrepStrategy.confusable => 'C 易混淆',
      };
}

/// 選 6 個干擾食材。排除正確食材與這道菜其他版本會用的食材。
List<Ingredient> chooseDistractors(
    Recipe recipe, List<Ingredient> pool, PrepStrategy strategy, Random rnd) {
  final excluded = {
    for (final e in recipe.ingredients) e.name,
    ...recipe.variantIngredientNames,
  };
  final candidates = pool.where((e) => !excluded.contains(e.name)).toList();
  double maxSim(Ingredient e) => recipe.ingredients
      .map((t) => ingredientSimilarity(e, t))
      .fold(0.0, max);
  switch (strategy) {
    case PrepStrategy.random:
      candidates.shuffle(rnd);
    case PrepStrategy.sameCategory:
      final cats = {for (final e in recipe.ingredients) e.category};
      final same = candidates.where((e) => cats.contains(e.category)).toList()
        ..shuffle(rnd);
      final rest = candidates.where((e) => !cats.contains(e.category)).toList()
        ..shuffle(rnd);
      candidates
        ..clear()
        ..addAll([...same, ...rest]);
    case PrepStrategy.confusable:
      candidates.sort((a, b) => maxSim(b).compareTo(maxSim(a)));
  }
  return candidates.take(6).toList();
}

class FindGamePrep extends StatefulWidget {
  final MyStoreGame game;
  const FindGamePrep({super.key, required this.game});
  @override
  State<FindGamePrep> createState() => _FindGamePrepState();
}

class _FindGamePrepState extends State<FindGamePrep> {
  final clock = ActivityClock();
  final rnd = Random();
  late final Recipe recipe;
  PrepStrategy strategy = PrepStrategy.random;
  List<Ingredient> cards = [];
  List<Ingredient> distractors = [];
  final selected = <String>{};
  bool done = false;
  String say = '';
  DateTime? startedAt;

  @override
  void initState() {
    super.initState();
    // 用目前點的菜（對應備料食譜表），找不到就用第一道。
    final orderName = widget.game.currentOrder?.name;
    recipe = prepRecipes.firstWhere((r) => r.name == orderName,
        orElse: () => prepRecipes.first);
    _deal();
    say = '備料時間：${recipe.name}要用哪 3 樣？從 9 張裡選 3 張。';
    Feel.say(widget.game, say);
  }

  void _deal() {
    distractors = chooseDistractors(recipe, prepIngredients, strategy, rnd);
    cards = [...recipe.ingredients, ...distractors]..shuffle(rnd);
    selected.clear();
    done = false;
    startedAt = clock.now;
  }

  @override
  void dispose() {
    clock.dispose();
    Feel.quiet();
    super.dispose();
  }

  void _toggle(Ingredient e) {
    if (done || clock.paused) return;
    setState(() {
      if (selected.contains(e.name)) {
        selected.remove(e.name);
      } else if (selected.length < 3) {
        selected.add(e.name);
      }
    });
  }

  void _submit() {
    if (done || selected.length != 3) return;
    final correctNames = {for (final e in recipe.ingredients) e.name};
    final partial = selected.where(correctNames.contains).length;
    final allOrNothing = partial == 3 ? 1 : 0;
    final sec = clock.now.difference(startedAt!).inMilliseconds / 1000;
    final sims = [
      for (final d in distractors)
        recipe.ingredients.map((t) => ingredientSimilarity(d, t)).fold(0.0, max)
    ];
    HubStore.log.add({
      'time': DateTime.now().toIso8601String(),
      'game': 'store_prep',
      'mode': 'prep_9choose3_v1',
      'recipe': recipe.name,
      'strategy': strategy.code,
      'distractorSimilarity': sims,
      'distractorSimilarityAvg':
          double.parse((sims.reduce((a, b) => a + b) / sims.length).toStringAsFixed(3)),
      'selected': selected.toList(),
      'correct': correctNames.toList(),
      'scoreAllOrNothing': allOrNothing,
      'scorePartial': partial,
      'sec': double.parse(sec.toStringAsFixed(1)),
      'memorizeSec': double.parse(widget.game.memorizeSeconds.toStringAsFixed(1)),
    });
    HubStore.save();
    setState(() {
      done = true;
      say = partial == 3
          ? '全部選對了！可以煮${recipe.name}了。'
          : '選對 $partial／3 樣。正確的是${correctNames.join('、')}，綠框的是正確食材。';
    });
    Feel.say(widget.game, say);
  }

  void _toCook() {
    final g = widget.game;
    final order = g.currentOrder!;
    g.cookedDishes.add(order);
    final isFirstTime = order.completedCount == 0;
    order.completedCount++;
    g.overlays.remove('FindGamePrep');
    g.overlays.add(isFirstTime ? 'FindRecipeFirstUnlock' : 'FindGameCook');
  }

  Widget _card(Ingredient e) {
    final picked = selected.contains(e.name);
    final isCorrect = recipe.ingredients.any((t) => t.name == e.name);
    final border = done && isCorrect
        ? C.good
        : picked
            ? C.accent
            : C.border;
    return GestureDetector(
      onTap: () => _toggle(e),
      // 9 張排成 5＋4 兩排：原本 196 寬一排 4 張要三排，第 9 張被下面的對話框蓋住點不到
      child: Container(
        width: 176,
        height: 150,
        decoration: BoxDecoration(
          color: picked ? C.warnBg : C.card,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: border, width: picked || (done && isCorrect) ? 5 : 3),
        ),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          if (e.imagePath.isNotEmpty)
            avatarImage(e.imagePath, width: 70, height: 70, fit: BoxFit.contain)
          else
            Text(e.category, style: ts(widget.game, 20, color: C.muted)),
          FittedBox(fit: BoxFit.scaleDown, child: Text(e.name, maxLines: 1, style: ts(widget.game, 32, w: FontWeight.w900))),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final g = widget.game;
    return Scene(
      child: Stack(children: [
        TopBar(g, '備料・${recipe.name}', clock: clock,
            howToKey: 'store_prep',
            howTo: const ['想想這道菜要用哪 3 樣食材。', '從 9 張卡裡點 3 張。', '選好按「選好了」。'],
            sub: '已選 ${selected.length}／3',
            onHome: () {
              HubStore.queue = [];
              goHub(g);
            }),
        Positioned(
          left: 24,
          right: 24,
          top: 92,
          child: Column(children: [
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Text('干擾策略（示範設定）', style: ts(g, 20, color: C.muted)),
              const SizedBox(width: 10),
              for (final s in PrepStrategy.values)
                Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: ChoiceChip(
                    label: Text(s.label, style: ts(g, 20)),
                    selected: strategy == s,
                    onSelected: done
                        ? null
                        : (_) => setState(() {
                              strategy = s;
                              _deal();
                            }),
                  ),
                ),
            ]),
            const SizedBox(height: 12),
            Wrap(
              spacing: 14,
              runSpacing: 12,
              alignment: WrapAlignment.center,
              children: [for (final e in cards) _card(e)],
            ),
          ]),
        ),
        Positioned(
          left: 24,
          right: 24,
          bottom: 12,
          child: Row(children: [
            Expanded(child: Talk(g, say)),
            const SizedBox(width: 16),
            if (!done)
              BigBtn(g, '選好了', primary: true, width: 220, height: 84,
                  onTap: selected.length == 3 ? _submit : null)
            else
              BigBtn(g, '去煮菜', primary: true, width: 220, height: 84, onTap: _toCook),
          ]),
        ),
      ]),
    );
  }
}
