import 'dart:math' as math;

import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../../../data/models/transaction_model.dart';

class GroupExpenseTimeline {
  GroupExpenseTimeline(Iterable<TransactionModel> transactions)
      : transactions = List.unmodifiable(
          transactions.where(_isExpense).toList()
            ..sort((a, b) {
              final byDate = a.createdAt.compareTo(b.createdAt);
              return byDate == 0 ? a.id.compareTo(b.id) : byDate;
            }),
        ) {
    double total = 0;
    _totals = [
      0,
      for (final transaction in this.transactions) total += transaction.amount
    ];
    _positions = this.transactions.map(_positionOf).toList();
    allPositions = Set.unmodifiable(_positions.whereType<LatLng>());
    final areas = <_ExpenseAreaBuilder>[];
    for (var i = 0; i < _positions.length; i++) {
      final position = _positions[i];
      if (position == null) continue;
      final areaIndex = _areaIndices.putIfAbsent(position, () {
        var nearestIndex = areas.length;
        var distanceLimit = 25.0;
        for (var index = 0; index < areas.length; index++) {
          final distance = _distanceKm(position, areas[index].anchor);
          if (distance <= distanceLimit) {
            nearestIndex = index;
            distanceLimit = distance;
          }
        }
        if (nearestIndex == areas.length) {
          areas.add(_ExpenseAreaBuilder(position));
        }
        return nearestIndex;
      });
      areas[areaIndex].add(position, this.transactions[i]);
    }
    this.areas = List.unmodifiable(areas.map((area) => area.build()));
  }

  final List<TransactionModel> transactions;
  late final List<double> _totals;
  late final List<LatLng?> _positions;
  late final Set<LatLng> allPositions;
  late final List<GroupExpenseArea> areas;
  final _areaIndices = <LatLng, int>{};

  int get length => transactions.length;

  int? areaIndexOf(LatLng? position) => _areaIndices[position];

  static Map<DateTime, List<TransactionModel>> expensesByMonth(
    Iterable<TransactionModel> transactions,
  ) {
    final months = <DateTime, List<TransactionModel>>{};
    for (final transaction in transactions.where(_isExpense)) {
      final local = transaction.createdAt.toLocal();
      final month = DateTime(local.year, local.month);
      (months[month] ??= []).add(transaction);
    }
    return months;
  }

  GroupExpenseFrame frameAt(int step) {
    final locations = <String, GroupExpenseLocation>{};
    final path = <LatLng>[];
    String? activeLocationId;
    for (var index = 0; index < step; index++) {
      final position = _positions[index];
      if (position == null) continue;

      final transaction = transactions[index];
      final id = '${position.latitude.toStringAsFixed(4)},'
          '${position.longitude.toStringAsFixed(4)}';
      // Reinsert so locations are ordered by their latest visit.
      final previous = locations.remove(id);
      final location = GroupExpenseLocation(
        id: id,
        position: previous?.position ?? position,
        count: (previous?.count ?? 0) + 1,
        amount: (previous?.amount ?? 0) + transaction.amount,
        transaction: transaction,
      );
      locations[id] = location;
      if (path.isEmpty || path.last != location.position) {
        path.add(location.position);
      }
      if (index == step - 1) activeLocationId = id;
    }
    return GroupExpenseFrame(
      total: _totals[step],
      transaction: step == 0 ? null : transactions[step - 1],
      locations: List.unmodifiable(locations.values),
      path: List.unmodifiable(path),
      activeLocation: locations[activeLocationId],
    );
  }

  static bool _isExpense(TransactionModel transaction) =>
      transaction.amount.isFinite &&
      transaction.amount > 0 &&
      !transaction.isGroupContribution &&
      transaction.category != 'Quỹ nhóm' &&
      transaction.category != 'Group Fund' &&
      (transaction.isGroupExpense ||
          (transaction.privacy == 'group' && transaction.type == 'expense'));

  static LatLng? _positionOf(TransactionModel transaction) {
    final lat = transaction.latitude;
    final lng = transaction.longitude;
    if (lat == null ||
        lng == null ||
        !lat.isFinite ||
        !lng.isFinite ||
        lat.abs() > 90 ||
        lng.abs() > 180) {
      return null;
    }
    return LatLng(lat, lng);
  }

  static double _distanceKm(LatLng a, LatLng b) {
    const radians = math.pi / 180;
    final lat = math.sin((b.latitude - a.latitude) * radians / 2);
    final lng = math.sin((b.longitude - a.longitude) * radians / 2);
    final haversine = lat * lat +
        math.cos(a.latitude * radians) *
            math.cos(b.latitude * radians) *
            lng *
            lng;
    return 12742 * math.asin(math.sqrt(haversine.clamp(0.0, 1.0)));
  }
}

class GroupExpenseArea {
  const GroupExpenseArea({
    required this.positions,
    required this.samplePlace,
    required this.count,
    required this.total,
  });

  final Set<LatLng> positions;
  final String samplePlace;
  final int count;
  final double total;
}

class _ExpenseAreaBuilder {
  _ExpenseAreaBuilder(this.anchor);

  final LatLng anchor;
  final positions = <LatLng>{};
  String samplePlace = '';
  int count = 0;
  double total = 0;

  void add(LatLng position, TransactionModel transaction) {
    positions.add(position);
    count++;
    total += transaction.amount;
    if (samplePlace.isEmpty) samplePlace = transaction.locationName.trim();
  }

  GroupExpenseArea build() => GroupExpenseArea(
        positions: Set.unmodifiable(positions),
        samplePlace: samplePlace,
        count: count,
        total: total,
      );
}

class GroupExpenseFrame {
  const GroupExpenseFrame({
    required this.total,
    required this.transaction,
    required this.locations,
    required this.path,
    required this.activeLocation,
  });

  final double total;
  final TransactionModel? transaction;
  final List<GroupExpenseLocation> locations;
  final List<LatLng> path;
  final GroupExpenseLocation? activeLocation;
}

class GroupExpenseLocation {
  const GroupExpenseLocation({
    required this.id,
    required this.position,
    required this.count,
    required this.amount,
    required this.transaction,
  });

  final String id;
  final LatLng position;
  final int count;
  final double amount;
  final TransactionModel transaction;
}
