import 'package:flutter_test/flutter_test.dart';
import 'package:meme_app/core/services/nearby_place_budget_ranker.dart';
import 'package:meme_app/data/models/nearby_place_model.dart';

NearbyPlace place(String id, String? price, double distance) => NearbyPlace(
    id: id,
    name: id,
    category: 'Food',
    latitude: 16,
    longitude: 108,
    distanceMeters: distance,
    priceRange: price);

void main() {
  test('Dataset ranges and per-person costs use the whole group', () {
    final price = PlaceBudgetPrice.parse('100k - 200k/người', groupSize: 4)!;
    expect(price.minimum, 400000);
    expect(price.maximum, 800000);
    expect(PlaceBudgetPrice.parse('~1.2tr', groupSize: 4)!.maximum, 1200000);
    expect(
        PlaceBudgetPrice.parse('~1tr/người', groupSize: 4)!.maximum, 4000000);
    expect(PlaceBudgetPrice.parse('100-200k', groupSize: 2)!.minimum, 100000);
    expect(
        PlaceBudgetPrice.parse('1.200.000đ', groupSize: 2)!.maximum, 1200000);
  });
  test('Missing, symbolic, reversed and invalid prices are unknown', () {
    for (final value in [
      null,
      '',
      r'$$',
      '261k - 4k/người',
      'free?',
      '-200k',
      'NaN',
      'USD 10'
    ]) {
      expect(PlaceBudgetPrice.parse(value, groupSize: 4), isNull,
          reason: value);
    }
    expect(PlaceBudgetPrice.parse('100k/người', groupSize: 0), isNull);
  });
  test('Affordable group prices outrank nearer expensive and unknown places',
      () {
    final input = [
      place('over', '300k/người', 10),
      place('unknown', null, 20),
      place('partial', '100k - 200k/người', 30),
      place('fits', '50k - 100k/người', 900)
    ];
    expect(
        rankPlacesForBudget(input, remainingVnd: 500000, groupSize: 4)
            .map((p) => p.id),
        ['fits', 'partial', 'unknown', 'over']);
    expect(input.first.id, 'over'); // Shared API cache must not be mutated.
  });
  test('Budget changes rerank cached results, independent for each group', () {
    final input = [
      place('near', '150k/người', 10),
      place('far', '50k/người', 800)
    ];
    expect(
        rankPlacesForBudget(input, remainingVnd: 400000, groupSize: 4).first.id,
        'far');
    expect(
        rankPlacesForBudget(input, remainingVnd: 800000, groupSize: 4).first.id,
        'near');
    expect(
        rankPlacesForBudget(input, remainingVnd: 200000, groupSize: 1).first.id,
        'near');
  });
  test('Unknown balance retains distance order; equal-budget boundary fits',
      () {
    final input = [place('far', '100k/người', 800), place('near', null, 10)];
    expect(
        rankPlacesForBudget(input, remainingVnd: null, groupSize: 4).first.id,
        'near');
    expect(
        rankPlacesForBudget(input, remainingVnd: 400000, groupSize: 4).first.id,
        'far');
    expect(rankPlacesForBudget(input, remainingVnd: 0, groupSize: 4).first.id,
        'near');
    expect(
        rankPlacesForBudget(input, remainingVnd: -100000, groupSize: 4)
            .first
            .id,
        'near');
  });
}
