import 'package:flutter/services.dart';
import 'package:mystore/home/family_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mystore/core/hub_store.dart';
import 'package:mystore/main.dart' as app;
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('a shared tablet opens the chooser and can switch profiles from home', (tester) async {
    SharedPreferences.setMockInitialValues({
      'hub_profiles': '[{"id":"A","name":"阿秀"},{"id":"C","name":"阿芬"},{"id":"D","name":"阿花"},{"id":"E","name":"阿春"},{"id":"B","name":"阿明"}]',
      'hub_current': 'A',
      'mystore_hub_v1_A': '{"id":"A","tutorial":true}',
      'mystore_hub_v1_B': '{"id":"B","tutorial":true}',
    });
    await tester.binding.setSurfaceSize(const Size(390, 844));
    app.main();
    Future<void> tapText(String label) async { await tester.ensureVisible(find.text(label).first); await tester.pump(const Duration(milliseconds: 300)); await tester.tap(find.text(label).first); await tester.pump(const Duration(milliseconds: 300)); }
    Future<void> waitForText(String label) async {
      for (var frame = 0; frame < 100 && find.text(label).evaluate().isEmpty; frame++) {
        await tester.pump(const Duration(milliseconds: 20));
      }
      expect(find.text(label), findsOneWidget);
    }

    await waitForText('誰要練習呢？');
    await tapText('下一頁');
    await waitForText('阿明');
    await tapText('阿明');
    await waitForText('阿明，您好！');
    expect(HubStore.profileId, 'B');
    await tapText('換人');
    await waitForText('誰要練習呢？');
    await tapText('阿秀');
    await waitForText('阿秀，您好！');
    expect(HubStore.profileId, 'A');
    await tapText('試翻牌');
    await waitForText('試翻牌・不計分');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('？').first);
    await tester.pump();
    await tester.tap(find.text('？').last);
    await waitForText('兩張都是番茄，配對成功！');
    expect(HubStore.log, isEmpty);
    await tapText('回首頁');
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump();
    // 報告 v25：首頁已移除「家人」按鈕；使用者本人從「紀錄」進入，在同一頁切到設定
    expect(find.text('家人'), findsNothing);
    await tapText('紀錄');
    await waitForText('我的紀錄');
    await tapText('設定');
    await waitForText('匯出研究資料');
    await tester.pump();
    await tester.ensureVisible(find.text('關').last); await tester.pump(); await tester.tap(find.text('關').last);
    await tester.pump();
    await tester.ensureVisible(find.descendant(of: find.byType(FamilyPage), matching: find.text('回首頁'))); await tester.pump(); await tester.tap(find.descendant(of: find.byType(FamilyPage), matching: find.text('回首頁')));
    await waitForText('開啟語音');
    await tapText('開啟語音');
    await waitForText('再聽一次');
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
