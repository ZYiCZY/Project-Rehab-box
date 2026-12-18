// 【負責人：張芷瑜（共用檔案，大家都可以改，改之前在群組說一聲）】
// 新增：四大模組共用的進度（集點卡、孫子的信、每個遊戲上次的成績、難度）
import 'dart:convert';
import 'package:mystore/core/avatar_images.dart';
import 'dart:math';
import 'package:shared_preferences/shared_preferences.dart';

class HubStore {
  // 新增：一台平板可以給好幾位長者用（長照中心常見）。
  // 長者清單存在 _profilesKey；每位長者自己的紀錄存在 'mystore_hub_v1_編號'。
  static const _legacyKey = 'mystore_hub_v1';
  static const _profilesKey = 'hub_profiles';
  static List<Map<String, dynamic>> profiles = []; // [{id, name, face}]
  static String? profileFace; // 頭像圖檔
  static String get _key => profileId == null ? _legacyKey : '${_legacyKey}_$profileId';
  static List<String> stamps = []; // 有練習的日期 yyyy-m-d
  static int lettersUnlocked = 0; // 已經拆開幾封孫子的信
  static Map<String, Map<String, dynamic>> last = {}; // 每個遊戲上次的成績
  static Map<String, int> level = {'mole': 1, 'puzzle': 1, 'breath': 1};
  static List<Map<String, dynamic>> log = [];
  static int puzzleUnlocked = 1; // 拼完一張才解鎖下一張
  static bool tutorialSeen = false; // 看過首頁教學了嗎（每位長者各自記）
  static Set<String> howtoSeen = {}; // 看過哪些遊戲的「怎麼玩？」（每位長者各自記）
  static String? profileName; // 怎麼稱呼（只存在手機）
  static String? profileId; // 系統自動產生的編號
  static String companion = 'boy'; // 陪練角色與語音：'boy'（孫子男聲）或 'girl'（孫女女聲）

  static bool get isGirlCompanion => companion == 'girl' || companion == 'daughter';
  static String get companionLabel => switch (companion) { 'girl' => '孫女', 'son' => '兒子', 'daughter' => '女兒', _ => '孫子' };
  static String companionAsset([int expr = 0]) => 'lib/assets/images/companion_${companion}_${exprName(expr)}.png';
  static String companionExpr(String cue) => 'lib/assets/images/companion_${companion}_$cue.png';

  // 「今天練習」排好的順序
  static List<String> queue = [];

  static String today() {
    final d = DateTime.now();
    return '${d.year}-${d.month}-${d.day}';
  }

  static String cookingKey(String id) => 'cooking_v2_$id';

  /// 讀長者清單；舊版只有一個人的資料會自動變成第一位長者
  static Future<void> loadProfiles() async {
    try {
      final p = await SharedPreferences.getInstance();
      profiles = (jsonDecode(p.getString(_profilesKey) ?? '[]') as List).map((e) => Map<String, dynamic>.from(e)).toList();
      // 舊稱呼遷移：阿嬤→阿姨、阿公→叔叔（稱呼選項已移除阿公阿嬤）
      var migrated = false;
      for (final pr in profiles) {
        if (pr['name'] == '阿嬤') { pr['name'] = '阿姨'; migrated = true; }
        if (pr['name'] == '阿公') { pr['name'] = '叔叔'; migrated = true; }
      }
      if (migrated) await p.setString(_profilesKey, jsonEncode(profiles));
      if (profiles.isEmpty) {
        final old = p.getString(_legacyKey);
        if (old != null) {
          final d = jsonDecode(old) as Map<String, dynamic>;
          if (d['name'] != null && d['id'] != null) {
            profiles = [
              {'id': d['id'], 'name': d['name'] == '阿嬤' ? '阿姨' : d['name'] == '阿公' ? '叔叔' : d['name'], 'face': 'lib/assets/images/avatar_2.png'}
            ];
            await p.setString('${_legacyKey}_${d['id']}', old);
            await p.setString(_profilesKey, jsonEncode(profiles));
            await p.setString('hub_current', d['id']);
          }
        }
      }
      // Only attribute the old shared save when there is a single known owner.
      final oldGame = p.getString('mystore_progress_v1');
      if (oldGame != null) {
        final data = jsonDecode(oldGame) as Map<String, dynamic>;
        if (profiles.length == 1) {
          final key = cookingKey(profiles.single['id']);
          if (!p.containsKey(key)) await p.setString(key, oldGame);
        } else {
          await p.setString('cooking_legacy_unassigned', oldGame);
        }
        await p.setString('cooking_device', jsonEncode({
          for (final k in ['sound', 'largeFont', 'readAloud']) k: data[k],
        }));
        await p.remove('mystore_progress_v1');
      }
    } catch (_) {}
  }

  static Future<void> saveProfiles() async {
    final p = await SharedPreferences.getInstance();
    await p.setString(_profilesKey, jsonEncode(profiles));
  }

  /// 目前是哪位長者在玩（null＝還沒選）
  static Future<String?> currentId() async => (await SharedPreferences.getInstance()).getString('hub_current');

  /// 換成某位長者：清空記憶體裡的資料，再讀他的紀錄
  static Future<void> use(String id) async {
    final pr = profiles.firstWhere((e) => e['id'] == id, orElse: () => {});
    if (pr.isEmpty) return;
    stamps = [];
    lettersUnlocked = 0;
    last = {};
    level = {'mole': 1, 'puzzle': 1, 'breath': 1};
    log = [];
    puzzleUnlocked = 1;
    tutorialSeen = false;
    howtoSeen = {};
    companion = 'boy';
    queue = [];
    profileId = id;
    profileName = pr['name'];
    profileFace = pr['face'];
    (await SharedPreferences.getInstance()).setString('hub_current', id);
    await load();
    profileName = pr['name'];
    profileFace = pr['face'];
  }

  /// 新增一位長者（系統自動產生 4 碼編號），並切換成他
  static Future<void> addProfile(String name, String face) async {
    const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final r = Random();
    String id;
    do {
      id = List.generate(4, (_) => chars[r.nextInt(chars.length)]).join();
    } while (profiles.any((e) => e['id'] == id));
    profiles.add({'id': id, 'name': name, 'face': face});
    await saveProfiles();
    await use(id);
    await save();
  }

  /// 刪除一位長者和他的所有紀錄、照片
  static Future<void> removeProfile(String id) async {
    final p = await SharedPreferences.getInstance();
    profiles.removeWhere((e) => e['id'] == id);
    await saveProfiles();
    await p.remove('${_legacyKey}_$id');
    await p.remove(cookingKey(id));
    await p.remove('puzzle_photos_$id');
    await p.remove('memory_photos_$id'); // 回憶短片的照片、AI 旁白、開場白
    await p.remove('memory_ai_$id');
    await p.remove('memory_open_$id');
    await p.remove('memory_voice_$id'); // 家人錄音
    await p.remove('memory_told_$id'); // 長者說給家人聽的錄音
    if (profileId == id || p.getString('hub_current') == id) await logout();
  }

  /// 全部清除，回到剛安裝的樣子（所有長者、紀錄、設定、AI 金鑰都會刪掉）
  static Future<void> resetAll() async {
    final p = await SharedPreferences.getInstance();
    await p.clear();
    profiles = [];
    profileId = null;
    profileName = null;
    profileFace = null;
    stamps = [];
    lettersUnlocked = 0;
    last = {};
    log = [];
    companion = 'boy';
    queue = [];
  }

  static Future<void> logout() async {
    (await SharedPreferences.getInstance()).remove('hub_current');
    profileId = null;
    profileName = null;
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
      tutorialSeen = d['tutorial'] ?? false;
      howtoSeen = Set<String>.from(d['howto'] ?? const []);
      companion = ['girl','son','daughter'].contains(d['companion']) ? d['companion'] : 'boy';
    } catch (_) {}
  }

  static Future<void> save() async {
    try {
      final p = await SharedPreferences.getInstance();
      if (log.length > 2000) log = log.sublist(log.length - 2000); // 避免存太多
      await p.setString(_key, jsonEncode({'stamps': stamps, 'letters': lettersUnlocked, 'last': last, 'level': level, 'log': log, 'puzzleUnlocked': puzzleUnlocked, 'name': profileName, 'id': profileId, 'tutorial': tutorialSeen, 'howto': howtoSeen.toList(), 'companion': companion}));
    } catch (_) {}
  }

  /// 完成一個遊戲：記錄、蓋今天的章；今天第一次蓋章時，多一封孫子的信可以拆
  static bool finish(String game, Map<String, dynamic> result) {
    // 也記下當下的難度，之後畫「難度變化」、判斷進步或退步
    log.add({'time': DateTime.now().toIso8601String(), 'game': game, 'lvl': level[game], ...result});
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

  // ===== 給推薦和家人頁用的統計 =====
  /// 每個遊戲用哪個數字看表現（true＝越大越好）
  static const metric = {
    'store': ['sec', false],
    'number': ['score', true],
    'mole': ['acc', true],
    'tea': ['steady', true],
    'puzzle': ['sec', false],
    'breath': ['best', true],
    'balloon': ['got', true],
  };

  static List<Map<String, dynamic>> plays(String game) => log.where((e) => e['game'] == game).toList();

  static int? daysSince(String game) {
    final p = plays(game);
    if (p.isEmpty) return null;
    final t = DateTime.tryParse(p.last['time'].toString())?.toLocal();
    if (t == null) return null;
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day).difference(DateTime(t.year, t.month, t.day)).inDays;
  }

  /// 最近一次比前一次：1 進步、-1 退步、0 差不多或資料不夠
  static int trend(String game) {
    final p = plays(game);
    if (p.length < 2) return 0;
    final a = p[p.length - 2], b = p.last;
    // 新版反應、記憶與拼圖有不同難度／量測定義；不由兩筆紀錄推論能力改善。
    if (a['mode'] != b['mode'] || game == 'mole' || game == 'puzzle' || b['mode'] == 'puzzle_3_levels_v1') return 0;
    // 難度有變就看難度
    final la = a['lvl'], lb = b['lvl'];
    if (la is num && lb is num && la != lb) return lb > la ? 1 : -1;
    final m = metric[game];
    if (m == null) return 0;
    final va = a[m[0]], vb = b[m[0]];
    if (va is! num || vb is! num || va == vb) return 0;
    final better = m[1] == true ? vb > va : vb < va;
    final diff = (vb - va).abs() / (va.abs() < 1e-6 ? 1 : va.abs());
    if (diff < .1) return 0; // 差不到一成算差不多
    return better ? 1 : -1;
  }

  static bool playedToday(String game) => daysSince(game) == 0;

  /// 最近 [days] 天，每天玩了幾個遊戲
  static List<int> dailyCounts(int days) {
    final now = DateTime.now();
    final d0 = DateTime(now.year, now.month, now.day);
    final out = List<int>.filled(days, 0);
    for (final e in log) {
      if (metric[e['game']] == null) continue;
      final t = DateTime.tryParse(e['time'].toString())?.toLocal();
      if (t == null || t.isAfter(now)) continue;
      final k = d0.difference(DateTime(t.year, t.month, t.day)).inDays;
      if (k >= 0 && k < days) out[days - 1 - k]++;
    }
    return out;
  }

  static int weekCount() {
    final now = DateTime.now();
    final monday = DateTime(now.year, now.month, now.day).subtract(Duration(days: now.weekday - 1));
    return stamps.where((s) {
      final p = s.split('-').map(int.tryParse).toList();
      if (p.length != 3 || p.contains(null)) return false;
      return !DateTime(p[0]!, p[1]!, p[2]!).isBefore(monday);
    }).length;
  }

  // 「下集分享」：每練習一天就多拆一封信。現在放在回憶短片的最後一張（lib/home/memory_short.dart）。
  static const letters = [
    ['第 1 集・孫子要出遠門', '阿嬤，我下個月要去台北念書了。我會寫信給你，你每天練習，就能收到下一封喔！', 'lib/assets/images/companion_boy_happy.png'],
    ['第 2 集・第一封信', '阿嬤，台北好多人！我在宿舍樓下找到一間柑仔店，跟我們巷口那間好像。老闆問我最喜歡吃什麼……', 'lib/assets/images/companion_boy_happy.png'],
    ['第 3 集・老闆的祕密', '柑仔店老闆說他小時候也住在我們那條巷子！他問：「你阿嬤是不是煮番茄炒蛋很好吃的那位？」', 'lib/assets/images/shop_uncle_happy.png'],
    ['第 4 集・一起泡茶', '老闆請我喝茶，說這是他媽媽教的泡法。我拍了照片，下一封信寄給你看。', 'lib/assets/images/avatar_7.png'],
    ['第 5 集・信封裡的照片', '阿嬤，照片裡是老闆小時候和你在巷口的合照！他說等過年，要回來找你泡茶。我也要一起回去！', 'lib/assets/images/companion_girl_happy.png'],
  ];
}
