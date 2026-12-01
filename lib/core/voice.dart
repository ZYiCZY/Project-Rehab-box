// 【負責人：張芷瑜（共用檔案，大家都可以改，改之前在群組說一聲）】
// 新增：回憶短片用的聲音——家人錄音（錄、播）和背景音樂。
// - 家人錄音：在家人頁對一張照片錄一段話（最多 30 秒），存在這台裝置；短片播到那張照片時放出來。
//   依據 N20 Waszynski 2018：家人預錄的影片，在觀看當下比自然影片、一般照護更能安撫長者。
// - 背景音樂：自己做的輕音樂（沒有歌詞、沒有版權問題），小聲墊在旁白底下。
//   沒有歌詞是為了不跟旁白、家人的聲音搶（設計考量）。家人挑長者熟悉的歌列為未來功能（N24–N26、N28）。
// 網頁版和 App 版都用同一套（record 錄音、audioplayers 播放），只有「讀錄好的檔案」分兩版。
import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:record/record.dart';
import 'package:mystore/core/voice_io.dart' if (dart.library.js_interop) 'package:mystore/core/voice_web.dart' as io;

class Voice {
  static const maxSec = 30;
  static AudioRecorder? _rec;
  static String _mime = 'audio/mp4';

  /// 開始錄音；沒有麥克風權限回傳 false
  static Future<bool> startRecord() async {
    try {
      _rec ??= AudioRecorder();
      if (!await _rec!.hasPermission()) return false;
      // 網頁版 Chrome 用 opus（檔案小）、Safari 不支援就用 aac；App 版用 aac
      var enc = AudioEncoder.aacLc;
      _mime = 'audio/mp4';
      if (kIsWeb && await _rec!.isEncoderSupported(AudioEncoder.opus)) {
        enc = AudioEncoder.opus;
        _mime = 'audio/webm';
      }
      // 網頁版的 bitRate 會被瀏覽器當成「影像＋聲音」的總量，聲音只分到 1/10，所以要給大一點（實際聲音約 32 kbps）
      await _rec!.start(RecordConfig(encoder: enc, bitRate: kIsWeb ? 320000 : 32000, sampleRate: 16000, numChannels: 1), path: await io.tempPath());
      return true;
    } catch (_) {
      return false;
    }
  }

  /// 停止錄音，回傳 {b64, mime}；失敗回傳 null
  static Future<Map<String, String>?> stopRecord() async {
    try {
      final p = await _rec?.stop();
      if (p == null) return null;
      final bytes = await io.readRecorded(p);
      if (bytes == null || bytes.length < 800) return null; // 太短（不到半秒）就不要
      return {'b64': base64Encode(bytes), 'mime': _mime};
    } catch (_) {
      return null;
    }
  }

  static Future<void> cancelRecord() async {
    try {
      await _rec?.cancel();
    } catch (_) {}
  }

  // ===== 播家人錄音 =====
  static AudioPlayer? _voice;

  static Source _src(Map<String, String> v) {
    // 網頁版用 data 網址最穩；App 版直接給位元組
    if (kIsWeb) return UrlSource('data:${v['mime']};base64,${v['b64']}');
    return BytesSource(base64Decode(v['b64']!), mimeType: v['mime']);
  }

  /// 播一段錄音，回傳長度（拿不到就 null）
  static Future<Duration?> play(Map<String, String> v) async {
    try {
      _voice ??= AudioPlayer();
      await _voice!.stop();
      await _voice!.setSource(_src(v));
      Duration? d;
      try {
        d = await _voice!.getDuration().timeout(const Duration(seconds: 2));
      } catch (_) {}
      await _voice!.resume();
      return d;
    } catch (_) {
      return null;
    }
  }

  static Future<void> stop() async {
    try {
      await _voice?.stop();
    } catch (_) {}
  }

  // ===== 背景音樂 =====
  static AudioPlayer? _music;
  static const musicAsset = 'lib/assets/audio/short_music.mp3';

  static Future<void> startMusic({double volume = .2}) async {
    try {
      _music ??= AudioPlayer()..audioCache = AudioCache(prefix: '');
      await _music!.setReleaseMode(ReleaseMode.loop);
      await _music!.setVolume(volume);
      await _music!.play(AssetSource(musicAsset), volume: volume);
    } catch (_) {}
  }

  /// 家人說話時把音樂調小，說完再調回來
  static Future<void> musicVolume(double v) async {
    try {
      await _music?.setVolume(v);
    } catch (_) {}
  }

  static Future<void> pauseMusic() async {
    try {
      await _music?.pause();
    } catch (_) {}
  }

  static Future<void> resumeMusic() async {
    try {
      await _music?.resume();
    } catch (_) {}
  }

  static Future<void> stopMusic() async {
    try {
      await _music?.stop();
    } catch (_) {}
  }
}
