import 'package:intl/intl.dart';

final _dateFormat = DateFormat('dd/MM/yyyy', 'es');
final _timeFormat = DateFormat('HH:mm', 'es');
final _usdFormat = NumberFormat('#,##0.00', 'es');
final _vesFormat = NumberFormat('#,##0.00', 'es');

String formatDate(DateTime? d) => d == null ? '—' : _dateFormat.format(d);
String formatTime(DateTime? d) => d == null ? '—' : _timeFormat.format(d);
String formatDateTime(DateTime? d) =>
    d == null ? '—' : '${_dateFormat.format(d)} ${_timeFormat.format(d)}';
String formatDateOnly(String? iso) {
  if (iso == null) return '—';
  return _dateFormat.format(DateTime.parse(iso));
}
String formatUsd(num? amount) => amount == null ? '—' : '\$${_usdFormat.format(amount)}';
String formatVes(num? amount) => amount == null ? '—' : 'Bs ${_vesFormat.format(amount)}';

String whatsappUrl(String telefono, String mensaje) {
  final number = telefono.replaceAll(RegExp(r'[^\d+]'), '');
  final encoded = Uri.encodeComponent(mensaje);
  return 'https://wa.me/$number?text=$encoded';
}
