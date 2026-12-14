// One local recommendation at a time. Ties follow the story order.
import 'package:mystore/core/hub_store.dart';

class PlanItem {
  final String id; // overlay 名稱，例如 GameTea
  final String reason; // 為什麼推薦
  const PlanItem(this.id, this.reason);
}

class Recommend {
  static const gameKey = {
    'FindGameEat': 'store',
    'GameNumber': 'number',
    'GameMole': 'mole',
    'GameTea': 'tea',
    'GamePuzzle': 'puzzle',
    'GameBreath': 'breath',
    'GameBalloon': 'balloon',
  };
  static const invitations = {
    'FindGameEat': '陪我去柑仔店，找食材做菜好嗎？',
    'GameTea': '客人來了，一起泡杯茶吧！',
    'GamePuzzle': '一起拼照片，聊聊以前的事吧！',
    'GameNumber': '可以幫我記住幾個號碼嗎？',
    'GameMole': '菜園有地鼠，一起找找看！',
    'GameBreath': '一起做呼吸練習好嗎？',
    'GameBalloon': '一起讓熱氣球飛起來吧！',
  };

  static String reasonFor(String id) => invitations[id]!;

  static double _score(String id) {
    final k = gameKey[id]!;
    final d = HubStore.daysSince(k);
    double s = d == null ? 3 : (d > 7 ? 7 : d.toDouble());
    if (HubStore.trend(k) < 0) s += 2.5; // 退步的優先（同分時也排前面）
    if (d == 0) s -= 10;
    return s;
  }

  static List<PlanItem> todayPlan() {
    final id = invitations.keys.reduce((a, b) => _score(b) > _score(a) ? b : a);
    return [PlanItem(id, reasonFor(id))];
  }

  static PlanItem swap(List<PlanItem> plan, int i) {
    final ids = invitations.keys.toList();
    final next = ids[(ids.indexOf(plan[i].id) + 1) % ids.length];
    return PlanItem(next, reasonFor(next));
  }

  /// 一句話告訴長者今天的狀況（首頁孫子說的話）
  static String greeting(String name) {
    final h = DateTime.now().hour;
    final hi = h < 11 ? '早安' : (h < 14 ? '午安' : (h < 18 ? '下午好' : '晚安'));
    return '$name$hi！';
  }
}
