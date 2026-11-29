// 【負責人：張芷瑜（共用檔案，大家都可以改，改之前在群組說一聲）】
// 新增：四大模組共用的進度（集點卡、孫子的信、每個遊戲上次的成績、難度）
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

class HubStore {
  static const _key = 'mystore_hub_v1';
  static List<String> stamps = []; // 有練習的日期 yyyy-m-d
  static int lettersUnlocked = 0; // 已經拆開幾封孫子的信
  static Map<String, Map<String, dynamic>> last = {}; // 每個遊戲上次的成績
  static Map<String, int> level = {'mole': 1, 'puzzle': 1, 'breath': 1};
  static List<Map<String, dynamic>> log = [];
  static int puzzleUnlocked = 1; // 拼完一張才解鎖下一張
  static String? profileName; // 怎麼稱呼（只存在手機）
  static String? profileId; // 系統自動產生的編號

  // 「今天練習」排好的順序
  static List<String> queue = [];

  static String today() {
    final d = DateTime.now();
    return '${d.year}-${d.month}-${d.day}';
  }

  static Future<void> load() async {
    try {
      final p = await SharedPreferences.getInstance();
      final raw = p.getString(_key);
      if (raw == null) return;
      final d = jsonDecode(raw) as Map<String, dynamic>;
      stamps = List<String>.from(d['stamps'] ?? []);
      lettersUnlocked = d['letters'] ?? 0;
      last = (d['last'] as Map? ?? {}).map((k, v) => MapEntry(k as String, Map<String, dynamic>.from(v)));
      level = {...level, ...Map<String, int>.from(d['level'] ?? {})};
      log = (d['log'] as List? ?? []).map((e) => Map<String, dynamic>.from(e)).toList();
      puzzleUnlocked = d['puzzleUnlocked'] ?? 1;
      profileName = d['name'];
      profileId = d['id'];
    } catch (_) {}
  }

  static Future<void> save() async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString(_key, jsonEncode({'stamps': stamps, 'letters': lettersUnlocked, 'last': last, 'level': level, 'log': log, 'puzzleUnlocked': puzzleUnlocked, 'name': profileName, 'id': profileId}));
    } catch (_) {}
  }

  /// 完成一個遊戲：記錄、蓋今天的章；今天第一次蓋章時，多一封孫子的信可以拆
  static bool finish(String game, Map<String, dynamic> result) {
    log.add({'time': DateTime.now().toIso8601String(), 'game': game, ...result});
    last[game] = result;
    bool newLetter = false;
    if (!stamps.contains(today())) {
      stamps.add(today());
      if (lettersUnlocked < letters.length) {
        lettersUnlocked++;
        newLetter = true;
      }
    }
    save();
    return newLetter;
  }

  static int weekCount() {
    final now = DateTime.now();
    final monday = DateTime(now.year, now.month, now.day).subtract(Duration(days: now.weekday - 1));
    return stamps.where((s) {
      final p = s.split('-').map(int.parse).toList();
      return !DateTime(p[0], p[1], p[2]).isBefore(monday);
    }).length;
  }

  // 「下集分享」：每練習一天就多拆一封信。正式版可換成 AI 短劇或歌曲。
  static const letters = [
    ['第 1 集・孫子要出遠門', '阿嬤，我下個月要去台北念書了。我會寫信給你，你每天練習，就能收到下一封喔！', 'lib/assets/images/boy_1.png'],
    ['第 2 集・第一封信', '阿嬤，台北好多人！我在宿舍樓下找到一間柑仔店，跟我們巷口那間好像。老闆問我最喜歡吃什麼……', 'lib/assets/images/boy_0.png'],
    ['第 3 集・老闆的祕密', '柑仔店老闆說他小時候也住在我們那條巷子！他問：「你阿嬤是不是煮番茄炒蛋很好吃的那位？」', 'lib/assets/images/grandpa_0.png'],
    ['第 4 集・一起泡茶', '老闆請我喝茶，說這是他媽媽教的泡法。我拍了照片，下一封信寄給你看。', 'lib/assets/images/neighbor_0.png'],
    ['第 5 集・信封裡的照片', '阿嬤，照片裡是老闆小時候和你在巷口的合照！他說等過年，要回來找你泡茶。我也要一起回去！', 'lib/assets/images/girl_0.png'],
  ];
}
