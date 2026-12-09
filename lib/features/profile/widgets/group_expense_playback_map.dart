import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show PathMetric;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_icon_registry.dart';
import '../../../core/extensions/localization_extension.dart';
import '../../../core/utils/budget_name_localizer.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../data/models/transaction_model.dart';
import '../models/group_expense_timeline.dart';

class GroupExpensePlaybackMap extends StatefulWidget {
  const GroupExpensePlaybackMap({
    super.key,
    required this.timeline,
    required this.frame,
    required this.transition,
    required this.animateStep,
    required this.animateSegment,
    required this.currency,
    required this.areaIndex,
    required this.cameraRequest,
  });

  final GroupExpenseTimeline timeline;
  final GroupExpenseFrame frame;
  final Animation<double> transition;
  final bool animateStep;
  final bool animateSegment;
  final String currency;
  final int? areaIndex;
  final int cameraRequest;

  @override
  State<GroupExpensePlaybackMap> createState() =>
      _GroupExpensePlaybackMapState();
}

class _GroupExpensePlaybackMapState extends State<GroupExpensePlaybackMap> {
  static const _mapsChannel = MethodChannel('com.duyvinh09.memeapp/maps');
  static const _lightMapStyle = '''
[
  {"featureType":"poi","elementType":"labels.icon","stylers":[{"visibility":"off"}]},
  {"featureType":"road","elementType":"geometry","stylers":[{"saturation":-25}]}
]
''';
  static const _darkMapStyle = '''
[
  {"elementType":"geometry","stylers":[{"color":"#181C27"}]},
  {"elementType":"labels.text.fill","stylers":[{"color":"#ADB5C7"}]},
  {"elementType":"labels.text.stroke","stylers":[{"color":"#181C27"}]},
  {"featureType":"road","elementType":"geometry","stylers":[{"color":"#384155"}]},
  {"featureType":"water","elementType":"geometry","stylers":[{"color":"#142C45"}]},
  {"featureType":"poi","elementType":"labels.icon","stylers":[{"visibility":"off"}]}
]
''';

  GoogleMapController? _controller;
  Map<LatLng, Offset> _offsets = const {};
  List<GroupExpenseLocation> _badges = const [];
  late final Future<bool> _mapAvailable = _checkMap();
  bool _projectionPending = false;
  bool _projecting = false;
  bool _fitPending = false;
  int _cameraVersion = 0;
  double _projectionScale = 1;

  Set<LatLng> get _focusPositions => _positionsFor(widget);

  Set<LatLng> _positionsFor(GroupExpensePlaybackMap map) {
    final index = map.areaIndex;
    return index == null
        ? map.timeline.allPositions
        : map.timeline.areas[index].positions;
  }

  Future<bool> _checkMap() async {
    if (kIsWeb || defaultTargetPlatform == TargetPlatform.iOS) return true;
    if (defaultTargetPlatform != TargetPlatform.android) return false;
    try {
      return await _mapsChannel.invokeMethod<bool>('isConfigured') == true;
    } on PlatformException catch (error) {
      debugPrint('Group expense map configuration unavailable: ${error.code}');
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _projectionScale =
        !kIsWeb && defaultTargetPlatform == TargetPlatform.android
            ? MediaQuery.devicePixelRatioOf(context)
            : 1;
  }

  @override
  void didUpdateWidget(covariant GroupExpensePlaybackMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.frame != widget.frame) {
      final active = widget.frame.activeLocation;
      _badges = [
        if (active != null) active,
        if (widget.animateStep)
          ..._badges.where((badge) => badge.id != active?.id).take(2),
      ];
    }
    if (widget.timeline.allPositions.isEmpty) {
      _controller = null;
      _offsets = const {};
    } else if (oldWidget.cameraRequest != widget.cameraRequest ||
        oldWidget.areaIndex != widget.areaIndex ||
        !setEquals(_positionsFor(oldWidget), _focusPositions)) {
      _scheduleFit();
    }
  }

  @override
  void dispose() {
    _controller = null;
    super.dispose();
  }

  void _onMapCreated(GoogleMapController controller) {
    _controller = controller;
    _scheduleFit();
  }

  void _scheduleFit() {
    if (_fitPending || _controller == null) return;
    _fitPending = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _fitPending = false;
      if (mounted) unawaited(_fitMap());
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  Future<void> _fitMap() async {
    final controller = _controller;
    final positions = _focusPositions;
    if (controller == null || positions.isEmpty) return;
    final cameraVersion = ++_cameraVersion;
    if (_offsets.isNotEmpty) setState(() => _offsets = const {});
    final start = positions.first;
    var south = start.latitude;
    var north = south;
    var west = start.longitude;
    var east = west;
    for (final position in positions) {
      south = math.min(south, position.latitude);
      north = math.max(north, position.latitude);
      west = math.min(west, position.longitude);
      east = math.max(east, position.longitude);
    }
    final closeTogether = north - south < .001 && east - west < .001;
    final camera = closeTogether
        ? CameraUpdate.newLatLngZoom(
            LatLng((south + north) / 2, (west + east) / 2), 16)
        : CameraUpdate.newLatLngBounds(
            LatLngBounds(
                southwest: LatLng(south, west), northeast: LatLng(north, east)),
            60,
          );
    try {
      await controller.moveCamera(camera);
    } on PlatformException catch (error) {
      debugPrint('Could not fit group expense map: ${error.code}');
    } on StateError catch (error) {
      if (mounted) debugPrint('Could not fit group expense map: $error');
    }
    if (mounted &&
        identical(controller, _controller) &&
        cameraVersion == _cameraVersion) {
      _requestProjection();
    }
  }

  void _requestProjection() {
    if (!mounted || _controller == null) return;
    _projectionPending = true;
    if (!_projecting) unawaited(_projectLocations());
  }

  Future<void> _projectLocations() async {
    _projecting = true;
    try {
      while (mounted && _projectionPending) {
        _projectionPending = false;
        final controller = _controller;
        if (controller == null) return;
        final positions = _focusPositions;
        final cameraVersion = _cameraVersion;
        final projected = await Future.wait(
          positions.map((position) async => MapEntry(
                position,
                await _project(controller, position),
              )),
        );
        if (!mounted || !identical(controller, _controller)) return;
        if (!identical(positions, _focusPositions) ||
            cameraVersion != _cameraVersion) {
          _projectionPending = true;
          continue;
        }
        final offsets = Map<LatLng, Offset>.fromEntries(projected);
        if (!mapEquals(_offsets, offsets)) setState(() => _offsets = offsets);
      }
    } on PlatformException catch (error) {
      debugPrint('Could not project group expense map: ${error.code}');
    } on StateError catch (error) {
      if (mounted) debugPrint('Could not project group expense map: $error');
    } finally {
      _projecting = false;
    }
  }

  Future<Offset> _project(
      GoogleMapController controller, LatLng position) async {
    final point = await controller.getScreenCoordinate(position);
    return Offset(point.x / _projectionScale, point.y / _projectionScale);
  }

  @override
  Widget build(BuildContext context) {
    final positions = widget.timeline.allPositions;
    if (positions.isEmpty) {
      return _MapMessage(
          icon: Icons.location_off_outlined,
          message: context.l10n.groupExpenseMapNoCoordinates);
    }
    return FutureBuilder<bool>(
      future: _mapAvailable,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.data != true) {
          return _MapMessage(
              icon: Icons.map_outlined,
              message: context.l10n.groupExpenseMapUnavailable);
        }
        return _buildMap(context, _focusPositions.first);
      },
    );
  }

  Widget _buildMap(BuildContext context, LatLng initialPosition) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final scene = _ExpenseMapScene(
      frame: widget.frame,
      offsets: _offsets,
      animateStep: widget.animateStep && !reduceMotion,
      animateSegment: widget.animateSegment && !reduceMotion,
    );
    return Stack(
      fit: StackFit.expand,
      children: [
        IgnorePointer(
          child: GoogleMap(
            initialCameraPosition:
                CameraPosition(target: initialPosition, zoom: 15),
            onMapCreated: _onMapCreated,
            onCameraIdle: _requestProjection,
            webGestureHandling: WebGestureHandling.none,
            webCameraControlEnabled: false,
            style: AppColors.isDark(context) ? _darkMapStyle : _lightMapStyle,
            scrollGesturesEnabled: false,
            zoomGesturesEnabled: false,
            zoomControlsEnabled: false,
            myLocationButtonEnabled: false,
            mapToolbarEnabled: false,
            compassEnabled: false,
            tiltGesturesEnabled: false,
            rotateGesturesEnabled: false,
          ),
        ),
        IgnorePointer(
          child: RepaintBoundary(
            child: CustomPaint(
              painter: _ExpenseMapPainter(scene, widget.transition),
            ),
          ),
        ),
        IgnorePointer(
          child: ExcludeSemantics(
            child: LayoutBuilder(
              builder: (context, constraints) => _buildBadges(
                context,
                constraints.biggest,
                reduceMotion: reduceMotion,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildBadges(BuildContext context, Size size,
      {required bool reduceMotion}) {
    final badgeStyle = Theme.of(context).textTheme.labelMedium!.copyWith(
          fontWeight: FontWeight.w800,
          color: AppColors.textPrimary(context),
        );
    final scaler = MediaQuery.textScalerOf(context);
    final bounds = Rect.fromLTRB(6, 6, size.width - 6, size.height - 24);
    final occupied = <Rect>[];
    final badges = <Widget>[];
    for (final location in _badges) {
      final point = _offsets[location.position];
      if (point == null || !(Offset.zero & size).contains(point)) continue;
      final amount = AppCurrencyFormatter.formatCompactFromVnd(
        amountVnd: location.amount,
        currency: widget.currency,
      );
      final text =
          location.count == 1 ? '−$amount' : '×${location.count} · −$amount';
      final painter = TextPainter(
        text: TextSpan(text: text, style: badgeStyle),
        textDirection: Directionality.of(context),
        textScaler: scaler,
        maxLines: 1,
      )..layout();
      final badgeSize = Size(
          painter.width.ceilToDouble() + 35, math.max(painter.height + 8, 25));
      painter.dispose();
      final rect = _placeBadge(point, badgeSize, bounds, occupied);
      if (rect == null) continue;
      occupied.add(rect.inflate(3));
      final style = _categoryStyle(location.transaction);
      badges.add(
        Positioned.fill(
          key: ValueKey((location.id, location.transaction.id)),
          child: TweenAnimationBuilder<Offset>(
            tween: Tween(end: rect.topLeft),
            duration: reduceMotion
                ? Duration.zero
                : const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            child: _ExpenseAmountBadge(
              label: text,
              textStyle: badgeStyle,
              icon: style.icon,
              color: style.color,
              reduceMotion: reduceMotion,
            ),
            builder: (context, offset, child) =>
                Transform.translate(offset: offset, child: child),
          ),
        ),
      );
    }
    return Stack(fit: StackFit.expand, children: badges.reversed.toList());
  }

  Rect? _placeBadge(Offset point, Size size, Rect bounds, List<Rect> occupied) {
    if (size.width > bounds.width || size.height > bounds.height) return null;
    final left = (point.dx - size.width / 2)
        .clamp(bounds.left, bounds.right - size.width)
        .toDouble();
    for (var row = 0; row < 3; row++) {
      final offset = 13 + row * (size.height + 6);
      for (final top in [point.dy - offset - size.height, point.dy + offset]) {
        final candidate = Offset(left, top) & size;
        if (candidate.top >= bounds.top &&
            candidate.bottom <= bounds.bottom &&
            !occupied.any(candidate.overlaps)) {
          return candidate;
        }
      }
    }
    return null;
  }
}

class _ExpenseAmountBadge extends StatelessWidget {
  const _ExpenseAmountBadge({
    required this.label,
    required this.textStyle,
    required this.icon,
    required this.color,
    required this.reduceMotion,
  });

  final String label;
  final TextStyle textStyle;
  final IconData icon;
  final Color color;
  final bool reduceMotion;

  @override
  Widget build(BuildContext context) {
    final badge = DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.card(context).withValues(alpha: .97),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: .55)),
        boxShadow: const [
          BoxShadow(color: Colors.black12, blurRadius: 4, offset: Offset(0, 2))
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 15, color: color),
            const SizedBox(width: 4),
            Text(label, style: textStyle, maxLines: 1),
          ],
        ),
      ),
    );
    return Align(
      alignment: Alignment.topLeft,
      child: reduceMotion
          ? badge
          : TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: 1),
              duration: const Duration(milliseconds: 1380),
              child: badge,
              builder: (context, progress, child) {
                // The badge rises for 180 ms, holds, then fades over the final 440 ms.
                final enter = Curves.easeOutCubic
                    .transform((progress / .13).clamp(0.0, 1.0));
                final exit = Curves.easeIn
                    .transform(((progress - .68) / .32).clamp(0.0, 1.0));
                return Opacity(
                  opacity: enter * (1 - exit),
                  child: Transform.translate(
                      offset: Offset(0, 6 * (1 - enter) - 4 * exit),
                      child: child),
                );
              },
            ),
    );
  }
}

class _MapMessage extends StatelessWidget {
  const _MapMessage({required this.icon, required this.message});

  final IconData icon;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: AppColors.primaryBlueDark),
            const SizedBox(height: 6),
            Text(message, textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}

class _ExpenseMapScene {
  _ExpenseMapScene({
    required GroupExpenseFrame frame,
    required Map<LatLng, Offset> offsets,
    required bool animateStep,
    required bool animateSegment,
  }) {
    final path = frame.path;
    final active = frame.activeLocation;
    for (var index = 1; index < path.length; index++) {
      final start = offsets[path[index - 1]];
      final end = offsets[path[index]];
      if (start == null || end == null || start == end) continue;
      final isNewSegment = animateSegment && index == path.length - 1;
      if (isNewSegment) {
        segment = _expenseCurve(start, end).computeMetrics().first;
      } else {
        trail.addPath(_expenseCurve(start, end), Offset.zero);
      }
    }
    for (final location in frame.locations) {
      final point = offsets[location.position];
      if (point == null) continue;
      final dot =
          (point: point, color: _categoryStyle(location.transaction).color);
      if (animateStep && location.id == active?.id) {
        selected = dot;
      } else {
        dots.add(dot);
      }
    }
  }

  final trail = Path();
  final dots = <({Offset point, Color color})>[];
  PathMetric? segment;
  ({Offset point, Color color})? selected;

  static Path _expenseCurve(Offset start, Offset end) {
    final delta = end - start;
    final normal = Offset(delta.dy, -delta.dx) / delta.distance;
    final bend = math.min(46.0, delta.distance * .24);
    final handle = start + delta * .5 + normal * bend;
    return Path()
      ..moveTo(start.dx, start.dy)
      ..quadraticBezierTo(handle.dx, handle.dy, end.dx, end.dy);
  }
}

class _ExpenseMapPainter extends CustomPainter {
  _ExpenseMapPainter(this.scene, this.timeline) : super(repaint: timeline);

  final _ExpenseMapScene scene;
  final Animation<double> timeline;

  @override
  void paint(Canvas canvas, Size size) {
    final t = timeline.value;
    final segment = scene.segment;
    final progress = Curves.easeInOutCubic.transform(t);
    final route = Path.from(scene.trail);
    if (segment != null && progress > 0) {
      route.addPath(
          segment.extractPath(0, segment.length * progress), Offset.zero);
    }
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(
        route,
        line
          ..strokeWidth = 7
          ..color = const Color(0x26ED5D42));
    canvas.drawPath(
        route,
        line
          ..strokeWidth = 4.3
          ..color = const Color(0xFFFFDFCA));
    canvas.drawPath(
        route,
        line
          ..strokeWidth = 2.2
          ..color = const Color(0xFFE35B44));

    final selected = scene.selected;
    if (selected != null && t < 1) {
      final fade = 1 - t;
      final radius = 10 + 23 * Curves.easeOutCubic.transform(t);
      canvas.drawCircle(selected.point, radius,
          Paint()..color = selected.color.withValues(alpha: .10 * fade));
      canvas.drawCircle(
          selected.point,
          radius,
          Paint()
            ..color = selected.color.withValues(alpha: .58 * fade)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.25);
      canvas.drawCircle(
          selected.point,
          radius * .73,
          Paint()
            ..color = selected.color.withValues(alpha: .36 * fade)
            ..style = PaintingStyle.stroke
            ..strokeWidth = .8);
    }
    for (final dot in scene.dots) {
      _drawDot(canvas, dot, 5);
    }
    if (selected != null) {
      final radius = t < .36
          ? 2 + 5 * Curves.easeOutCubic.transform(t / .36)
          : 5 + 2 * (1 - Curves.easeOutCubic.transform((t - .36) / .64));
      _drawDot(canvas, selected, radius);
    }
  }

  void _drawDot(
      Canvas canvas, ({Offset point, Color color}) dot, double radius) {
    final paint = Paint()..color = Colors.white;
    canvas.drawCircle(dot.point, radius + 1.4, paint);
    canvas.drawCircle(dot.point, radius, paint..color = dot.color);
  }

  @override
  bool shouldRepaint(covariant _ExpenseMapPainter oldDelegate) =>
      scene != oldDelegate.scene || timeline != oldDelegate.timeline;
}

({IconData icon, Color color}) _categoryStyle(TransactionModel transaction) {
  final (defaultIcon, defaultColor) =
      switch (transaction.category.trim().toLowerCase()) {
    'cà phê' || 'cafe' || 'coffee' => (
        Icons.local_cafe_rounded,
        const Color(0xFF9A5E3B)
      ),
    'ăn uống' || 'food' => (Icons.restaurant_rounded, const Color(0xFF2E9D57)),
    'mua sắm' || 'shopping' => (
        Icons.shopping_bag_rounded,
        const Color(0xFFE64B82)
      ),
    'đi lại' || 'di chuyển' || 'transport' => (
        Icons.directions_car_rounded,
        const Color(0xFF2F8CF5)
      ),
    'giải trí' || 'entertainment' => (
        Icons.theater_comedy_rounded,
        const Color(0xFFE68025)
      ),
    'học tập' || 'giáo dục' || 'education' => (
        Icons.school_rounded,
        const Color(0xFF8068E5)
      ),
    'quà tặng' || 'gift' => (
        Icons.card_giftcard_rounded,
        const Color(0xFFBE54AC)
      ),
    _ => (AppIconRegistry.defaultIcon, const Color(0xFF697D99)),
  };
  final iconCode = transaction.categoryIconCodePoint;
  final customIcon =
      iconCode == null ? null : AppIconRegistry.fromCodePoint(iconCode);
  final rawHex =
      transaction.categoryColorHex?.trim().replaceFirst('#', '') ?? '';
  final color = switch (rawHex.length) {
    6 => int.tryParse('FF$rawHex', radix: 16),
    8 => int.tryParse(rawHex, radix: 16),
    _ => null,
  };
  return (
    icon: customIcon == null || customIcon == AppIconRegistry.defaultIcon
        ? defaultIcon
        : customIcon,
    color: color == null ? defaultColor : Color(color).withValues(alpha: 1),
  );
}

String groupExpenseCategoryName(
        BuildContext context, TransactionModel transaction) =>
    transaction.category.trim().isEmpty
        ? context.l10n.other
        : BudgetNameLocalizer.display(context, transaction.category);
