import 'package:intl/intl.dart';

class AppFormatters {
  static final NumberFormat _currency = NumberFormat.currency(
    locale: 'id_ID',
    symbol: 'Rp ',
    decimalDigits: 0,
  );

  static final NumberFormat _number = NumberFormat('#,##0', 'id_ID');

  static String rupiah(num value) => _currency.format(value);

  static String compactRupiah(num value) {
    if (value >= 1000000) {
      final jt = value / 1000000;
      final formatted = jt == jt.roundToDouble()
          ? jt.toStringAsFixed(0)
          : jt.toStringAsFixed(1).replaceAll('.', ',');
      return '${formatted}jt';
    }
    if (value >= 1000) {
      return '${(value / 1000).round()}rb';
    }
    return value.toStringAsFixed(0);
  }

  static String number(num value) => _number.format(value);

  static String dateShort(DateTime date) {
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    return '$day/$month/${date.year}';
  }

  static String dateIndoFull(DateTime date) {
    const days = [
      'Senin',
      'Selasa',
      'Rabu',
      'Kamis',
      'Jumat',
      'Sabtu',
      'Minggu',
    ];
    final dayName = days[date.weekday - 1];
    return '$dayName, ${dateShort(date)}';
  }

  static String dateTimeShort(DateTime date) {
    final hh = date.hour.toString().padLeft(2, '0');
    final mm = date.minute.toString().padLeft(2, '0');
    return '${dateShort(date)} $hh:$mm';
  }

  static String generateInvoice(String prefix) {
    final now = DateTime.now();
    final y = now.year.toString().substring(2);
    final m = now.month.toString().padLeft(2, '0');
    final d = now.day.toString().padLeft(2, '0');
    final s = (now.millisecondsSinceEpoch % 10000).toString().padLeft(4, '0');
    return '$prefix-$y$m$d-$s';
  }
}
