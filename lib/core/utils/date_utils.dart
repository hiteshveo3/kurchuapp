import 'package:intl/intl.dart';

abstract final class KDateUtils {
  static String shortDate(DateTime value) =>
      DateFormat('MMM d, y').format(value);

  static String dayAndMonth(DateTime value) =>
      DateFormat('MMM d').format(value);
}
