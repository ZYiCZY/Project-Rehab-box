// 【負責人：張芷瑜】
// AI 回憶短片（練習完的獎勵）
//
// 做法：
// - 今天有練習，就能看一段「回憶短片」：開場白 → 3 張照片（慢慢放大移動，旁邊唸一段旁白和一個聊天問題）→ 孫子的信。
// - 照片來源（依序）：家人在家人頁加的「回憶照片」→ 懷舊拼圖裡家人選的照片 → 內建示範照片。每天換一組，避免內容重複。
// - AI 做的事：看照片寫旁白和聊天問題、依今天的練習結果寫開場白（Gemini，見 lib/core/ai.dart）。
//   AI 不改照片、不合成人臉或聲音。
// - 長者不用等 AI：家人加照片時、每玩完一個遊戲時，就在背景先請 AI 寫好存起來；
//   還沒寫好、沒有金鑰或連不上時，用規則寫的句子，短片照樣能播。
// - 不限時、不自動跳頁：長者自己按「下一張」，可以按「再聽一次」。
// - 研究用紀錄：每次看短片記一筆（看到第幾張、有沒有看完、有幾張是 AI 寫的），家人頁可以看到觀看率和隔天回來練習的比例。
//
// 依據：
// - N6 Eye2Recall：AI 依長者自己的照片發問；N7：自己的老照片最能勾起回憶；B05–B07：懷舊。
// - 社交和樂趣是長者持續玩的主要動機（Meekes 2017、Wang 2026）；內容重複是持續使用的阻礙（Geelen 2025）。
// 報告不能寫：「回憶短片能提高持續率」。沒有直接文獻，要用 DEMO 實測（觀看率、隔天回訪率）。
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:mystore/main_game.dart';
import 'package:mystore/core/ai.dart';
import 'package:mystore/core/feel.dart';
import 'package:mystore/core/hub_store.dart';
import 'package:mystore/core/ui.dart';

/// 短片裡的一張照片
class ShortPhoto {
  final String key; // 存 AI 旁白用的代號
  final String? asset; // 內建示範照片
  final String? b64; // 家人的照片（JPEG base64）
  final String line; // 沒有 AI 時的旁白
  final String ask; // 沒有 AI 時的問題
  const ShortPhoto(this.key, {this.asset, this.b64, required this.line, required this.ask});

  Uint8List? get bytes => b64 == null ? null : base64Decode(b64!);

  Widget image({BoxFit fit = BoxFit.cover}) => asset != null ? Image.asset(asset!, fit: fit) : Image.memory(bytes!, fit: fit, gaplessPlayback: true);
}

class MemoryStore {
  static String get _photosKey => 'memory_photos_${HubStore.profileId}';
  static String get _aiKey => 'memory_ai_${HubStore.profileId}';
  static String get _openKey => 'memory_open_${HubStore.profileId}';
  static const maxPhotos = 8; // 瀏覽器儲存空間有限，最多 8 張

  static List<String> photos = []; // 家人加的回憶照片（base64 JPEG）
  static List<String> puzzlePhotos = []; // 懷舊拼圖裡家人選的照片
  static Map<String, Map<String, String>> ai = {}; // 照片代號 → {line, ask}
  static String? openingDate;
  static String? opening; // 今天的 AI 開場白

  // 內建示範照片（沒有家人照片時用），旁白照著畫面寫
  static const demo = [
    ShortPhoto('lib/assets/images/photo_alley.jpg', asset: 'lib/assets/images/photo_alley.jpg', line: '巷口的柑仔店開著門，架上擺滿玻璃罐，門口還有一張小板凳。', ask: '小時候都在柑仔店買什麼？'),
    ShortPhoto('lib/assets/images/photo_home.jpg', asset: 'lib/assets/images/photo_home.jpg', line: '午後的陽光照進客廳，藤椅、老收音機、熱水瓶都還在老位置。', ask: '以前家裡也有收音機嗎？'),
    ShortPhoto('lib/assets/images/photo_neighbor.jpg', asset: 'lib/assets/images/photo_neighbor.jpg', line: '窗邊的小桌擺著茶壺和茶杯，兩張椅子，好像在等人來泡茶。', ask: '以前常跟誰一起泡茶？'),
  ];

  /// 同一張照片永遠得到同一個代號（跨次開 App 也一樣）
  static String keyOf(String b64) {
    int h = 0;
    for (int i = 0; i < b64.length; i += 7) {
      h = (h * 31 + b64.codeUnitAt(i)) & 0x3fffffff;
    }
    return 'p${b64.length}_$h';
  }

  static Future<void> load() async {
    final owner = HubStore.profileId;
    final sp = await SharedPreferences.getInstance();
    if (owner != HubStore.profileId) return;
    photos = [];
    puzzlePhotos = [];
    ai = {};
    openingDate = null;
    opening = null;
    try {
      photos = sp.getStringList(_photosKey) ?? [];
      puzzlePhotos = sp.getStringList('puzzle_photos_${HubStore.profileId}') ?? [];
      ai = (jsonDecode(sp.getString(_aiKey) ?? '{}') as Map).map((k, v) => MapEntry(k as String, Map<String, String>.from(v)));
      final o = jsonDecode(sp.getString(_openKey) ?? '{}') as Map;
      openingDate = o['date'];
      opening = o['text'];
    } catch (_) {}
  }

  static Future<void> addPhotos(List<String> add) async {
    final owner = HubStore.profileId;
    try {
      final sp = await SharedPreferences.getInstance();
      if (owner == null || owner != HubStore.profileId) return;
      photos = [...photos, ...add].take(maxPhotos).toList();
      await sp.setStringList(_photosKey, photos);
    } catch (_) {}
  }

  static Future<void> clearPhotos() async {
    final cacheKey = _photosKey;
    photos = [];
    final sp = await SharedPreferences.getInstance();
    await sp.remove(cacheKey);
  }

  static ShortPhoto _user(String b64) => ShortPhoto(keyOf(b64), b64: b64, line: '這是家人特別為您選的照片。慢慢看，想到什麼都可以說說看。', ask: '看到這張照片，您想到什麼？');

  /// 全部可以用的照片：家人的回憶照片 → 懷舊拼圖的照片 → 沒有的話用示範照片
  static List<ShortPhoto> pool() {
    final seen = <String>{};
    final out = <ShortPhoto>[];
    for (final b in [...photos, ...puzzlePhotos]) {
      final p = _user(b);
      if (seen.add(p.key)) out.add(p);
    }
    return out.isEmpty ? demo : out;
  }

  /// 今天要播的 3 張：每天換一組，避免每次都一樣
  static List<ShortPhoto> todayPick() {
    final all = pool();
    if (all.length <= 3) return all;
    final start = (HubStore.stamps.length * 3) % all.length;
    return [for (int i = 0; i < 3; i++) all[(start + i) % all.length]];
  }

  static int get readyCount => photos.where((b) => ai.containsKey(keyOf(b))).length;

  // ===== 在背景請 AI 先寫好（長者看短片時不用等） =====
  static final _preparing = <String>{};

  /// 幫還沒寫旁白的照片請 AI 寫；[only] 沒給的話，就是今天要播的那幾張
  static Future<void> prepare({List<ShortPhoto>? only, VoidCallback? onEach}) async {
    final owner = HubStore.profileId;
    if (owner == null || AiHelper.key.isEmpty || !_preparing.add(owner)) return;
    final cacheKey = _aiKey;
    try {
      final sp = await SharedPreferences.getInstance();
      if (owner != HubStore.profileId) return;
      for (final p in only ?? todayPick()) {
        if (owner != HubStore.profileId) return;
        if (ai.containsKey(p.key)) continue;
        String b64;
        String mime = 'image/jpeg';
        if (p.asset != null) {
          final d = await rootBundle.load(p.asset!);
          b64 = base64Encode(d.buffer.asUint8List());
          if (p.asset!.endsWith('.png')) mime = 'image/png';
        } else {
          b64 = p.b64!;
        }
        final r = await AiHelper.memoryLine(b64, mime: mime);
        if (owner != HubStore.profileId || r == null) break; // 連不上就先停，下次再試
        ai[p.key] = r;
        await sp.setString(cacheKey, jsonEncode(ai));
        onEach?.call();
      }
    } catch (_) {
    } finally {
      _preparing.remove(owner);
    }
  }

  /// 玩完一個遊戲時呼叫：背景寫好今天的開場白和今天要播的照片旁白
  static Future<void> prepareToday() async {
    final owner = HubStore.profileId;
    await AiHelper.load();
    if (owner == null || owner != HubStore.profileId || AiHelper.key.isEmpty) return;
    final date = HubStore.today();
    final cacheKey = _openKey;
    final r = await AiHelper.shortOpening(todayFacts().join('\n'));
    if (owner != HubStore.profileId || date != HubStore.today()) return;
    if (r != null) {
      openingDate = date;
      opening = r;
      try {
        final sp = await SharedPreferences.getInstance();
        await sp.setString(cacheKey, jsonEncode({'date': date, 'text': r}));
      } catch (_) {}
    }
    if (owner == HubStore.profileId) await prepare();
  }

  static const names = {'number': '數字記憶', 'mole': '記憶打地鼠', 'tea': '泡茶', 'puzzle': '懷舊拼圖', 'breath': '三球呼吸', 'balloon': '吹氣熱氣球'};

  static List<Map<String, dynamic>> todayPlays() {
    final now = DateTime.now();
    return HubStore.log.where((e) {
      final t = DateTime.tryParse(e['time'] ?? '');
      return t != null && t.year == now.year && t.month == now.month && t.day == now.day && names.containsKey(e['game']);
    }).toList();
  }

  /// 給 AI 的今天紀錄：只有遊戲名稱和進步退步，沒有名字和照片
  static List<String> todayFacts() {
    final games = todayPlays().map((e) => e['game'] as String).toSet();
    return [
      '今天練習了 ${todayPlays().length} 個遊戲：${games.map((k) => names[k]).join('、')}',
      for (final k in games) '${names[k]}：${HubStore.trend(k) > 0 ? '比上次進步' : (HubStore.trend(k) < 0 ? '比上次吃力一點' : '跟上次差不多')}',
      '這週已經練習 ${HubStore.weekCount()} 天（目標 3 天）',
    ];
  }

  /// 不用 AI 的開場白
  static String ruleOpening() {
    final plays = todayPlays();
    final up = plays.map((e) => e['game'] as String).toSet().where((k) => HubStore.trend(k) > 0).map((k) => names[k]).toList();
    final n = plays.length;
    if (n == 0) return '謝謝您今天來練習，送您一段回憶。';
    if (up.isNotEmpty) return '今天練了 $n 個遊戲，${up.first}還比上次進步了！送您一段回憶。';
    return '今天練了 $n 個遊戲，辛苦了！送您一段回憶。';
  }

  static String todayOpening() => (openingDate == HubStore.today() && opening != null) ? opening! : ruleOpening();

  // ===== 給家人頁看的觀看紀錄 =====
  static List<Map<String, dynamic>> views() => HubStore.log.where((e) => e['game'] == 'short').toList();

  /// 看過短片的日子中，隔天有回來練習的比例（只算已經過了隔天的）
  static (int, int) nextDayReturn() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final days = <DateTime>{};
    for (final e in views()) {
      final t = DateTime.tryParse(e['time'] ?? '');
      if (t != null) days.add(DateTime(t.year, t.month, t.day));
    }
    int back = 0, total = 0;
    for (final d in days) {
      final next = d.add(const Duration(days: 1));
      if (!next.isBefore(today)) continue; // 隔天還沒過完，先不算
      total++;
      if (HubStore.stamps.contains('${next.year}-${next.month}-${next.day}')) back++;
    }
    return (back, total);
  }
}

/// 回憶短片（全畫面）
class MemoryShort extends StatefulWidget {
  final MyStoreGame game;
  const MemoryShort({super.key, required this.game});
  @override
  State<MemoryShort> createState() => _MemoryShortState();
}

class _MemoryShortState extends State<MemoryShort> {
  bool loaded = false;
  List<ShortPhoto> pics = [];
  String openLine = '';
  int i = 0; // 0 開場、1..n 照片、n+1 結尾
  int furthest = 0;
  int get last => pics.length + 1;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    await MemoryStore.load();
    if (!mounted) return;
    setState(() {
      pics = MemoryStore.todayPick();
      openLine = MemoryStore.todayOpening();
      loaded = true;
    });
    _speak();
  }

  (String, String) _textOf(ShortPhoto p) {
    final a = MemoryStore.ai[p.key];
    return a == null ? (p.line, p.ask) : (a['line']!, a['ask']!);
  }

  (String, String, String) get _ending {
    final n = HubStore.lettersUnlocked;
    if (n == 0) return ('明天見！', '明天練習完，還有新的回憶喔！', 'lib/assets/images/boy_1.png');
    final l = HubStore.letters[n - 1];
    return (l[0], l[1], l[2]);
  }

  void _speak() {
    final g = widget.game;
    if (i == 0) {
      Feel.say(g, openLine);
    } else if (i == last) {
      Feel.say(g, _ending.$2);
    } else {
      final (line, ask) = _textOf(pics[i - 1]);
      Feel.say(g, '$line $ask');
    }
  }

  void go(int to) {
    setState(() {
      i = to;
      if (i > furthest) furthest = i;
    });
    _speak();
  }

  void close() {
    // 研究用：看到第幾張、有沒有看完、有幾張旁白是 AI 寫的
    HubStore.log.add({
      'time': DateTime.now().toIso8601String(),
      'game': 'short',
      'seen': furthest + 1,
      'total': last + 1,
      'done': furthest >= last,
      'aiLines': pics.where((p) => MemoryStore.ai.containsKey(p.key)).length,
      'aiOpening': MemoryStore.openingDate == HubStore.today() && MemoryStore.opening != null,
      'demo': pics.any((p) => p.asset != null),
    });
    HubStore.save();
    Feel.quiet();
    widget.game.overlays.remove('MemoryShort');
  }

  @override
  Widget build(BuildContext context) {
    final g = widget.game;
    if (!loaded) return Container(color: C.text);
    Widget content;
    if (i == 0 || i == last) {
      final (title, text, face) = i == 0 ? ('今天的回憶短片', openLine, 'lib/assets/images/boy_1.png') : _ending;
      content = Center(
        child: Panel(
          padding: const EdgeInsets.fromLTRB(30, 24, 36, 24),
          child: SizedBox(
            width: 820,
            child: Row(children: [
              Image.asset(face, height: 230),
              const SizedBox(width: 24),
              Expanded(
                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title, style: ts(g, 36, w: FontWeight.w900, serif: true)),
                  const SizedBox(height: 12),
                  Text(text, style: ts(g, 30, w: FontWeight.w600).copyWith(height: 1.6)),
                ]),
              ),
            ]),
          ),
        ),
      );
    } else {
      final p = pics[i - 1];
      final (line, ask) = _textOf(p);
      content = Stack(children: [
        // 照片慢慢放大、往旁邊移一點（不改照片內容，只是鏡頭動）
        Positioned(
          left: 24,
          right: 24,
          top: 24,
          bottom: 180,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(26),
            child: TweenAnimationBuilder<double>(
              key: ValueKey(i),
              tween: Tween(begin: 0, end: 1),
              duration: const Duration(seconds: 12),
              curve: Curves.easeInOut,
              builder: (_, t, child) => Transform.scale(
                scale: 1 + .14 * t,
                alignment: i.isOdd ? Alignment.centerLeft : Alignment.centerRight,
                child: child,
              ),
              child: SizedBox.expand(child: p.image()),
            ),
          ),
        ),
        Positioned(
          left: 24,
          right: 24,
          bottom: 4,
          height: 164,
          child: Panel(
            padding: const EdgeInsets.fromLTRB(24, 10, 24, 10),
            child: SingleChildScrollView(
              key: ValueKey(p.key),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(line, style: ts(g, 27, w: FontWeight.w700)),
                const SizedBox(height: 2),
                Text(ask, style: ts(g, 24, w: FontWeight.w800, color: C.accent)),
              ]),
            ),
          ),
        ),
      ]);
    }
    return Container(
      color: Colors.black.withValues(alpha: .55),
      child: Scene(
        bg: null,
        veil: 0,
        child: Stack(children: [
          Positioned.fill(child: Container(color: const Color(0xFF3A281B))),
          Positioned.fill(bottom: 82, child: content),
          // 進度：第幾張（不限時，長者自己按下一張）
          Positioned(
            left: 30,
            bottom: 34,
            child: Row(children: [
              for (int k = 0; k <= last; k++)
                Container(
                  margin: const EdgeInsets.only(right: 8),
                  width: 16,
                  height: 16,
                  decoration: BoxDecoration(shape: BoxShape.circle, color: k <= i ? C.gold : C.card.withValues(alpha: .35)),
                ),
            ]),
          ),
          Positioned(
            right: 24,
            bottom: 14,
            child: Row(children: [
              BigBtn(g, '再聽一次', quiet: true, width: 180, height: 62, size: 24, onTap: _speak),
              const SizedBox(width: 12),
              if (i < last) BigBtn(g, i == 0 ? '開始看 ›' : '下一張 ›', primary: true, width: 220, height: 62, size: 26, onTap: () => go(i + 1)),
              if (i == last) BigBtn(g, '看完了', primary: true, width: 220, height: 62, size: 26, onTap: close),
              const SizedBox(width: 12),
              if (i < last) BigBtn(g, '收起來', quiet: true, width: 150, height: 62, size: 24, onTap: close),
            ]),
          ),
        ]),
      ),
    );
  }
}
