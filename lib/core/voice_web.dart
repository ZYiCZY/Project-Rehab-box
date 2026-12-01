// 【負責人：張芷瑜】網頁版：瀏覽器錄好會給一個 blob 網址，用 http 讀出來
import 'dart:typed_data';
import 'package:http/http.dart' as http;

Future<String> tempPath() async => '';

Future<Uint8List?> readRecorded(String path) async {
  final r = await http.get(Uri.parse(path));
  return r.statusCode == 200 ? r.bodyBytes : null;
}
