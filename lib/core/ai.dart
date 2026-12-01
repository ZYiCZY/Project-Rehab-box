// 【負責人：張芷瑜（共用檔案，大家都可以改，改之前在群組說一聲）】
// 新增：AI 小幫手（用 Google Gemini 免費版）
// 現在用在：
// 1. 懷舊拼圖：AI 看長者自己的照片，產生「針對這張照片」的懷舊問題（N6 Eye2Recall）。
// 2. 家人頁的週報：把這週的練習數字寫成家屬看得懂的一段話（只傳數字，不傳照片和真名）。
// 沒有金鑰、沒網路、或 AI 出錯時，回傳 null，遊戲自動改用一般問題，不會卡住。
// 金鑰由家人／組員在「家人設定」輸入，只存在這支手機，不要寫進程式或上傳 GitHub。
// 注意：Gemini 免費版，Google 可能會用傳過去的內容改進產品；正式研究要先取得長者同意，或改用付費版。
import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class AiHelper {
  // Google 免費版有提供、可以看圖的模型；第一個不能用就換下一個
  static const models = ['gemini-3.5-flash-lite', 'gemini-flash-lite-latest', 'gemini-flash-latest'];
  static String key = '';

  static Future<void> load() async {
    final sp = await SharedPreferences.getInstance();
    key = sp.getString('ai_key') ?? '';
  }

  static Future<void> setKey(String k) async {
    key = k.trim();
    final sp = await SharedPreferences.getInstance();
    await sp.setString('ai_key', key);
  }

  /// 給一張照片（JPEG 的 base64），回傳 {name, story, q1, a1, q2, a2}；失敗回傳 null
  static Future<Map<String, dynamic>?> photoQuestions(String jpegB64, String callName) async {
    if (key.isEmpty) return null;
    const prompt = '你在陪一位台灣長者看他自己的老照片，做懷舊聊天。請看這張照片，用繁體中文、口語、溫和的語氣，只回傳 JSON：\n'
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
    final prompt = '你是長照據點的復健小幫手。下面是一位長者這週用「巷口健仔店」復健遊戲的紀錄。'
        '請用繁體中文、溫和口語，寫一段給家屬看的週報（150 字以內），分三點：1. 這週練習得怎麼樣 2. 哪個遊戲有進步或需要多練 3. 家人可以怎麼陪他練。\n'
        '規則：只能根據下面的數字說話，不要編造；不可以做醫療診斷、不可以說能治療或改善任何疾病；不要提到病名；用「長輩」稱呼。\n\n$facts';
    for (final model in models) {
      final r = await _call(model, [
        {'text': prompt}
      ], json: false);
      if (r != null && r.trim().isNotEmpty) return r.trim();
    }
    return null;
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
          .timeout(const Duration(seconds: 25));
      if (r.statusCode != 200) return null;
      return jsonDecode(utf8.decode(r.bodyBytes))['candidates'][0]['content']['parts'][0]['text'] as String;
    } catch (_) {
      return null;
    }
  }
}
