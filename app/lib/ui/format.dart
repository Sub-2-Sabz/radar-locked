String money(double? v) {
  if (v == null) return 'Unknown';
  if (v >= 1e9) return '\$${(v / 1e9).toStringAsFixed(1)}B';
  if (v >= 1e6) return '\$${(v / 1e6).toStringAsFixed(1)}M';
  if (v >= 1e3) return '\$${(v / 1e3).toStringAsFixed(0)}K';
  return '\$${v.toStringAsFixed(0)}';
}

/// "1d 03h", "2h 05m", "04:09"
String countdown(int ms) {
  if (ms <= 0) return 'Open';
  final d = Duration(milliseconds: ms);
  String two(int n) => n.toString().padLeft(2, '0');
  if (d.inDays > 0) return '${d.inDays}d ${two(d.inHours % 24)}h';
  if (d.inHours > 0) return '${d.inHours}h ${two(d.inMinutes % 60)}m';
  return '${two(d.inMinutes)}:${two(d.inSeconds % 60)}';
}

String clockTime(int ms, {bool millis = false}) {
  final t = DateTime.fromMillisecondsSinceEpoch(ms);
  String two(int n) => n.toString().padLeft(2, '0');
  final base = '${two(t.hour)}:${two(t.minute)}:${two(t.second)}';
  return millis ? '$base.${t.millisecond ~/ 100}' : base;
}
