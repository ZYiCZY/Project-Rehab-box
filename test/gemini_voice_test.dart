import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mystore/core/ai.dart';
import 'package:mystore/core/feel.dart';

void main() {
  test('AI 寫的句子不套「意思接近」的內建錄音，只接受一字不差的', () {
    const aiOpening = '今天練了 3 個遊戲，泡茶手很穩，送您一段回憶。';
    expect(Feel.clipFor(aiOpening), isNotNull); // 固定台詞：用關鍵字對到錄音
    expect(Feel.clipFor(aiOpening, ai: true), isNull); // AI 寫的：要用 Gemini 唸，不能套錯
    expect(Feel.clipFor('誰要練習呢？點自己的頭像', ai: true), 'who'); // 一字不差的還是用內建錄音
  });

  test('Gemini 語音：送對格式、從回應拿到 WAV', () async {
    final wav = List<int>.generate(400, (i) => i % 256);
    late Map<String, dynamic> sent;
    final client = MockClient((req) async {
      expect(req.url.toString(), 'https://generativelanguage.googleapis.com/v1beta/interactions');
      expect(req.headers['x-goog-api-key'], 'k');
      sent = jsonDecode(req.body) as Map<String, dynamic>;
      return http.Response(
          jsonEncode({
            'steps': [
              {
                'type': 'model_output',
                'content': [
                  {'type': 'audio', 'mime_type': 'audio/wav', 'data': base64Encode(wav)}
                ]
              }
            ]
          }),
          200);
    });
    AiHelper.key = 'k';
    final out = await http.runWithClient(() => AiHelper.speech('照片裡有一間柑仔店。', female: true), () => client);
    AiHelper.key = '';
    expect(out, wav);
    expect(sent['model'], AiHelper.ttsModels.first);
    expect(sent['response_format'], {'type': 'audio', 'mime_type': 'audio/wav'});
    expect((sent['generation_config']['speech_config'] as List).first['voice'], 'Leda');
    final content = (sent['input'] as List).first['content'].first;
    expect(content['text'], '照片裡有一間柑仔店。');
    expect(content['annotations'].first['style'], contains('台灣國語'));
  });

  test('沒有金鑰就不呼叫 Gemini（也不會退回機械音）', () async {
    AiHelper.key = '';
    expect(await AiHelper.speech('任何一句話', female: false), isNull);
    expect(await Feel.prefetch('任何一句話'), isNull);
  });
}
