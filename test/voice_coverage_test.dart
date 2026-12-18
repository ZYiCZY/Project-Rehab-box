import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:mystore/core/feel.dart';
import 'package:mystore/core/hub_store.dart';
import 'package:mystore/core/ui.dart';
import 'package:mystore/home/memory_short.dart';
import 'package:mystore/home/recommend.dart';

void main() {
  test('son and daughter use subtitles without requesting synthesized audio', () async {
    final previous = HubStore.companion;
    addTearDown(() => HubStore.companion = previous);
    for (final companion in ['son', 'daughter', 'boy', 'girl']) {
      HubStore.companion = companion;
      final subtitles = companion == 'son' || companion == 'daughter';
      expect(Feel.companionUsesSubtitlesOnly, subtitles);
      if (subtitles) {
        expect(await Feel.prefetch('這一句沒有預錄音檔。'), isNull);
        expect(Feel.hasTts('這一句沒有預錄音檔。'), isFalse);
      }
    }
  });

  test('memory mole prompts never resolve to obsolete rhythm recordings', () {
    for (final line in [
      '第一段・反應：地鼠出現就點牠。',
      '第二段・記憶：記住地鼠在哪幾個洞，躲起來後點記住的洞。',
      '點剛才有地鼠的 2 個洞。',
      '反應點中 1／2 隻，另一隻跑掉了，沒關係。',
      '第 1 回，先聽節拍',
      '洞口先露出帽子，就準備好。',
    ]) {
      expect(Feel.resolveClip(line), isNull, reason: 'Must not play obsolete recording: $line');
    }
  });

  test('all supported prerecorded lines resolve to existing boy and girl voice mp3 files', () {
    const howTos = <List<String>>[
      grocerySteps,
      ['先看清楚每個數字的位置。', '從 1 開始，照順序點數字。', '點錯時會再顯示一次，慢慢看就好。'],
      ['把手機橫拿，像拿茶壺一樣。', '慢慢往前傾斜，把茶倒到杯子上的那條線。', '倒到線就把手機轉回來。手越穩，茶面越平。'],
      ['先選一張照片。', '點兩塊，它們就會交換位置，把照片拼回來。', '拼好之後，聊聊這張照片的故事。'],
      ['噘起嘴，對著手機下方的麥克風。', '慢慢、長長地吐氣，球就會升起來。', '照畫面的提示吸氣、吐氣，一關一關練。'],
      ['對著手機麥克風吐氣，熱氣球就往上飛。', '輕輕吹飛低低的，用力吹飛高高的。', '碰到星星就收起來；不吹會慢慢降下來。'],
    ];

    final lines = <String>[
      // Login & settings
      '誰要練習呢？點自己的頭像',
      '您好！我是孫子，今天我來陪您一起練習喔！',
      '您好！我是孫女，今天我來陪您一起練習喔！',
      // Tutorial steps 1-3
      '王阿嬤好！按橘色按鈕，我陪您玩一個活動。',
      '想玩別的，按這裡自己選。',
      '忘記了就按「怎麼用？」，我再說一次給您聽。',
      // All 7 invitations with greeting
      for (final inv in Recommend.invitations.values) '王阿嬤早安！$inv',
      // Trial prompts
      '點一張牌，看看是什麼。',
      '再點另一張牌。',
      '兩張都是番茄，配對成功！',
      // How-tos (both normal and legacy double-period forms)
      for (final steps in howTos) ...[
        steps.asMap().entries.map((e) => '第${e.key + 1}，${e.value}').join(),
        steps.asMap().entries.map((e) => '第${e.key + 1}，${e.value}').join('。'),
        steps.join('。'),
      ],
      // Grocery (FindGameEat / Memorize / Card)
      '我回來了！今天想吃番茄炒蛋',
      '我回來了！今天想吃炒高麗菜',
      '我回來了！今天想吃蔥花蛋',
      '番茄炒蛋要用番茄、雞蛋、蔥',
      '炒高麗菜要用高麗菜、胡蘿蔔、香菇',
      '蔥花蛋要用雞蛋、蔥、香菇',
      '先記住食材的位置，再按「我記好了」。',
      '好厲害！這次牌變多了，先記住食材的位置，再按「我記好了」。',
      '這次牌少一點，慢慢來。先記住食材的位置，再按「我記好了」。',
      '牌蓋起來囉！一次翻兩張，找出一樣的。',
      '另一張番茄亮起來了，點它試試看。',
      '這兩張都是雞蛋，一起找找看。',
      '配對成功！番茄要 2 份，已經有 1 份，還剩 2 對。',
      '配對成功！蔥找到了，還剩 1 對。',
      '太棒了！全部配對完成，可以煮番茄炒蛋了！',
      '太棒了！全部配對完成，可以煮炒高麗菜了！',
      '太棒了！全部配對完成，可以煮蔥花蛋了！',
      // Number memory
      '記住數字的位置，記好了就從1開始點',
      '生命用完了，今天辛苦了',
      '這一回合全對！',
      '這一回合完成了！',
      for (var n = 1; n <= 9; n++) '要找的是$n，再偷看一眼',
      // Balloon
      '開始囉，慢慢吐氣讓熱氣球飛起來',
      // Puzzle
      '這張照片您看了比較久，我們來拼這張',
      '錄好了，家人會聽到喔',
      '放學的鐘聲響了，孩子們一路跑到巷口的柑仔店，玻璃罐裡的糖果亮晶晶的……',
      '鍋子一熱，雞蛋滑進去「滋」的一聲，番茄的香味飄滿整間廚房……',
      '午後的客廳，茶壺冒著白煙，大家坐在小圓桌旁邊，聊著今天巷口的新鮮事……',
      '傍晚的巷子裡，鄰居搬出板凳乘涼，孩子們跑來跑去，媽媽在門口喊回家吃飯……',
      '隔壁的門總是開著，走進去就有人招呼「呷飽未？」……',
      '一家人圍在客廳，電視開著，桌上擺著水果，大家有說有笑……',
      '看著這張照片，好像又回到了那一天……',
      // Result coachLine variants
      '第一次玩就完成了，好厲害！',
      '比上次多了 2 回！，有進步喔！',
      '跟上次一樣穩，很棒！',
      '跟上次一樣穩，很棒！接下來要泡茶，還是今天先到這裡？',
      '番茄炒蛋做好了！謝謝您陪我找食材。',
      '數字記憶完成了！謝謝您陪我玩，想休息也可以。',
      // MemoryShort openings, demo photos, user default, ending, letters
      '謝謝您今天來練習，送您一段回憶。',
      '今天練了 2 個遊戲，泡茶還比上次進步了！送您一段回憶。',
      '今天練了 1 個遊戲，辛苦了！送您一段回憶。',
      for (final p in MemoryStore.demo) ...['${p.line} ${p.ask}', p.ask],
      '這是家人特別為您選的照片。慢慢看，想到什麼都可以說說看。 看到這張照片，您想到什麼？',
      '看到這張照片，您想到什麼？',
      '明天練習完，還有新的回憶喔！',
      for (final l in HubStore.letters) l[1],
      // Rest dialog
      '休息一下，準備好了再繼續，我在這裡等您。',
    ];

    final resolvedKeys = <String>{};
    for (final line in lines) {
      final key = Feel.resolveClip(line);
      expect(key, isNotNull, reason: 'No voice clip mapped for: $line');
      resolvedKeys.add(key!);
    }

    for (final key in resolvedKeys) {
      for (final gender in ['boy', 'girl']) {
        final f = File('lib/assets/audio/voice/$gender/$key.mp3');
        expect(f.existsSync(), isTrue, reason: 'Missing ${f.path}');
        expect(f.lengthSync(), greaterThan(5000), reason: 'Too small ${f.path}');
      }
    }
  });
}
