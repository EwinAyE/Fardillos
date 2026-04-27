import 'package:intl/intl.dart';

final NumberFormat _moneyFormatter = NumberFormat.currency(
  locale: 'es_BO',
  symbol: 'Bs ',
  decimalDigits: 2,
);

final DateFormat _dateFormatter = DateFormat('dd/MM/yyyy HH:mm', 'es_BO');

String formatMoney(num value) => _moneyFormatter.format(value);

String formatDateTime(DateTime value) => _dateFormatter.format(value);
