import 'amount_ranker.dart';

final _subtotal = RegExp(r'^(?:subtotal|total):\s*([1-9]\d*|[1-9]\d{0,2}(?:,\d{3})+)$', caseSensitive: false);
final _tax = RegExp(r'^vat\s+(\d{1,2})%:\s*([1-9]\d*|[1-9]\d{0,2}(?:,\d{3})+)$', caseSensitive: false);
final _payment = RegExp(r'^payment amount:\s*([a-z0-9,]+)$', caseSensitive: false);
final _letter = RegExp(r'[a-z]', caseSensitive: false);

int? recoverVat(String text) {
  final lines = text.split(RegExp(r'\r\n|\r|\n')).map((s) => s.trim()).toList();
  final recovered = <int>{};
  for (var i = 2; i < lines.length; i++) {
    final base = _subtotal.firstMatch(lines[i - 2]);
    final tax = _tax.firstMatch(lines[i - 1]);
    final pay = _payment.firstMatch(lines[i]);
    if (base == null || tax == null || pay == null) continue;
    final subtotal = BigInt.parse(base[1]!.replaceAll(',', ''));
    final vat = BigInt.parse(tax[2]!.replaceAll(',', ''));
    if (subtotal * BigInt.parse(tax[1]!) != vat * BigInt.from(100)) continue;
    final total = subtotal + vat;
    final token = pay[1]!;
    if (_letter.allMatches(token).length != 1 || !total.isValidInt) continue;
    var expected = total.toString();
    if (token.contains(',')) {
      expected = expected.replaceAllMapped(RegExp(r'\d(?=(?:\d{3})+$)'), (m) => '${m[0]},');
    }
    if (expected.length != token.length) continue;
    final index = _letter.firstMatch(token)!.start;
    if (expected[index] == ',') continue;
    if (token.replaceRange(index, index + 1, expected[index]) == expected) {
      recovered.add(total.toInt());
    }
  }
  return recovered.length == 1 ? recovered.single : null;
}

int? selectWithVat(AmountRanker ranker, String text) =>
    recoverVat(text) ?? ranker.select(text);
