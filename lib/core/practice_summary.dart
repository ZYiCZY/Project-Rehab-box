/// Only report stored observations. Legacy sessions may lack the new fields.
String practiceSummary(Map<String, dynamic> row) {
  final parts = <String>[];
  bool count(dynamic x) => x is int && x >= 0;
  void pair(String title, String a, String b) {
    final hits = row[a], total = row[b];
    if (count(hits) && count(total) && total > 0 && hits <= total) {
      parts.add('$title $hits／$total');
    }
  }
  if (row['game'] == 'mole' && row['mode'] == 'reaction_memory_v2') {
    pair('點中', 'reactionHits', 'reactionTrials');
    pair('記住', 'memoryCorrect', 'memoryTotal');
  } else if (row['game'] == 'puzzle') {
    final n = row['n'], sec = row['sec'], moves = row['moves'];
    if (count(n) && n > 0) parts.add('$n×$n');
    if (count(moves)) parts.add('交換 $moves 次');
    if (count(sec)) parts.add('${sec ~/ 60} 分 ${sec % 60} 秒');
  }
  return parts.isEmpty ? '已完成' : parts.join('・');
}
