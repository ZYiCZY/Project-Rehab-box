// 【負責人：張芷瑜（共用檔案，大家都可以改，改之前在群組說一聲）】
// 新增：AI 小幫手（用 Google Gemini 免費版）
// 現在用在：
// 1. 懷舊拼圖：AI 看長者自己的照片，產生「針對這張照片」的懷舊問題（N6 Eye2Recall）。
// 2. 家人頁的週報：把這週的練習數字寫成家屬看得懂的一段話（只傳數字，不傳照片和真名）。
// 3. 回憶短片（練習完的獎勵）：AI 看長者的照片寫旁白和聊天問題，再依今天的練習寫開場白。
//    家人加照片時就先在背景寫好存起來，長者看短片時不用等 AI。
// 4. AI 寫的句子用 Gemini 語音模型唸成真人聲（12/15 新增，見 speech()）；固定台詞用事先錄好的真人語音包。
// 沒有金鑰、沒網路、或 AI 出錯時，回傳 null，遊戲自動改用一般問題，不會卡住。
// Only explicitly enabled local team builds can read a device key.
// 注意：Gemini 免費版，Google 可能會用傳過去的內容改進產品；正式研究要先取得長者同意，或改用付費版。
import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class AiHelper {
  static const teamMode = bool.fromEnvironment('TEAM_DEMO');
  // Google 免費版有提供、可以看圖的模型；第一個不能用就換下一個
  static const models = ['gemini-2.5-flash-lite', 'gemini-2.5-flash', 'gemini-flash-latest'];
  static String key = '';

  static Future<void> load() async {
    if (!teamMode) { key = ''; return; }
    final sp = await SharedPreferences.getInstance();
    key = sp.getString('ai_key') ?? '';
  }

  static Future<void> setKey(String k) async {
    if (!teamMode) return;
    key = k.trim();
    final sp = await SharedPreferences.getInstance();
    await sp.setString('ai_key', key);
  }

  /// 給一張照片（JPEG 的 base64），回傳 {name, story, q1, a1, q2, a2}；失敗回傳 null
  static Future<Map<String, dynamic>?> photoQuestions(String jpegB64, String callName) async {
    if (key.isEmpty) return null;
    const prompt = '你是一位訓練夥伴，陪一位 50–65 歲樂齡成人看自己的照片聊天，語氣像同儕教練，尊重自主、不哄小孩。請看這張照片，用繁體中文、口語、溫和的語氣，只回傳 JSON：\n'
        '{"name":"4到6個字的照片標題","story":"一句40字內的場景描述，像在說故事","q1":"一個簡單的問題，關於照片的地點或場合","a1":["3個簡短選項"],"q2":"一個引導回憶的問題，例如當時跟誰、在做什麼、心情如何","a2":["4個簡短選項，最後一個固定是「想不起來也沒關係」"]}\n'
        '規則：看不清楚的不要亂猜，不要猜人名或關係；問題要簡單、一次只問一件事；不要提到年紀、病痛或已過世的人。';
    for (final model in models) {
      final m = await _ask(model, prompt, jpegB64);
      if (m != null) return m;
    }
    return null;
  }

  /// 家人頁週報：給這週的統計（純文字），回傳一段話；失敗回傳 null
  static Future<String?> weeklyReport(String facts) async {
    if (key.isEmpty) return null;
    final prompt = '你是樂齡訓練教練。下面是一位 50–65 歲成人這週用「巷口健仔店」復健遊戲的紀錄。'
        '請用繁體中文、溫和口語，寫一段給家屬看的週報（150 字以內），描述參與天數與活動，提供一個陪伴建議，不推論健康或能力變化。\n'
        '規則：只能根據下面的數字說話，不要編造；不可以做醫療診斷、不可以說能治療或改善任何疾病；不要提到病名；用「長輩」稱呼。\n\n$facts';
    for (final model in models) {
      final r = await _call(model, [
        {'text': prompt}
      ], json: false);
      if (r != null && r.trim().isNotEmpty) return r.trim();
    }
    return null;
  }

  /// 回憶短片：AI 看一張照片，寫一段旁白和一個聊天問題，回傳 {line, ask}；失敗回傳 null。
  /// AI 只「看照片、寫字」，不改照片、不合成人臉或聲音。
  static Future<Map<String, String>?> memoryLine(String b64, {String mime = 'image/jpeg'}) async {
    if (key.isEmpty) return null;
    const prompt = '你在幫一位 50–65 歲樂齡成人做「回憶故事」：一張一張播他的照片，旁邊有人溫柔地唸一段話。請看這張照片，用繁體中文、口語、溫暖的語氣，只回傳 JSON：\n'
        '{"line":"2句、40字以內的旁白，像坐在旁邊陪他看照片時說的話","ask":"1個簡單、好回答的聊天問題（15字以內）"}\n'
        '規則：只說照片裡看得到的東西，看不清楚的不要亂猜；不要猜人名、年代或關係；不要提到年紀、病痛、過世；不要說教。';
    for (final model in models) {
      final txt = await _call(model, [
        {'text': prompt},
        {
          'inline_data': {'mime_type': mime, 'data': b64}
        }
      ], json: true);
      if (txt == null) continue;
      try {
        final m = jsonDecode(txt) as Map<String, dynamic>;
        if (m['line'] is String && m['ask'] is String) return {'line': m['line'], 'ask': m['ask']};
      } catch (_) {}
    }
    return null;
  }


  /// 現場 Demo 用：暫時設定這次工作階段的 Gemini API Key（不寫入公開版程式碼）
  static void setSessionKey(String k) {
    key = k.trim();
  }

  /// AI 陪練即時對話：依據使用者提問與近期練習紀錄，給予簡短、具體、溫暖的回覆；失敗回傳 null
  static Future<String?> coachReply(String userMessage, String facts) async {
    if (key.isEmpty || userMessage.trim().isEmpty) return null;
    final prompt = '你是「巷口健仔店」的 AI 陪練教練，服務對象是 50–65 歲台灣中高齡成人。'
        '語氣像親切、有活力的同儕教練（不哄小孩、不說教、不做醫療診斷）。'
        '請用繁體中文、口語、80 字以內回答使用者的問題，並自然結合系統裡的三大居家練習：'
        '動腦（柑仔店找食材、記憶打地鼠）、手穩（模擬泡茶）、呼吸（吐氣練習）。\n\n'
        '【使用者近期紀錄】\n$facts\n\n'
        '【使用者剛剛問】\n${userMessage.trim()}';
    for (final model in models) {
      final r = await _call(model, [
        {'text': prompt}
      ], json: false);
      if (r != null && r.trim().isNotEmpty) return r.trim();
    }
    return null;
  }

  /// 回憶短片的開場白：依今天的練習結果（純文字，只有數字，沒有名字和照片）寫一句；失敗回傳 null
  static Future<String?> shortOpening(String facts) async {
    if (key.isEmpty) return null;
    final prompt = '你是陪練夥伴。使用者剛完成一輪訓練，下面是今天的紀錄。請用繁體中文、口語、溫暖的語氣，寫一句 35 字以內的開場白，'
        '先具體稱讚今天做到的事（只能根據紀錄，不要編造），最後接「送您一段回憶」。用「您」稱呼，不要提病名或療效。只回傳那一句話。\n\n$facts';
    for (final model in models) {
      final r = await _call(model, [
        {'text': prompt}
      ], json: false);
      if (r != null && r.trim().isNotEmpty) return r.trim();
    }
    return null;
  }

  // Send a catalog title and completion count only. Never send profile or photos.
  static Future<String?> encouragement(String activity, int count) async {
    if (key.isEmpty) return null;
    final message = await _call(models.first, [
      {'text': '長輩今天完成了 $count 次活動，剛玩完「$activity」。以孫子口吻用繁體中文寫一句感謝陪伴的話，提到「$activity」，最多 24 字。不提數字、能力、健康、進步、療效或建議。'}
    ], json: false).timeout(const Duration(seconds: 4), onTimeout: () => null);
    final line = message?.trim();
    if (line == null || line.length > 24 || !line.contains(activity) ||
        RegExp(r'[0-9\r\n]|療|病|改善|進步|退步|健康|能力').hasMatch(line)) return null;
    return line;
  }

  static Future<Map<String, dynamic>?> _ask(String model, String prompt, String jpegB64) async {
    final txt = await _call(model, [
      {'text': prompt},
      {
        'inline_data': {'mime_type': 'image/jpeg', 'data': jpegB64}
      }
    ], json: true);
    if (txt == null) return null;
    try {
      final m = jsonDecode(txt) as Map<String, dynamic>;
      if (m['q1'] is! String || m['a1'] is! List || m['q2'] is! String || m['a2'] is! List) return null;
      return m;
    } catch (_) {
      return null;
    }
  }

  /// AI 寫的句子（每次都不一樣，沒辦法事先錄）：請 Gemini 語音模型唸成真人聲，回傳 WAV；失敗回傳 null。
  /// 模型與格式依官方文件（2026/12/15 查閱 ai.google.dev 的 Text-to-speech generation）：
  /// POST v1beta/interactions，回傳 24 kHz 單聲道 16-bit WAV（base64）；免費版不收費，但 Google 可能拿內容改進產品。
  /// 只傳要唸的那句話（AI 自己寫的旁白、故事），不傳長者的名字和照片。
  static const ttsModels = ['gemini-3.8-flash-lite-tts', 'gemini-3.8-flash-tts'];
  static Future<List<int>?> speech(String text, {required bool female}) async {
    if (key.isEmpty || text.trim().isEmpty) return null;
    final style = female
        ? '台灣國語口音，像成年女兒跟爸媽聊天：自然、清楚、有活力，咬字清楚'
        : '台灣國語口音，像成年兒子跟爸媽聊天：自然、清楚、有活力，咬字清楚';
    for (final model in ttsModels) {
      try {
        final r = await http
            .post(Uri.parse('https://generativelanguage.googleapis.com/v1beta/interactions'),
                headers: {'Content-Type': 'application/json', 'x-goog-api-key': key},
                body: jsonEncode({
                  'model': model,
                  'input': [
                    {
                      'type': 'user_input',
                      'content': [
                        {
                          'type': 'text',
                          'text': text.trim(),
                          'annotations': [
                            {'type': 'speech_metadata', 'style': style}
                          ],
                        }
                      ],
                    }
                  ],
                  'response_format': {'type': 'audio', 'mime_type': 'audio/wav'},
                  'generation_config': {
                    'speech_config': [
                      // 預設聲音：Leda（年輕女聲）當孫女、Puck（年輕男聲）當孫子
                      {'voice': female ? 'Leda' : 'Puck'}
                    ]
                  },
                }))
            .timeout(const Duration(seconds: 8)); // 原 30 秒×2 模型＝最久等 60 秒；改 8 秒，逾時由 Feel 立刻用瀏覽器 zh-TW 語音
        if (r.statusCode != 200) continue;
        final b64 = findAudio(jsonDecode(utf8.decode(r.bodyBytes)));
        if (b64 != null) return base64Decode(b64);
      } catch (_) {}
    }
    return null;
  }

  /// 回應裡找最後一段音訊：steps[].content[] 中 type 為 audio 的 data（也接受 output_audio.data）
  static String? findAudio(dynamic j) {
    String? found;
    void walk(dynamic v) {
      if (v is Map) {
        if ((v['type'] == 'audio' || v.containsKey('mime_type')) && v['data'] is String && (v['data'] as String).length > 100) found = v['data'];
        for (final x in v.values) {
          walk(x);
        }
      } else if (v is List) {
        for (final x in v) {
          walk(x);
        }
      }
    }

    walk(j);
    return found;
  }

  static Future<String?> _call(String model, List<Map<String, dynamic>> parts, {required bool json}) async {
    try {
      final r = await http
          .post(Uri.parse('https://generativelanguage.googleapis.com/v1beta/models/$model:generateContent'),
              headers: {'Content-Type': 'application/json', 'x-goog-api-key': key},
              body: jsonEncode({
                'contents': [
                  {'parts': parts}
                ],
                'generationConfig': {if (json) 'responseMimeType': 'application/json', 'temperature': 0.6}
              }))
          .timeout(const Duration(seconds: 12));
      if (r.statusCode != 200) return null;
      return jsonDecode(utf8.decode(r.bodyBytes))['candidates'][0]['content']['parts'][0]['text'] as String;
    } catch (_) {
      return null;
    }
  }
}
