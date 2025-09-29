import 'dart:convert';
import 'package:flutter/services.dart' show rootBundle;

class DataRepository {
  static Map<String, List<String>>? _countriesCities;
  static List<String>? _languages;
  static List<String>? _interests;

  static Future<void> preload() async {
    await Future.wait([
      _loadCountriesCities(),
      _loadLanguages(),
      _loadInterests(),
    ]);
  }

  static Future<void> _loadCountriesCities() async {
    if (_countriesCities != null) return;
    final s = await rootBundle.loadString('assets/data/countries_cities.json');
    final Map<String, dynamic> jsonMap = json.decode(s);
    _countriesCities = jsonMap.map((k, v) => MapEntry(k, List<String>.from(v as List)));
  }

  static Future<void> _loadLanguages() async {
    if (_languages != null) return;
    final s = await rootBundle.loadString('assets/data/languages.json');
    _languages = List<String>.from(json.decode(s) as List);
  }

  static Future<void> _loadInterests() async {
    if (_interests != null) return;
    final s = await rootBundle.loadString('assets/data/interests.json');
    _interests = List<String>.from(json.decode(s) as List);
  }

  static Future<List<String>> getCountries() async {
    await _loadCountriesCities();
    final keys = _countriesCities!.keys.toList()..sort();
    return keys;
  }

  static Future<List<String>> getCities(String country) async {
    await _loadCountriesCities();
    final cities = _countriesCities![country] ?? <String>[];
    final list = List<String>.from(cities)..sort();
    return list;
  }

  static Future<List<String>> getLanguages() async {
    await _loadLanguages();
    final list = List<String>.from(_languages!)..sort();
    return list;
  }

  static Future<List<String>> getInterests() async {
    await _loadInterests();
    final list = List<String>.from(_interests!)..sort();
    return list;
  }
}
