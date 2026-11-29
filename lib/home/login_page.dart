// 【負責人：張芷瑜】
// 【張芷瑜負責】登入（第一次使用）
// 設計依據：A25 Grindrod 2018、A26 Gupta 2026——長者不用帳號密碼；
// 第一次問「怎麼稱呼您」，系統自動產生編號；名字只存在手機，數據只綁編號。
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:mystore/main_game.dart';
import 'package:mystore/core/hub_store.dart';
import 'package:mystore/core/ui.dart';

class LoginPage extends StatefulWidget {
  final MyStoreGame game;
  const LoginPage({super.key, required this.game});
  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final ctrl = TextEditingController();

  void done(String name) {
    if (name.trim().isEmpty) return;
    const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final r = Random();
    HubStore.profileName = name.trim();
    HubStore.profileId ??= List.generate(4, (_) => chars[r.nextInt(chars.length)]).join();
    HubStore.save();
    widget.game.overlays.clear();
    widget.game.overlays.add('HubMenu');
  }

  @override
  Widget build(BuildContext context) {
    final g = widget.game;
    return Scene(
      child: Center(
        child: Panel(
          padding: const EdgeInsets.all(32),
          child: SizedBox(
            width: 640,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text('歡迎來到巷口健仔店', style: ts(g, 40, w: FontWeight.w900, serif: true)),
              const SizedBox(height: 8),
              Text('我們要怎麼稱呼您？', style: ts(g, 30, w: FontWeight.w700)),
              const SizedBox(height: 18),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                for (final n in ['阿嬤', '阿公', '奶奶', '爺爺'])
                  Padding(padding: const EdgeInsets.symmetric(horizontal: 8), child: BigBtn(g, n, width: 130, onTap: () => done(n))),
              ]),
              const SizedBox(height: 18),
              Text('或是自己輸入（家人可以幫忙）', style: ts(g, 22, color: C.muted)),
              const SizedBox(height: 8),
              SizedBox(
                width: 420,
                child: TextField(
                  controller: ctrl,
                  style: ts(g, 28),
                  textAlign: TextAlign.center,
                  decoration: InputDecoration(filled: true, fillColor: C.card, border: OutlineInputBorder(borderRadius: BorderRadius.circular(18))),
                  onSubmitted: done,
                ),
              ),
              const SizedBox(height: 18),
              BigBtn(g, '好了', primary: true, width: 240, onTap: () => done(ctrl.text)),
              const SizedBox(height: 10),
              Text('名字只會存在這支手機裡', style: ts(g, 20, color: C.muted)),
            ]),
          ),
        ),
      ),
    );
  }
}
