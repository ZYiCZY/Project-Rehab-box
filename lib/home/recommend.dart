// 【負責人：張芷瑜】
// 【張芷瑜負責】AI 推薦今天的練習（客製化）
// 目前是簡單規則版，之後可以換成 AI：依長者的紀錄推薦今天玩什麼、難度多少。
// 規則：快樂格一定排一個（認知證據最強），其他挑「最久沒玩」的兩個。
// 依據：C13 Lampit 2014（每週 2–3 次、每次約 30 分鐘）、C04 Nagle 2015（系統推薦＋長者可以換）。
import 'package:mystore/core/hub_store.dart';

class Recommend {
  static DateTime _lastPlayed(String game) {
    for (final e in HubStore.log.reversed) {
      if (e['game'] == game) return DateTime.tryParse(e['time'] ?? '') ?? DateTime(2000);
    }
    return DateTime(2000);
  }

  /// 回傳今天要玩的遊戲（overlay 名稱）
  static List<String> todayPlan() {
    final grid = _lastPlayed('mole').isBefore(_lastPlayed('number')) ? 'GameMole' : 'GameNumber';
    final others = {'GameTea': 'tea', 'GamePuzzle': 'puzzle', 'GameBreath': 'breath', 'GameBalloon': 'balloon'};
    final sorted = others.keys.toList()..sort((a, b) => _lastPlayed(others[a]!).compareTo(_lastPlayed(others[b]!)));
    // 三球與熱氣球都是呼吸，只排一個
    final pick = <String>[];
    for (final k in sorted) {
      final isBreath = k == 'GameBreath' || k == 'GameBalloon';
      if (isBreath && pick.any((p) => p == 'GameBreath' || p == 'GameBalloon')) continue;
      pick.add(k);
      if (pick.length == 2) break;
    }
    return [grid, ...pick];
  }
}
