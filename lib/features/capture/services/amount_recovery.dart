import 'amount_ranker.dart';
import 'amount_with_vat.dart';

String _fold(String text) {
  const groups = {
    'a': 'àáạảãâầấậẩẫăằắặẳẵ',
    'e': 'èéẹẻẽêềếệểễ',
    'i': 'ìíịỉĩ',
    'o': 'òóọỏõôồốộổỗơờớợởỡö',
    'u': 'ùúụủũưừứựửữ',
    'y': 'ỳýỵỷỹ',
    'd': 'đ',
  };
  var value = text.toLowerCase();
  for (final group in groups.entries) {
    value = value.replaceAll(RegExp('[${group.value}]'), group.key);
  }
  return value.replaceAll(RegExp(r'[\u0300-\u036f]'), '');
}

int? _grouped(String token) {
  final value = token.trim().replaceAll('o', '0');
  if (!RegExp(
          r'^(?:[1-9]\d*|[1-9]\d{0,2}(?:,\d{3})+|[1-9]\d{0,2}(?:\.\d{3})+)$')
      .hasMatch(value)) {
    return null;
  }
  return int.tryParse(value.replaceAll(RegExp(r'[.,]'), ''));
}

int? fillAmount(
    AmountRanker ranker, String text, int? Function() readLabelledAmount) {
  final folded = _fold(text);
  if (RegExp(r'\bcinema\s+\d|\b(?:phong chieu phim|rap chieu phim)\b')
          .hasMatch(folded) &&
      RegExp(r'\b(?:ticket|adult vip|adult gold)\b').hasMatch(folded)) {
    return null;
  }

  final lines = folded
      .split(RegExp(r'[\r\n]+'))
      .map((s) => s.trim())
      .where((s) => s.isNotEmpty)
      .toList();
  final totalLabel = RegExp(r'\b(?:tong|total|payment|payable|thanh toan)\b');
  final currency = RegExp(r'\b(?:usd|khr|eur|thb|jpy|gbp|aud|cad|cny|krw)\b');
  for (var i = 0; i < lines.length; i++) {
    final line = lines[i];
    if (totalLabel.hasMatch(line) &&
        currency.hasMatch(line) &&
        RegExp(r'\d').hasMatch(line)) {
      return null;
    }
    if (i >= 2 &&
        RegExp(r'^(?:tong cong|tong thanh toan|grand total)\s*:\s*(?:0(?:[.,]00)?)?$')
            .hasMatch(line)) {
      final base = RegExp(r'^(?:tong|tien hang|subtotal)\s*:\s*(.+)$')
          .firstMatch(lines[i - 2]);
      final off = RegExp(r'^(?:giam gia|chiet khau|discount)\s*:\s*(.+)$')
          .firstMatch(lines[i - 1]);
      if (base != null && off != null) {
        final price = _grouped(base[1]!);
        if (price != null && price == _grouped(off[1]!)) return null;
      }
    }
  }
  final words = _fromWords(lines);
  if (words != null) return words.value;
  final table = _fromTable(lines);
  if (table != null) return table;
  for (var i = 0; i < lines.length; i++) {
    if (!lines[i].startsWith('tong')) continue;
    final token = lines[i].split(RegExp(r'\s+')).last;
    if (!RegExp(r'[a-z]').hasMatch(token) || !RegExp(r'\d').hasMatch(token)) {
      continue;
    }
    final value = _grouped(token);
    if (value != null) {
      for (final prior in lines.take(i)) {
        if (!RegExp(r'^(?:tien hang|thanh toan)').hasMatch(prior)) continue;
        final amount = prior.split(RegExp(r'\s+')).last;
        if (_grouped(amount) == value) return value;
      }
    }
    return null;
  }
  return recoverVat(text) ?? readLabelledAmount() ?? ranker.select(text);
}

const _names = [
  'khong',
  'mot',
  'hai',
  'ba',
  'bon',
  'nam',
  'sau',
  'bay',
  'tam',
  'chin'
];

String _words(int value) {
  final parts = <String>[];
  for (final scale in [1000000, 1000, 1]) {
    final group = value ~/ scale;
    value %= scale;
    if (group == 0) continue;
    final h = group ~/ 100, t = group ~/ 10 % 10, u = group % 10;
    final hundreds = h > 0 || parts.isNotEmpty;
    if (hundreds) parts.addAll([_names[h], 'tram']);
    if (t >= 2) parts.add(_names[t]);
    if (t > 0) parts.add('muoi');
    if (t == 0 && u > 0 && hundreds) parts.add('le');
    if (u > 0) parts.add(t > 0 && u == 5 ? 'lam' : _names[u]);
    if (scale > 1) parts.add(scale == 1000 ? 'nghin' : 'trieu');
  }
  return parts.join(' ');
}

({int? value})? _fromWords(List<String> lines) {
  final price = RegExp(r'^(?:thanh \w+|tong(?: cong)?)\s*:\s*([0-9o.,]+)$');
  for (var i = 3; i < lines.length; i++) {
    final written =
        RegExp(r'^(?:bang chu\s*:\s*)?([a-z ]+) dong(?: chan)?[.!]?$')
            .firstMatch(lines[i].replaceAll('ngan', 'nghin'));
    if (written == null ||
        !RegExp(r'^giam(?: gia)?\s*:\s*0$').hasMatch(lines[i - 2])) {
      continue;
    }
    final a = price.firstMatch(lines[i - 3])?[1]?.replaceAll('o', '0');
    final b = price.firstMatch(lines[i - 1])?[1]?.replaceAll('o', '0');
    if (a == null ||
        a != b ||
        !RegExp(r'^[1-9]\d{0,2}([.,])\d{3}(?:\1\d{3})?$').hasMatch(a)) {
      continue;
    }
    final value = int.parse(a.replaceAll(RegExp(r'[.,]'), ''));
    return (value: _words(value) == written[1]!.trim() ? value : null);
  }
  return null;
}

String _formatMoney(int value) => value
    .toString()
    .replaceAllMapped(RegExp(r'\d(?=(?:\d{3})+$)'), (m) => '${m[0]},');

int? _itemSum(List<String> rows) {
  const full = r'[1-9]\d{0,2}(?:,\d{3})+';
  final normal = RegExp(' ($full)' r'$');
  final clipped = RegExp(r' ([1-9]\d{0,2}(?:,\d{3})*,\d{2})$');
  final detail = RegExp(r'^([1-9]\d*)\s+' '($full)' r'$');
  var sum = 0, count = 0;
  for (var i = 0; i < rows.length; i++) {
    final row = rows[i];
    if (!RegExp(r'[a-z]').hasMatch(row)) return null;
    final amount = normal.firstMatch(row);
    if (amount != null) {
      sum += _grouped(amount[1]!)!;
    } else {
      final short = clipped.firstMatch(row);
      if (short == null || i + 2 >= rows.length) return null;
      final line = detail.firstMatch(rows[i + 2]);
      if (line == null || line[1] != rows[i + 1]) return null;
      final value = int.parse(line[1]!) * _grouped(line[2]!)!;
      final printed = _formatMoney(value);
      if (printed.substring(0, printed.length - 1) != short[1]) return null;
      sum += value;
      i += 2;
    }
    count++;
  }
  return count >= 2 ? sum : null;
}

int? _fromTable(List<String> lines) {
  var header = -1;
  for (var i = 0; i + 1 < lines.length; i++) {
    if (lines[i] == 'mat hang') header = i;
    if (header < 0 || i < header + 3 || !lines[header + 1].startsWith('km ')) {
      continue;
    }
    if (!lines[i].startsWith('tong tien hang') ||
        !RegExp(r'can\s+\w+\s+toar?n\b').hasMatch(lines[i + 1])) {
      continue;
    }
    final value = _itemSum(lines.sublist(header + 2, i));
    if (value == null) continue;
    final printed = _formatMoney(value);
    final prefix = printed.substring(0, printed.length - 1);
    final end = RegExp(r'(?:^|[^\d,])' + RegExp.escape(prefix) + r'$');
    if (end.hasMatch(lines[i]) && end.hasMatch(lines[i + 1])) return value;
  }
  return null;
}
