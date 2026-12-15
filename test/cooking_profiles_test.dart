import 'package:flutter_test/flutter_test.dart';
import 'package:mystore/core/hub_store.dart';
import 'package:mystore/main_game.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  const old = '{"findLevel":4,"day":3,"log":[{"wrong":1}]}';
  test('單人舊檔保留，換人不共用難度、語音、料理或紀錄', () async {
    SharedPreferences.setMockInitialValues({
      'hub_profiles': '[{"id":"A","name":"阿秀"}]',
      'mystore_progress_v1': old,
    });
    await HubStore.loadProfiles();
    await HubStore.use('A');
    final game = MyStoreGame();
    await game.loadProgress('A');
    expect(game.findLevel, 4);
    expect(game.currentDay, 3);
    game.isReadAloudOn = false;
    game.allRecipes.first.completedCount = 2;
    game.cookedDishes.add(game.allRecipes.first);
    await game.saveProgress();
    await HubStore.addProfile('阿明', 'face');
    await game.loadProgress(HubStore.profileId!);
    expect(game.findLevel, 1);
    expect(game.isReadAloudOn, isTrue);
    expect(game.cookedDishes, isEmpty);
    expect(game.allRecipes.first.completedCount, 0);
    expect(game.playLog, isEmpty);
    await HubStore.use('A');
    await game.loadProgress('A');
    expect(game.isReadAloudOn, isFalse);
    expect(game.allRecipes.first.completedCount, 2);
    expect(game.playLog.single['wrong'], 1);
    await HubStore.removeProfile('A');
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.containsKey(HubStore.cookingKey('A')), isFalse);
  });

  test('多人舊檔不得歸到任一位長者', () async {
    SharedPreferences.setMockInitialValues({
      'hub_profiles': '[{"id":"A","name":"甲"},{"id":"B","name":"乙"}]',
      'mystore_progress_v1': old,
    });
    await HubStore.loadProfiles();
    await HubStore.removeProfile('B');
    await HubStore.loadProfiles();
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('cooking_legacy_unassigned'), old);
    expect(prefs.containsKey(HubStore.cookingKey('A')), isFalse);
  });
}
