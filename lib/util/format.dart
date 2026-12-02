import 'package:intl/intl.dart';

String dueLabel(DateTime d, {DateTime? now}) {
  final n = now ?? DateTime.now();
  final diff = DateTime(d.year, d.month, d.day)
      .difference(DateTime(n.year, n.month, n.day))
      .inDays;
  final t = DateFormat.jm().format(d);
  if (diff == 0) return 'Today, $t';
  if (diff == 1) return 'Tomorrow, $t';
  if (diff == -1) return 'Yesterday, $t';
  final day =
      (d.year == n.year ? DateFormat('EEE d MMM') : DateFormat('d MMM y'))
          .format(d);
  return '$day, $t';
}
