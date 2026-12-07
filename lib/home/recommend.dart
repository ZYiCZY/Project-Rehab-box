// 【負責人：張芷瑜】
// AI 推薦今天的練習（個人化，規則式）
// 依長者自己的紀錄，排出今天要玩的遊戲，而且每一個都說出「為什麼推薦」。
//
// 規則（每一條都有依據）：
// 1. 記憶遊戲（快樂格）每天排一個：認知訓練的證據最強（C13 Lampit 2014）。
//    兩個記憶遊戲輪流，上次退步的優先、排比較輕鬆。
// 2. 其他遊戲用分數排：
//    - 越久沒玩分數越高（每天 +1，最多 +7）；從沒玩過 +3
//    - 上次退步 +2.5（多練一下，難度已經自動調低）
//    - 今天玩過 -10（不要重複）
//    - 呼吸遊戲（三球、熱氣球）只排一個
// 3. 練習量：一週 2–3 次、每次約 30 分鐘（C13）。這週已經練滿 3 天，今天只排 1 個輕鬆的；
//    今天已經練過，就提醒「今天已經練過了」。
// 4. 系統推薦，但長者可以換掉（C04 Nagle 2015）。
//
// 這不是自己訓練的 AI 模型，是依紀錄判斷的「個人化規則」；口試要照實說。
import 'package:mystore/core/hub_store.dart';

class PlanItem {
  final String id; // overlay 名稱，例如 GameTea
  final String reason; // 為什麼推薦
  const PlanItem(this.id, this.reason);
}

class Recommend {
  static const gameKey = {
    'GameNumber': 'number',
    'GameMole': 'mole',
    'GameTea': 'tea',
    'GamePuzzle': 'puzzle',
    'GameBreath': 'breath',
    'GameBalloon': 'balloon',
  };
  static const _grid = ['GameNumber', 'GameMole'];
  // 吹氣熱氣球先不排（報告寫 6 款）；gameKey 留著，舊紀錄才讀得到
  static const _others = ['GameTea', 'GamePuzzle', 'GameBreath'];
  static bool _isBreath(String id) => id == 'GameBreath' || id == 'GameBalloon';

  static String _since(String k) {
    final d = HubStore.daysSince(k);
    if (d == null) return '還沒玩過，來試試看';
    if (d == 0) return '今天玩過了，再玩一次也可以';
    if (d == 1) return '昨天玩過，今天再練一次';
    return '已經 $d 天沒玩了';
  }

  /// 每個遊戲的推薦理由
  static String reasonFor(String id) {
    final k = gameKey[id]!;
    final t = HubStore.trend(k);
    if (t < 0) return '上次比較難，今天輕鬆一點';
    if (t > 0 && HubStore.daysSince(k) != 0) return '上次進步了，繼續保持';
    if (_grid.contains(id) && HubStore.daysSince(k) != 0) return '每天動動腦，記憶練習一個';
    return _since(k);
  }

  static double _score(String id) {
    final k = gameKey[id]!;
    final d = HubStore.daysSince(k);
    double s = d == null ? 3 : (d > 7 ? 7 : d.toDouble());
    if (HubStore.trend(k) < 0) s += 2.5; // 退步的優先（同分時也排前面）
    if (d == 0) s -= 10;
    return s;
  }

  /// 今天要玩的遊戲（含理由）
  static List<PlanItem> todayPlan() {
    final week = HubStore.weekCount();
    final doneToday = HubStore.stamps.contains(HubStore.today());
    // 記憶遊戲：分數高的那個
    final grid = [..._grid]..sort((a, b) => _score(b).compareTo(_score(a)));
    final others = [..._others]..sort((a, b) => _score(b).compareTo(_score(a)));
    final pick = <String>[grid.first];
    for (final id in others) {
      if (_isBreath(id) && pick.any(_isBreath)) continue;
      pick.add(id);
      if (pick.length == 3) break;
    }
    // 這週已經練滿 3 天、今天還沒練：只排 1 個，輕鬆玩
    if (week >= 3 && !doneToday) return [PlanItem(pick.first, '這週已經練 3 天了，今天輕鬆玩一個就好')];
    return [for (final id in pick) PlanItem(id, reasonFor(id))];
  }

  /// 長者按「換一個」：換成同類型、還沒在清單裡的遊戲
  static PlanItem swap(List<PlanItem> plan, int i) {
    final cur = plan[i].id;
    final used = plan.map((e) => e.id).toSet();
    final pool = _grid.contains(cur) ? _grid : _others;
    final cands = pool.where((id) => !used.contains(id) && !(_isBreath(id) && plan.any((p) => p.id != cur && _isBreath(p.id)))).toList();
    if (cands.isEmpty) return plan[i];
    final next = cands[(cands.indexOf(cur) + 1) % cands.length];
    return PlanItem(next, '您換的：${reasonFor(next)}');
  }

  /// 一句話告訴長者今天的狀況（首頁孫子說的話）
  static String greeting(String name) {
    final h = DateTime.now().hour;
    final hi = h < 11 ? '早安' : (h < 14 ? '午安' : (h < 18 ? '下午好' : '晚安'));
    final week = HubStore.weekCount();
    if (HubStore.log.isEmpty) return '$name$hi！第一次來，我們一起慢慢玩。';
    if (HubStore.stamps.contains(HubStore.today())) return '$name$hi！今天已經練過了，好厲害！想再玩可以自己選。';
    if (week >= 3) return '$name$hi！這週已經練 $week 天，今天輕鬆玩一個就好。';
    return '$name$hi！這週練了 $week 天，今天也動一動吧！';
  }
}
