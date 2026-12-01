// 【負責人：張芷瑜】App 版（Android／iPhone）：錄音先存成暫存檔，再讀出來
import 'dart:io';
import 'dart:typed_data';

Future<String> tempPath() async => '${Directory.systemTemp.path}/memory_voice_${DateTime.now().millisecondsSinceEpoch}.m4a';

Future<Uint8List?> readRecorded(String path) async {
  final f = File(path);
  if (!await f.exists()) return null;
  final b = await f.readAsBytes();
  try {
    await f.delete();
  } catch (_) {}
  return b;
}
