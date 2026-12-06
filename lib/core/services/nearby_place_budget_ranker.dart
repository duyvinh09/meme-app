import '../../data/models/nearby_place_model.dart';

/// Dataset prices are estimates in VND. Unknown or malformed prices never
/// become zero-cost recommendations. Per-person prices cover all members.
class PlaceBudgetPrice {
  const PlaceBudgetPrice(this.minimum, this.maximum);
  final double minimum;
  final double maximum;

  static PlaceBudgetPrice? parse(String? raw, {required int groupSize}) {
    if (raw == null || raw.trim().isEmpty) return null;
    var text = raw.toLowerCase().replaceAll('\u00a0', ' ').trim();
    final perPerson = RegExp(r'/(?:người|nguoi|person|ng)\b').hasMatch(text);
    text = text
        .replaceAll(RegExp(r'/(?:người|nguoi|person|ng)\b'), '')
        .replaceAll(RegExp(r'[~≈]'), '')
        .trim();
    final parts = text.split(RegExp(r'\s*[-–—]\s*'));
    if (parts.isEmpty || parts.length > 2) return null;
    final pattern =
        RegExp(r'^(\d+(?:[.,]\d+)*)\s*(k|tr|triệu|nghìn|nghin|vnd|đ|₫)?$');
    final matches =
        parts.map((part) => pattern.firstMatch(part.trim())).toList();
    if (matches.any((match) => match == null)) return null;
    double? amount(RegExpMatch match, String? inheritedUnit) {
      final unit = match.group(2) ?? inheritedUnit;
      final number = match.group(1)!;
      final multiplier = switch (unit) {
        'k' || 'nghìn' || 'nghin' => 1000,
        'tr' || 'triệu' => 1000000,
        _ => 1,
      };
      final normalized = multiplier == 1
          ? (RegExp(r'^\d{1,3}(?:[.,]\d{3})+$').hasMatch(number)
              ? number.replaceAll(RegExp(r'[.,]'), '')
              : number)
          : number.replaceAll(',', '.');
      final value = double.tryParse(normalized);
      if (value == null || !value.isFinite || value <= 0) return null;
      return value * multiplier;
    }

    final low = amount(matches.first!, matches.last!.group(2));
    final high = amount(matches.last!, matches.first!.group(2));
    if (low == null ||
        high == null ||
        high < low ||
        (perPerson && groupSize <= 0)) {
      return null;
    }
    final count = perPerson ? groupSize : 1;
    return PlaceBudgetPrice(low * count, high * count);
  }
}

List<NearbyPlace> rankPlacesForBudget(
  List<NearbyPlace> places, {
  required double? remainingVnd,
  required int groupSize,
}) {
  final budget = remainingVnd ?? 0;
  final useBudget = remainingVnd != null && budget.isFinite;
  final prices = {
    for (final place in places)
      place: PlaceBudgetPrice.parse(place.priceRange, groupSize: groupSize),
  };
  int tier(NearbyPlace place) {
    if (!useBudget) return 0;
    final price = prices[place];
    if (price == null) return 2;
    if (price.maximum <= budget) return 0;
    if (price.minimum <= budget) return 1;
    return 3;
  }

  final indexed = places.indexed.toList();
  indexed.sort((a, b) {
    final priority = tier(a.$2).compareTo(tier(b.$2));
    if (priority != 0) return priority;
    if (useBudget && tier(a.$2) == 3) {
      final cost = prices[a.$2]!.minimum.compareTo(prices[b.$2]!.minimum);
      if (cost != 0) return cost;
    }
    final distance = a.$2.distanceMeters.compareTo(b.$2.distanceMeters);
    return distance != 0 ? distance : a.$1.compareTo(b.$1);
  });
  return indexed.map((entry) => entry.$2).toList();
}
