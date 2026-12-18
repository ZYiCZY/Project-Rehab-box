// Web 真影片播放：使用者本機選檔 → object URL → <video controls>，不上傳、不存伺服器
// ignore: avoid_web_libraries_in_flutter
import 'dart:html' as html;
// ignore: avoid_web_libraries_in_flutter
import 'dart:ui_web' as ui_web;
import 'package:flutter/material.dart';

class LocalVideoPlayer extends StatefulWidget {
  const LocalVideoPlayer({super.key});
  @override
  State<LocalVideoPlayer> createState() => _LocalVideoPlayerState();
}

class _LocalVideoPlayerState extends State<LocalVideoPlayer> {
  static int _seq = 0;
  late final String _viewType = 'local-video-${_seq++}';
  html.VideoElement? _video;
  String? _name;
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    _video = html.VideoElement()
      ..controls = true
      ..style.width = '100%'
      ..style.height = '100%'
      ..style.backgroundColor = '#000';
    ui_web.platformViewRegistry.registerViewFactory(_viewType, (_) => _video!);
  }

  void _pick() {
    final input = html.FileUploadInputElement()..accept = 'video/*';
    input.onChange.listen((_) {
      final file = input.files?.firstOrNull;
      if (file == null) return;
      _video!.src = html.Url.createObjectUrlFromBlob(file);
      setState(() { _name = file.name; _ready = true; });
      _video!.play();
    });
    input.click();
  }

  @override
  Widget build(BuildContext context) => Column(mainAxisSize: MainAxisSize.min, children: [
        SizedBox(width: 720, height: 405, child: _ready
            ? HtmlElementView(viewType: _viewType)
            : Container(color: Colors.black87, alignment: Alignment.center,
                child: const Text('選一段家人影片來播放（只在本機，不上傳）', style: TextStyle(color: Colors.white, fontSize: 24)))),
        const SizedBox(height: 12),
        ElevatedButton(onPressed: _pick, child: Text(_name == null ? '匯入影片檔案' : '換一段影片（$_name）', style: const TextStyle(fontSize: 22))),
      ]);
}
