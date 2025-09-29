import 'dart:convert';

String toIsoDate(String ddMMyyyy) {
  // ожидаем "dd.MM.yyyy"
  final parts = ddMMyyyy.split('.');
  if (parts.length != 3) return ddMMyyyy;
  final dd = parts[0].padLeft(2, '0');
  final mm = parts[1].padLeft(2, '0');
  final yyyy = parts[2];
  return '$yyyy-$mm-$dd';
}

String slugify(String s) {
  final lower = s.toLowerCase();
  final replaced = lower.replaceAll(RegExp(r'[^a-z0-9]+'), '_');
  return replaced.replaceAll(RegExp(r'_+'), '_').replaceAll(RegExp(r'^_|_$'), '');
}

String prettyJson(Object? data) {
  try {
    if (data is String) return data;
    return const JsonEncoder.withIndent('  ').convert(data);
  } catch (_) {
    return data.toString();
  }
}
