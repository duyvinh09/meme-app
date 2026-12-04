import 'dart:math' as math;

import 'receipt_amount_reader.dart';

class AmountRanker {
  AmountRanker(this.model);
  final Map<String, dynamic> model;
  static final money = RegExp(
    r'(?<![\p{L}\p{N}_.,])[-−]?(?:[1-9]\d{0,2}(?:, *\d{3})+(?:\.00)?|[1-9]\d{0,2}(?:\. *\d{3})+|[1-9]\d{0,2}(?: \d{3})+|[1-9]\d{3,8})(?=(?:VNĐ|VND|đ|d|₫)?(?:[^\p{L}\p{N}_.,]|$))',
    caseSensitive: false,
    unicode: true,
  );
  static final digits = RegExp(r'\d+');

  double score(String text) {
    final chars =
        text.toLowerCase().replaceAll(RegExp(r'\s\s+'), ' ').runes.toList();
    final counts = <int, int>{};
    for (var n = 2; n <= 4; n++) {
      for (var i = 0; i + n <= chars.length; i++) {
        final gram = String.fromCharCodes(chars.getRange(i, i + n));
        final k = model['vocab'][gram] as int?;
        if (k != null) counts[k] = (counts[k] ?? 0) + 1;
      }
    }
    double dot = 0, squared = 0;
    for (final e in counts.entries) {
      final value = (1 + math.log(e.value)) * (model['idf'][e.key] as num);
      squared += value * value;
      dot += value * (model['weights'][e.key] as num);
    }
    return (model['bias'] as num).toDouble() +
        (squared == 0 ? 0 : dot / math.sqrt(squared));
  }

  int? select(String text) {
    String previous = '';
    double best = double.negativeInfinity;
    int? selected;
    for (final line in text.split(RegExp(r'\r\n|\r|\n'))) {
      final previousLine = previous;
      previous = line.replaceAll(digits, 'N').toLowerCase();
      // Without a total label, a document number can look like an amount.
      if (!ReceiptAmountReader.hasTotalLabel(line)) continue;
      for (final m in money.allMatches(line)) {
        final token = m.group(0)!;
        final current = line
            .replaceFirst(token, ' AMOUNT ')
            .replaceAll(digits, 'N')
            .toLowerCase();
        final s = score('$current PREV $previousLine');
        if (s > best) {
          final number = token
              .replaceFirst(RegExp(r'\.00$'), '')
              .replaceAll(RegExp(r'[., ]'), '')
              .replaceAll('−', '-');
          final amount = int.tryParse(number);
          if (amount == null ||
              amount <= 0 ||
              amount > ReceiptAmountReader.maxAmount) {
            continue;
          }
          selected = amount;
          best = s;
        }
      }
    }
    return selected;
  }
}
