import 'package:flutter/material.dart';
/// 非 Web 平台：影片匯入僅 Web 支援（本機 object URL，不上傳）
class LocalVideoPlayer extends StatelessWidget {
  const LocalVideoPlayer({super.key});
  @override
  Widget build(BuildContext context) => const Center(child: Text('影片播放請用網頁版開啟'));
}
