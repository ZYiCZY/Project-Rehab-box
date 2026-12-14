import 'package:flutter_test/flutter_test.dart';
import 'package:mystore/core/hub_store.dart';
import 'package:mystore/home/recommend.dart';

void main() {
  setUp(() => HubStore.log.clear());

  test('first invitation opens the cooking order and cycles every activity', () {
    final plan = Recommend.todayPlan();
    expect(plan.single.id, 'FindGameEat');
    final ids = <String>{};
    for (var i = 0; i < 7; i++) {
      final item = plan.single;
      expect(item.reason, isNotEmpty);
      expect(HubStore.metric, contains(Recommend.gameKey[item.id]));
      ids.add(item.id);
      plan[0] = Recommend.swap(plan, 0);
    }
    expect(ids.length, 7);
    expect(plan.single.id, 'FindGameEat');
  });

  test('cooking counts as participation and the next invitation changes', () {
    final now = DateTime.now().toIso8601String();
    HubStore.log.add({'game': 'store', 'time': now, 'sec': 30.0});
    HubStore.log.add({'game': 'other_event', 'time': now});
    expect(HubStore.dailyCounts(7).last, 1);
    expect(Recommend.todayPlan().single.id, 'GameTea');
  });
}
