import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/services.dart';
import '../models/receipt_scan_result.dart';
import 'receipt_text.dart';

class ReceiptCategoryV3 {
  ReceiptCategoryV3(this.model);
  final Map<String, dynamic> model;

  static Future<ReceiptCategoryV3> load() async {
    final raw = await rootBundle.loadString('assets/receipt/category_v3.json');
    return ReceiptCategoryV3(jsonDecode(raw) as Map<String, dynamic>);
  }

  ReceiptCategorySuggestion? suggest(String input) {
    if (input.trim().isEmpty) return null;
    final normalized = normalizeReceiptText(input);
    final heading = input.split('\n').take(3).any((line) => const {
          'phongchieuphim',
          'rapchieuphim'
        }.contains(normalizeReceiptText(line).replaceAll(RegExp(r'\s+'), '')));
    final cinema =
        RegExp(r'\bcinema\s+\d|\b(?:phong chieu phim|rap chieu phim)\b')
            .hasMatch(normalized);
    final ticket =
        RegExp(r'\b(?:ticket|adult vip|adult gold)\b').hasMatch(normalized);
    if (heading || (cinema && ticket)) {
      return const ReceiptCategorySuggestion('Giải trí', 1);
    }
    final chars =
        input.toLowerCase().replaceAll(RegExp(r'\s\s+'), ' ').runes.toList();
    final features = <int, double>{};
    for (var n = 2; n <= 4; n++) {
      for (var i = 0; i + n <= chars.length; i++) {
        final gram = String.fromCharCodes(chars.getRange(i, i + n));
        final index = model['vocab'][gram] as int?;
        if (index != null) {
          features.update(index, (x) => x + 1, ifAbsent: () => 1.0);
        }
      }
    }
    if (features.isEmpty) return null;
    features.updateAll((i, tf) => tf * (model['idf'][i] as num).toDouble());
    final norm =
        math.sqrt(features.values.fold<double>(0, (sum, x) => sum + x * x));
    final scores = List<double>.from(model['bias']);
    for (var k = 0; k < scores.length; k++) {
      for (final entry in features.entries) {
        scores[k] +=
            entry.value / norm * (model['weights'][k][entry.key] as num);
      }
    }
    final best = scores.indexOf(scores.reduce((a, b) => a > b ? a : b));
    final denom =
        scores.fold<double>(0, (sum, x) => sum + math.exp(x - scores[best]));
    return ReceiptCategorySuggestion(
        model['labels'][best] as String, 1 / denom);
  }
}
