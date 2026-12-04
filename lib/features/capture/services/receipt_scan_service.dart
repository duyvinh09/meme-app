import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

import '../models/receipt_scan_result.dart';
import 'amount_ranker.dart';
import 'amount_recovery.dart';
import 'receipt_amount_reader.dart';
import 'receipt_category_v3.dart';
import 'receipt_layout.dart';

class ReceiptScanService {
  static Future<ReceiptCategoryV3>? _model;
  static Future<AmountRanker>? _amountModel;
  static Future<AmountRanker> _loadAmount() async {
    final raw = await rootBundle.loadString('assets/receipt/amount_vnd.json');
    return AmountRanker(jsonDecode(raw) as Map<String, dynamic>);
  }

  static bool get isSupported => Platform.isAndroid || Platform.isIOS;

  Future<ReceiptScanResult> scan(File file) async {
    final recognizer = TextRecognizer(script: TextRecognitionScript.latin);
    try {
      final result = await recognizer
          .processImage(InputImage.fromFile(file))
          .timeout(const Duration(seconds: 20));
      final lines = result.blocks
          .expand((block) => block.lines)
          .map((line) => ReceiptLine(line.text,
              left: line.boundingBox.left,
              top: line.boundingBox.top,
              width: line.boundingBox.width,
              height: line.boundingBox.height,
              angle: line.angle ?? 0))
          .toList();
      if (lines.isEmpty && result.text.trim().isNotEmpty) {
        lines.addAll(result.text
            .split('\n')
            .where((text) => text.trim().isNotEmpty)
            .map(ReceiptLine.new));
      }
      final model = await (_model ??= ReceiptCategoryV3.load());
      final amount = await (_amountModel ??= _loadAmount());
      return await compute(_analyze, _ReceiptAnalysis(lines, model, amount));
    } finally {
      await recognizer.close();
    }
  }
}

class _ReceiptAnalysis {
  const _ReceiptAnalysis(this.lines, this.model, this.amount);
  final List<ReceiptLine> lines;
  final ReceiptCategoryV3 model;
  final AmountRanker amount;
}

ReceiptScanResult _analyze(_ReceiptAnalysis input) {
  final rows = reconstructReceiptRows(input.lines);
  final text = rows.map((line) => line.text).join('\n');
  final foreign = ReceiptAmountReader.hasForeignCurrency(rows);
  final category = ReceiptAmountReader.isBankTransferConfirmation(rows)
      ? null
      : input.model.suggest(text);
  return ReceiptScanResult(
    recognizedText: text,
    hasText: text.trim().isNotEmpty,
    foreignCurrency: foreign,
    usdCents: ReceiptAmountReader.readUsdCents(rows),
    explicitUsd: ReceiptAmountReader.explicitlyUsd(rows),
    amountVnd: foreign
        ? null
        : fillAmount(
            input.amount, text, () => ReceiptAmountReader.fromLines(rows)),
    category: category,
    apiCategories: [if (category != null) category.category],
  );
}
