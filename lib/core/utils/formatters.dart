String two(int v) => v.toString().padLeft(2, '0');

String formatTime(DateTime t) => '${two(t.hour)}:${two(t.minute)}';

String formatTemp(double t) => '${t.toStringAsFixed(1).replaceAll('.', ',')}°';

String formatAgo(DateTime t, {DateTime? now}) {
  final diff = (now ?? DateTime.now()).difference(t);
  if (diff.inSeconds < 30) return 'только что';
  if (diff.inMinutes < 1) return '${diff.inSeconds} сек назад';
  if (diff.inMinutes < 60) return '${diff.inMinutes} мин назад';
  return '${diff.inHours} ч назад';
}

String formatDuration(Duration d) {
  if (d.inMinutes < 60) return '${d.inMinutes} мин';
  final m = d.inMinutes % 60;
  return m == 0 ? '${d.inHours} ч' : '${d.inHours} ч $m мин';
}

String formatDistance(double meters) {
  if (meters < 1000) return '${meters.round()} м';
  return '${(meters / 1000).toStringAsFixed(1).replaceAll('.', ',')} км';
}

String formatSteps(int steps) {
  final s = steps.toString();
  final buf = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) buf.write(' ');
    buf.write(s[i]);
  }
  return buf.toString();
}
