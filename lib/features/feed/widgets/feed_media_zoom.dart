import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

typedef _MediaTransform = ({double scale, Offset offset, double angle});

const _backgroundReturnDuration = Duration(milliseconds: 160);

/// Hides the Feed and its navigation without unmounting either.
class FeedZoomBackground extends StatefulWidget {
  const FeedZoomBackground({super.key, required this.child});

  final Widget child;

  @override
  State<FeedZoomBackground> createState() => _FeedZoomBackgroundState();
}

class _FeedZoomBackgroundState extends State<FeedZoomBackground> {
  Object? _owner;
  Animation<double>? _returnFade;

  void hide(Object owner) => setState(() {
        _owner = owner;
        _returnFade = null;
      });

  void reveal(Object owner, Animation<double> fade) {
    if (mounted && identical(_owner, owner)) {
      setState(() => _returnFade = fade);
    }
  }

  void restore(Object owner) {
    if (mounted && identical(_owner, owner)) {
      setState(() {
        _owner = null;
        _returnFade = null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final blocked = _owner != null;
    final fade = _returnFade ??
        (blocked
            ? const AlwaysStoppedAnimation(1.0)
            : const AlwaysStoppedAnimation(0.0));
    return _FeedZoomBackgroundScope(
      state: this,
      child: ColoredBox(
        color: Theme.of(context).scaffoldBackgroundColor,
        child: IgnorePointer(
          ignoring: blocked,
          child: ExcludeSemantics(
            excluding: blocked,
            child: AnimatedBuilder(
              animation: fade,
              builder: (context, child) => Opacity(
                opacity: 1 - Curves.easeOut.transform(fade.value),
                child: child,
              ),
              child: widget.child,
            ),
          ),
        ),
      ),
    );
  }
}

class _FeedZoomBackgroundScope extends InheritedWidget {
  const _FeedZoomBackgroundScope({required this.state, required super.child});

  final _FeedZoomBackgroundState state;

  @override
  bool updateShouldNotify(_FeedZoomBackgroundScope oldWidget) =>
      state != oldWidget.state;
}

/// Lifts the existing media subtree above the Feed during the gesture.
class FeedMediaZoom extends StatefulWidget {
  const FeedMediaZoom({
    super.key,
    required this.child,
    this.enabled = true,
    this.borderRadius = BorderRadius.zero,
  });

  final Widget child;
  final bool enabled;
  final BorderRadius borderRadius;

  @override
  State<FeedMediaZoom> createState() => _FeedMediaZoomState();
}

class _FeedMediaZoomState extends State<FeedMediaZoom>
    with TickerProviderStateMixin {
  static const _rest = (scale: 1.0, offset: Offset.zero, angle: 0.0);
  final _portal = OverlayPortalController();
  final _mediaKey = GlobalKey();
  final _transform = ValueNotifier<_MediaTransform>(_rest);
  late final AnimationController _returnController;
  late final AnimationController _backdrop;
  _MediaTransform _returnFrom = _rest;
  Rect _origin = Rect.zero;
  Size _viewport = Size.zero;
  Offset _anchor = Offset.zero;
  _FeedZoomBackgroundState? _background;

  @override
  void initState() {
    super.initState();
    _backdrop = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 110),
    )..addStatusListener((status) {
        if (status == AnimationStatus.dismissed && _portal.isShowing) {
          _restore();
        }
      });
    _returnController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
    )
      ..addListener(() {
        final progress = Curves.easeOutCubic.transform(_returnController.value);
        _transform.value = (
          scale: 1 + (_returnFrom.scale - 1) * (1 - progress),
          offset: _returnFrom.offset * (1 - progress),
          angle: _returnFrom.angle * (1 - progress),
        );
      })
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed) {
          // Keep the same media visible above the Feed until its opacity is
          // restored. Returning it to the card sooner makes it fade twice.
          _background?.reveal(this, _backdrop);
          _backdrop.animateBack(0, duration: _backgroundReturnDuration);
        }
      });
  }

  void _start(Offset focal) {
    final photoBox = context.findRenderObject()! as RenderBox;
    final overlay = Overlay.of(context, rootOverlay: true);
    final overlayBox = overlay.context.findRenderObject()! as RenderBox;
    _origin = photoBox.localToGlobal(Offset.zero, ancestor: overlayBox) &
        photoBox.size;
    _viewport = overlayBox.size;
    _anchor = focal - _origin.size.center(Offset.zero);
    _portal.show();
    _background = context
        .getInheritedWidgetOfExactType<_FeedZoomBackgroundScope>()
        ?.state;
    _background?.hide(this);
    if (MediaQuery.disableAnimationsOf(context)) {
      _backdrop.value = 1;
    } else {
      _backdrop.forward();
    }
    setState(() {});
  }

  void _update(Offset focal, double factor, double angle) {
    final scale = factor.clamp(0.6, 3.0);
    final cos = math.cos(angle);
    final sin = math.sin(angle);
    final rotatedAnchor = Offset(
      _anchor.dx * cos - _anchor.dy * sin,
      _anchor.dx * sin + _anchor.dy * cos,
    );
    final center = _origin.topLeft + focal - rotatedAnchor * scale;
    // Keep the photo's center within reach, even when panning a small photo.
    final inset = math.min(_origin.shortestSide * scale / 4, 40.0);
    _transform.value = (
      scale: scale,
      offset: Offset(
            center.dx.clamp(inset, _viewport.width - inset),
            center.dy.clamp(inset, _viewport.height - inset),
          ) -
          _origin.center,
      angle: angle,
    );
  }

  void _end() {
    if (!_portal.isShowing) return;
    final current = _transform.value;
    if (MediaQuery.disableAnimationsOf(context)) {
      _restore();
      return;
    }
    _returnFrom = (
      scale: current.scale,
      offset: current.offset,
      angle: _principalAngle(current.angle),
    );
    _returnController.forward(from: 0);
  }

  void _restore() {
    _portal.hide();
    _backdrop.reset();
    _transform.value = _rest;
    _background?.restore(this);
    _background = null;
    setState(() {});
  }

  @override
  void didUpdateWidget(covariant FeedMediaZoom oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.enabled || !_portal.isShowing) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !widget.enabled && _portal.isShowing) {
        _returnController.stop();
        _restore();
      }
    });
  }

  // The global key keeps the image or video player mounted when it moves
  // between the card and the overlay, including its native video texture.
  Widget _media() => RepaintBoundary(key: _mediaKey, child: widget.child);

  Widget _buildOverlay(BuildContext context) {
    final background = Theme.of(context).scaffoldBackgroundColor;
    return BlockSemantics(
      child: AbsorbPointer(
        child: ExcludeSemantics(
          child: Stack(
            fit: StackFit.expand,
            children: [
              AnimatedBuilder(
                animation: _backdrop,
                builder: (context, _) {
                  final t = Curves.easeOut.transform(_backdrop.value);
                  if (t == 0) return const SizedBox.expand();
                  return ClipRect(
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 12 * t, sigmaY: 12 * t),
                      child: ColoredBox(
                        color: background.withValues(alpha: 0.32 * t),
                      ),
                    ),
                  );
                },
              ),
              // Position the media in the overlay's coordinate space, using
              // the original card bounds as the animation's resting point.
              ValueListenableBuilder(
                valueListenable: _transform,
                child: _media(),
                builder: (context, transform, media) => Positioned.fromRect(
                  rect: _origin.shift(transform.offset),
                  child: Transform.rotate(
                    angle: transform.angle,
                    child: Transform.scale(
                      scale: transform.scale,
                      child: ClipRRect(
                        borderRadius: widget.borderRadius,
                        child: media,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    final background = _background;
    if (background != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        background.restore(this);
      });
    }
    _returnController.dispose();
    _backdrop.dispose();
    _transform.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return OverlayPortal(
      controller: _portal,
      overlayLocation: OverlayChildLocation.rootOverlay,
      overlayChildBuilder: _buildOverlay,
      child: RawGestureDetector(
        behavior: HitTestBehavior.opaque,
        gestures: {
          if (widget.enabled)
            _PhotoPinchRecognizer:
                GestureRecognizerFactoryWithHandlers<_PhotoPinchRecognizer>(
              _PhotoPinchRecognizer.new,
              (recognizer) => recognizer
                ..onStart = _start
                ..onUpdate = _update
                ..onEnd = _end,
            ),
        },
        child: _portal.isShowing ? const SizedBox.expand() : _media(),
      ),
    );
  }
}

double _principalAngle(double angle) =>
    math.atan2(math.sin(angle), math.cos(angle));

class _PhotoPinchRecognizer extends OneSequenceGestureRecognizer {
  _PhotoPinchRecognizer() : super(supportedDevices: {PointerDeviceKind.touch});

  late ValueChanged<Offset> onStart;
  late void Function(Offset, double, double) onUpdate;
  late VoidCallback onEnd;
  final _positions = <int, Offset>{};
  double _startSpan = 0;
  Offset _startFocal = Offset.zero;
  double _previousDirection = 0;
  double _rotation = 0;
  bool _pinching = false;
  bool _ended = false;

  @override
  String get debugDescription => 'feed photo pinch';

  @override
  bool isPointerAllowed(PointerDownEvent event) =>
      !_ended && _positions.length < 2 && super.isPointerAllowed(event);

  @override
  void handleNonAllowedPointer(PointerDownEvent event) {}

  @override
  void addAllowedPointer(PointerDownEvent event) {
    super.addAllowedPointer(event);
    _positions[event.pointer] = event.localPosition;
    if (_positions.length == 2) {
      final axis = _positions.values.last - _positions.values.first;
      _startSpan = axis.distance;
      _previousDirection = axis.direction;
      _rotation = 0;
      _startFocal = (_positions.values.first + _positions.values.last) / 2;
    }
  }

  @override
  void handleEvent(PointerEvent event) {
    if (event is PointerUpEvent || event is PointerCancelEvent) {
      _finishPointer(event.pointer);
      return;
    }
    if (event is! PointerMoveEvent || _ended) return;
    _positions[event.pointer] = event.localPosition;
    if (_positions.length != 2) return;

    final first = _positions.values.first;
    final last = _positions.values.last;
    final focal = (first + last) / 2;
    final axis = last - first;
    final span = axis.distance;
    if (span >= 1) {
      _rotation += _principalAngle(axis.direction - _previousDirection);
      _previousDirection = axis.direction;
    }
    if (!_pinching) {
      final spread = (span - _startSpan).abs();
      final twist = _rotation.abs() * _startSpan / 2;
      final zoomMotion = math.max(spread, twist);
      if (zoomMotion < 6 || zoomMotion < (focal - _startFocal).distance) return;
      resolve(GestureDisposition.accepted);
      _pinching = true;
      onStart(_startFocal);
    }
    onUpdate(focal, span / _startSpan.clamp(1.0, double.infinity), _rotation);
  }

  @override
  void rejectGesture(int pointer) => _finishPointer(pointer);

  void _finishPointer(int pointer) {
    if (_positions.remove(pointer) == null) return;
    if (_pinching) {
      _pinching = false;
      _ended = true;
      onEnd();
    }
    resolvePointer(pointer, GestureDisposition.rejected);
    stopTrackingPointer(pointer);
  }

  @override
  void didStopTrackingLastPointer(int pointer) {
    _ended = false;
  }
}
