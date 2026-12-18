import 'package:flutter_test/flutter_test.dart';
import 'package:mystore/core/practice_summary.dart';

void main() {
  test('separates reaction and memory', () {
    expect(practiceSummary({'game':'mole','mode':'reaction_memory_v2',
      'reactionHits':0,'reactionTrials':10,'memoryCorrect':7,'memoryTotal':11}),
      '點中 0／10・記住 7／11');
  });
  test('handles legacy and malformed records', () {
    expect(practiceSummary({'game':'mole','acc':90}), '已完成');
    expect(practiceSummary({'game':'mole','mode':'reaction_memory_v2',
      'memoryCorrect':1,'memoryTotal':0}), '已完成');
  });
  test('puzzle uses solving time only', () {
    expect(practiceSummary({'game':'puzzle','n':3,'moves':9,'sec':65,'sessionSec':140}),
      '3×3・交換 9 次・1 分 5 秒');
  });
}
