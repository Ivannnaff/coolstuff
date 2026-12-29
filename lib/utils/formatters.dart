const List<String> _shortMonths = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'Mei',
  'Jun',
  'Jul',
  'Agu',
  'Sep',
  'Okt',
  'Nov',
  'Des',
];

const List<String> _longMonths = [
  'Januari',
  'Februari',
  'Maret',
  'April',
  'Mei',
  'Juni',
  'Juli',
  'Agustus',
  'September',
  'Oktober',
  'November',
  'Desember',
];

String formatRupiah(int amount) {
  final digits = amount.abs().toString();
  final buffer = StringBuffer();

  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) {
      buffer.write('.');
    }
    buffer.write(digits[i]);
  }

  return '${amount < 0 ? '-' : ''}Rp $buffer';
}

int discountPercent(int price, int originalPrice) {
  if (originalPrice <= 0 || originalPrice <= price) {
    return 0;
  }
  return ((1 - price / originalPrice) * 100).round();
}

String formatAspectRatio(double value) => value.toStringAsFixed(2);

String formatClock(DateTime dateTime) {
  final local = dateTime.toLocal();
  final hour = local.hour.toString().padLeft(2, '0');
  final minute = local.minute.toString().padLeft(2, '0');
  return '$hour.$minute';
}

String formatShortDate(DateTime dateTime) {
  final local = dateTime.toLocal();
  return '${local.day} ${_shortMonths[local.month - 1]}';
}

String formatLongDate(DateTime dateTime) {
  final local = dateTime.toLocal();
  return '${local.day} ${_longMonths[local.month - 1]} ${local.year}';
}

bool _isSameLocalDay(DateTime a, DateTime b) {
  final localA = a.toLocal();
  final localB = b.toLocal();
  return localA.year == localB.year &&
      localA.month == localB.month &&
      localA.day == localB.day;
}

String formatDayLabel(DateTime dateTime, {DateTime? now}) {
  final reference = (now ?? DateTime.now()).toLocal();
  final local = dateTime.toLocal();
  if (_isSameLocalDay(local, reference)) {
    return 'Hari ini';
  }
  final yesterday = DateTime(reference.year, reference.month, reference.day).subtract(
    const Duration(days: 1),
  );
  if (_isSameLocalDay(local, yesterday)) {
    return 'Kemarin';
  }
  return formatLongDate(local);
}

/// Timestamp shown on conversation tiles and message bubbles.
String formatChatTimestamp(DateTime dateTime, {DateTime? now}) {
  final reference = (now ?? DateTime.now()).toLocal();
  final local = dateTime.toLocal();
  if (_isSameLocalDay(local, reference)) {
    return formatClock(local);
  }
  final yesterday = DateTime(reference.year, reference.month, reference.day).subtract(
    const Duration(days: 1),
  );
  if (_isSameLocalDay(local, yesterday)) {
    return 'Kemarin';
  }
  if (local.year == reference.year) {
    return formatShortDate(local);
  }
  return '${formatShortDate(local)} ${local.year}';
}

String formatCountBadge(int count) => count > 99 ? '99+' : '$count';
