// 【負責人：張芷瑜】
// AI 回憶短片（練習完的獎勵）
//
// 做法：
// - 今天有練習，就能看一段「回憶短片」（約 1 分鐘，自動播放）：開場白 → 3 張照片 → 孫子的信。
// - 每張照片像從相簿裡放到桌上：先是舊照片的黃黑色，慢慢「顯影」成彩色，鏡頭慢慢推近；
//   字幕一個字一個字出來，同時唸出來；有家人錄音就放家人的聲音（N20）。底下墊一首沒有歌詞的輕音樂。
// - 照片來源（依序）：家人在家人頁加的「回憶照片」→ 懷舊拼圖裡家人選的照片 → 內建示範照片。每天換一組，避免內容重複。
// - AI 做的事：看照片寫旁白和聊天問題、依今天的練習結果寫開場白（Gemini，見 lib/core/ai.dart）。
//   AI 不改照片、不合成人臉或聲音。
// - 長者不用等 AI：家人加照片時、每玩完一個遊戲時，就在背景先請 AI 寫好存起來；
//   還沒寫好、沒有金鑰或連不上時，用規則寫的句子，短片照樣能播。
// - 自動播放，但長者隨時可以「暫停」（再按「繼續」會從這張重新播）；播完停在最後，不會自己關掉，可以「再看一次」。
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
import 'package:mystore/core/voice.dart';
import 'package:mystore/core/device_input.dart';

/// 舊照片的顏色（黃黑）→ 原本的顏色：k=0 舊照片，k=1 彩色（回憶短片和懷舊拼圖共用）
List<double> developMatrix(double k) {
  const sepia = [.393, .769, .189, 0, 0, .349, .686, .168, 0, 0, .272, .534, .131, 0, 0, 0, 0, 0, 1, 0];
  const id = [1, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 1, 0];
  return [for (int j = 0; j < 20; j++) sepia[j] * (1 - k) + id[j] * k];
}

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
  static String get _voiceKey => 'memory_voice_${HubStore.profileId}';
  static String get _toldKey => 'memory_told_${HubStore.profileId}';
  static const maxTold = 6; // 長者的錄音最多留最近 6 段（瀏覽器儲存空間有限）
  static const maxPhotos = 8; // 瀏覽器儲存空間有限，最多 8 張

  static List<String> photos = []; // 家人加的回憶照片（base64 JPEG）
  static List<String> puzzlePhotos = []; // 懷舊拼圖裡家人選的照片
  static Map<String, Map<String, String>> ai = {}; // 照片代號 → {line, ask}
  static String? openingDate;
  static String? opening; // 今天的 AI 開場白
  static Map<String, Map<String, String>> voices = {}; // 照片代號 → 家人錄音 {b64, mime}
  static List<Map<String, String>> told = []; // 長者在懷舊拼圖「說給家人聽」的錄音 {time, photo, q, b64, mime}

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
    voices = {};
    told = [];
    try {
      photos = sp.getStringList(_photosKey) ?? [];
      puzzlePhotos = sp.getStringList('puzzle_photos_${HubStore.profileId}') ?? [];
      ai = (jsonDecode(sp.getString(_aiKey) ?? '{}') as Map).map((k, v) => MapEntry(k as String, Map<String, String>.from(v)));
      final o = jsonDecode(sp.getString(_openKey) ?? '{}') as Map;
      openingDate = o['date'];
      opening = o['text'];
      voices = (jsonDecode(sp.getString(_voiceKey) ?? '{}') as Map).map((k, v) => MapEntry(k as String, Map<String, String>.from(v)));
      told = [for (final e in jsonDecode(sp.getString(_toldKey) ?? '[]') as List) Map<String, String>.from(e)];
    } catch (_) {}
  }

  /// 存一段長者說的話（最新的在最前面，只留最近 maxTold 段）
  static Future<void> addTold(Map<String, String> e) async {
    final owner = HubStore.profileId;
    final cacheKey = _toldKey;
    told = [e, ...told].take(maxTold).toList();
    try {
      final sp = await SharedPreferences.getInstance();
      if (owner != HubStore.profileId) return;
      await sp.setString(cacheKey, jsonEncode(told));
    } catch (_) {}
  }

  static Future<void> removeTold(int i) async {
    final cacheKey = _toldKey;
    if (i < 0 || i >= told.length) return;
    told.removeAt(i);
    try {
      final sp = await SharedPreferences.getInstance();
      await sp.setString(cacheKey, jsonEncode(told));
    } catch (_) {}
  }

  /// 存／刪一張照片的家人錄音（v 是 null 就是刪掉）
  static Future<void> setVoice(String photoKey, Map<String, String>? v) async {
    final owner = HubStore.profileId;
    final cacheKey = _voiceKey;
    if (v == null) {
      voices.remove(photoKey);
    } else {
      voices[photoKey] = v;
    }
    try {
      final sp = await SharedPreferences.getInstance();
      if (owner != HubStore.profileId) return;
      await sp.setString(cacheKey, jsonEncode(voices));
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

/// 短片裡的一幕：開場、照片、結尾
class _Scene {
  final String kind; // open / photo / end
  final ShortPhoto? photo;
  final String title;
  final String text; // 字幕（照片：旁白）
  final String ask; // 照片：聊天問題
  final String face;
  final Map<String, String>? voice; // 家人錄音
  _Scene(this.kind, {this.photo, this.title = '', this.text = '', this.ask = '', this.face = 'lib/assets/images/boy_1.png', this.voice});
}

/// 回憶短片（全畫面、自動播放）
class MemoryShort extends StatefulWidget {
  final MyStoreGame game;
  const MemoryShort({super.key, required this.game});
  @override
  State<MemoryShort> createState() => _MemoryShortState();
}

class _MemoryShortState extends State<MemoryShort> with SingleTickerProviderStateMixin {
  bool loaded = false;
  List<ShortPhoto> pics = [];
  List<_Scene> scenes = [];
  int i = 0;
  int furthest = 0;
  bool paused = false;
  int pauses = 0, replays = 0;
  late final AnimationController clock = AnimationController(vsync: this);
  Duration? voiceLen; // 這一幕家人錄音的長度

  bool get _sound => widget.game.isSoundOn;
  bool get _atEnd => i == scenes.length - 1;
  bool get _finished => _atEnd && clock.isCompleted;

  @override
  void initState() {
    super.initState();
    clock.addListener(() => setState(() {}));
    clock.addStatusListener((st) {
      if (st == AnimationStatus.completed && !_atEnd) _show(i + 1);
    });
    _init();
  }

  Future<void> _init() async {
    await MemoryStore.load();
    if (!mounted) return;
    pics = MemoryStore.todayPick();
    final open = MemoryStore.todayOpening();
    final end = _ending;
    scenes = [
      _Scene('open', title: '今天的回憶短片', text: open),
      for (final p in pics)
        () {
          final a = MemoryStore.ai[p.key];
          return _Scene('photo', photo: p, text: a?['line'] ?? p.line, ask: a?['ask'] ?? p.ask, voice: MemoryStore.voices[p.key]);
        }(),
      _Scene('end', title: end.$1, text: end.$2, face: end.$3, ask: '跟家人聊聊：今天哪一張照片最有感覺？'),
    ];
    // 先把照片載好，照片出場時才不會先出現一個空白框
    for (final p in pics) {
      if (!mounted) return;
      try {
        await precacheImage(p.asset != null ? AssetImage(p.asset!) : MemoryImage(p.bytes!), context).timeout(const Duration(seconds: 2)); // 最多等 2 秒，不會卡住
      } catch (_) {}
    }
    if (!mounted) return;
    setState(() => loaded = true);
    if (_sound) Voice.startMusic(volume: .2);
    _show(0);
  }

  (String, String, String) get _ending {
    final n = HubStore.lettersUnlocked;
    if (n == 0) return ('明天見！', '明天練習完，還有新的回憶喔！', 'lib/assets/images/boy_1.png');
    final l = HubStore.letters[n - 1];
    return (l[0], l[1], l[2]);
  }

  /// 一幕要播多久：照字數估唸完的時間（中文約每字 0.3 秒），有家人錄音就照錄音長度
  Duration _lengthOf(_Scene sc) {
    double sec;
    if (sc.voice != null) {
      sec = (voiceLen?.inMilliseconds ?? 12000) / 1000 + sc.ask.length * .3 + 3;
    } else {
      sec = (sc.text.length + sc.ask.length) * .3 + 3.5;
    }
    return Duration(milliseconds: (sec.clamp(8, 24) * 1000).round());
  }

  Future<void> _show(int to) async {
    Feel.quiet();
    Voice.stop();
    final sc = scenes[to];
    setState(() {
      i = to;
      paused = false;
      if (i > furthest) furthest = i;
      voiceLen = null;
    });
    if (sc.voice != null && _sound) {
      // 家人的聲音：音樂調小，放錄音；錄音放完再唸聊天問題
      Voice.musicVolume(.06);
      voiceLen = await Voice.play(sc.voice!);
      if (!mounted || i != to) return;
      final wait = voiceLen ?? const Duration(seconds: 12);
      Future.delayed(wait + const Duration(milliseconds: 600), () {
        if (!mounted || i != to || paused) return;
        Voice.musicVolume(.2);
        DeviceInput.speak(sc.ask);
      });
    } else if (_sound) {
      Voice.musicVolume(.2);
      // 短片的旁白本來就是內容，只要「聲音」開著就唸（不看「唸題目」的設定）
      DeviceInput.speak(sc.kind == 'photo' ? '${sc.text} ${sc.ask}' : sc.text);
    }
    clock.duration = _lengthOf(sc);
    clock.forward(from: 0);
  }

  void _pause() {
    clock.stop();
    Feel.quiet();
    Voice.stop();
    Voice.pauseMusic();
    setState(() {
      paused = true;
      pauses++;
    });
  }

  void _resume() {
    if (_sound) Voice.resumeMusic();
    _show(i); // 從這一幕重新播（唸到一半的話沒辦法接著唸）
  }

  void _replay() {
    replays++;
    if (_sound) Voice.resumeMusic();
    _show(0);
  }

  void close() {
    // 研究用：看到第幾幕、有沒有看完、有幾張是 AI 寫的、有幾張是家人的聲音、暫停幾次
    HubStore.log.add({
      'time': DateTime.now().toIso8601String(),
      'game': 'short',
      'seen': furthest + 1,
      'total': scenes.length,
      'done': furthest >= scenes.length - 1,
      'aiLines': pics.where((p) => MemoryStore.ai.containsKey(p.key)).length,
      'aiOpening': MemoryStore.openingDate == HubStore.today() && MemoryStore.opening != null,
      'voices': pics.where((p) => MemoryStore.voices.containsKey(p.key)).length,
      'pauses': pauses,
      'replays': replays,
      'demo': pics.any((p) => p.asset != null),
    });
    HubStore.save();
    clock.stop();
    Feel.quiet();
    Voice.stop();
    Voice.stopMusic();
    widget.game.overlays.remove('MemoryShort');
  }

  @override
  void dispose() {
    clock.dispose();
    Feel.quiet();
    Voice.stop();
    Voice.stopMusic();
    super.dispose();
  }


  /// 照片（白框，像從相簿拿出來的）
  Widget _print(ShortPhoto p, {required double t, required int idx}) {
    final develop = Curves.easeInOut.transform(((t - .05) / .3).clamp(0, 1));
    final aligns = [Alignment.centerLeft, Alignment.centerRight, Alignment.topCenter];
    return Container(
      width: 680,
      height: 378,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: const Color(0xFFFBF6EA), borderRadius: BorderRadius.circular(6), boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 18, offset: Offset(0, 8))]),
      child: ClipRect(
        child: ColorFiltered(
          colorFilter: ColorFilter.matrix(developMatrix(develop)),
          child: Transform.scale(
            scale: 1 + .12 * Curves.easeInOut.transform(t),
            alignment: aligns[idx % 3],
            child: SizedBox.expand(child: p.image()),
          ),
        ),
      ),
    );
  }

  /// 字幕一個字一個字出來（大約跟唸的速度一樣）
  String _typed(String s, double sec) => s.substring(0, (sec / .22).floor().clamp(0, s.length));

  @override
  Widget build(BuildContext context) {
    final g = widget.game;
    if (!loaded) return Container(color: const Color(0xFF2E2017));
    final sc = scenes[i];
    final t = clock.value;
    final sec = t * (clock.duration?.inMilliseconds ?? 0) / 1000;
    final enter = Curves.easeOutCubic.transform((sec / .9).clamp(0, 1)); // 這一幕進場（0.9 秒）
    final List<Widget> layers = [];

    if (sc.kind == 'photo') {
      final idx = i - 1;
      // 上一張照片留在桌上（歪歪的、暗一點），像一疊照片
      if (idx > 0) {
        layers.add(Positioned(
          left: idx.isOdd ? 130 : 190,
          top: 34,
          child: Opacity(opacity: .6, child: Transform.rotate(angle: idx.isOdd ? -.07 : .07, child: _print(pics[idx - 1], t: 1, idx: idx - 1))),
        ));
      }
      final tilt = (idx.isEven ? -.015 : .015);
      layers.add(Positioned(
        left: 160,
        top: 26,
        child: Opacity(
          opacity: enter,
          child: Transform.rotate(
            angle: tilt + (1 - enter) * (idx.isEven ? -.08 : .08),
            child: Transform.scale(scale: 1.12 - .12 * enter, child: _print(sc.photo!, t: t, idx: idx)),
          ),
        ),
      ));
      final hasVoice = sc.voice != null;
      final lineSec = hasVoice ? 0.0 : sec - .6;
      final askAt = hasVoice ? ((voiceLen?.inMilliseconds ?? 12000) / 1000 + .6) : sc.text.length * .22 + .9;
      layers.add(Positioned(
        left: 40,
        right: 40,
        top: 414,
        height: 128,
        child: Opacity(
          opacity: enter,
          child: Panel(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 8),
            // 字放大時整塊等比例縮小，不會被切掉
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: SizedBox(
                width: 860,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  if (hasVoice)
                    Row(children: [
                      const Icon(Icons.graphic_eq_rounded, color: C.accent, size: 30),
                      const SizedBox(width: 8),
                      Text('家人錄給您的話', style: ts(g, 26, w: FontWeight.w800, color: C.accent)),
                    ])
                  else
                    // 先用透明字把位置排好，字一個一個出來時版面才不會跳
                    Stack(children: [
                      Text(sc.text, style: ts(g, 26, w: FontWeight.w700, color: Colors.transparent)),
                      Text(_typed(sc.text, lineSec.clamp(0, 99)), style: ts(g, 26, w: FontWeight.w700)),
                    ]),
                  const SizedBox(height: 2),
                  Opacity(opacity: (sec - askAt).clamp(0, 1).toDouble(), child: Text('想一想：${sc.ask}', style: ts(g, 24, w: FontWeight.w800, color: C.good))),
                ]),
              ),
            ),
          ),
        ),
      ));
    } else {
      layers.add(Positioned.fill(
        bottom: 80,
        child: Center(
          child: Opacity(
            opacity: enter,
            child: Transform.translate(
              offset: Offset(0, 30 * (1 - enter)),
              child: Panel(
                padding: const EdgeInsets.fromLTRB(30, 24, 36, 24),
                child: SizedBox(
                  width: 820,
                  child: Row(children: [
                    Image.asset(sc.face, height: 220),
                    const SizedBox(width: 24),
                    Expanded(
                      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(sc.title, style: ts(g, 36, w: FontWeight.w900, serif: true)),
                        const SizedBox(height: 10),
                        Text(_typed(sc.text, (sec - .6).clamp(0, 99)), style: ts(g, 28, w: FontWeight.w600).copyWith(height: 1.55)),
                        if (sc.kind == 'end') ...[
                          const SizedBox(height: 8),
                          Opacity(opacity: (sec - sc.text.length * .22 - 1).clamp(0, 1).toDouble(), child: Text(sc.ask, style: ts(g, 24, w: FontWeight.w800, color: C.good))),
                        ],
                      ]),
                    ),
                  ]),
                ),
              ),
            ),
          ),
        ),
      ));
    }

    return Container(
      color: Colors.black.withValues(alpha: .6),
      child: Scene(
        bg: null,
        veil: 0,
        child: Stack(children: [
          // 深色木桌＋四周暗角，像在看投影
          Positioned.fill(
            child: Container(
              decoration: const BoxDecoration(
                gradient: RadialGradient(radius: 1.0, colors: [Color(0xFF5A3F2B), Color(0xFF2E2017)]),
              ),
            ),
          ),
          ...layers,
          // 上面的進度條：每一幕一段，播到哪裡就填到哪裡
          Positioned(
            left: 40,
            right: 40,
            top: 8,
            height: 8,
            child: Row(children: [
              for (int k = 0; k < scenes.length; k++)
                Expanded(
                  child: Container(
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    decoration: BoxDecoration(color: C.card.withValues(alpha: .25), borderRadius: BorderRadius.circular(4)),
                    alignment: Alignment.centerLeft,
                    child: FractionallySizedBox(widthFactor: k < i ? 1 : (k == i ? t : 0), child: Container(decoration: BoxDecoration(color: C.gold, borderRadius: BorderRadius.circular(4)))),
                  ),
                ),
            ]),
          ),
          if (paused)
            Positioned(left: 40, bottom: 26, child: Text('暫停中，按「繼續」會從這張重新播', style: ts(g, 22, w: FontWeight.w700, color: C.card))),
          Positioned(
            right: 32,
            bottom: 14,
            child: Row(children: [
              if (_finished) ...[
                BigBtn(g, '再看一次', quiet: true, width: 190, height: 62, size: 24, onTap: _replay),
                const SizedBox(width: 12),
                BigBtn(g, '看完了', primary: true, width: 200, height: 62, size: 26, onTap: close),
              ] else ...[
                paused
                    ? BigBtn(g, '繼續 ▶', primary: true, width: 190, height: 62, size: 26, onTap: _resume)
                    : BigBtn(g, '暫停', width: 160, height: 62, size: 26, onTap: _pause),
                const SizedBox(width: 12),
                BigBtn(g, '收起來', quiet: true, width: 150, height: 62, size: 24, onTap: close),
              ],
            ]),
          ),
        ]),
      ),
    );
  }
}
