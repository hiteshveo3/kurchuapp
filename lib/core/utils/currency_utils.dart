import 'package:intl/intl.dart';

abstract final class CurrencyUtils {
  static String format(num amount, {String symbol = r'$'}) {
    return NumberFormat.currency(
      symbol: symbol,
      decimalDigits: 0,
    ).format(amount);
  }
}
