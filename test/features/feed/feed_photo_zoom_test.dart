import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meme_app/features/feed/widgets/feed_media_zoom.dart';
import 'package:video_player/video_player.dart';
// ignore: depend_on_referenced_packages
import 'package:video_player_platform_interface/video_player_platform_interface.dart';

void main() {
  const photo = Key('photo');

  Future<void> mount(WidgetTester tester, PageController controller,
      {VoidCallback? onTap,
      ThemeData? theme,
      Widget media = const ColoredBox(key: photo, color: Colors.blue)}) async {
    await tester.pumpWidget(MaterialApp(
      theme: theme,
      themeAnimationDuration: Duration.zero,
      home: FeedZoomBackground(
          child: Scaffold(
        body: PageView(
          controller: controller,
          scrollDirection: Axis.vertical,
          children: [
            Center(
              child: GestureDetector(
                onTap: onTap,
                child: SizedBox.square(
                  dimension: 260,
                  child: FeedMediaZoom(
                    child: media,
                  ),
                ),
              ),
            ),
            const Center(child: Text('Next post')),
          ],
        ),
      )),
    ));
  }

  testWidgets('Media stays opaque until the Feed fade finishes',
      (tester) async {
    final pages = PageController();
    addTearDown(pages.dispose);
    var taps = 0;
    await mount(tester, pages, onTap: () => taps++);
    final media = find.byKey(photo);
    final original = tester.getRect(media);
    final element = tester.element(media);
    final center = original.center;
    final first = await tester.startGesture(center - const Offset(35, 0));
    final second = await tester.startGesture(center + const Offset(35, 0));
    await first.moveBy(const Offset(-30, 0));
    await tester.pump();
    final chrome = find.ancestor(
      of: find.byType(PageView),
      matching: find.byType(Opacity),
    );
    expect(tester.widget<Opacity>(chrome).opacity, 0);
    expect(media, findsOneWidget);
    await tester.tapAt(center);
    expect(taps, 0);

    await first.up();
    await second.up();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.widget<Opacity>(chrome).opacity, 0);
    await tester.pump(const Duration(milliseconds: 125));
    await tester.pump(const Duration(milliseconds: 80));
    expect(tester.widget<Opacity>(chrome).opacity, inExclusiveRange(0, 1));
    expect(tester.getRect(media), original);
    expect(tester.element(media), same(element));
    final overlay = find.ancestor(
      of: find.byType(BackdropFilter),
      matching: find.byType(AbsorbPointer),
    );
    expect(find.descendant(of: overlay, matching: media), findsOneWidget);
    await tester.tapAt(center);
    expect(taps, 0);

    await tester.pumpAndSettle();
    expect(tester.widget<Opacity>(chrome).opacity, 1);
    expect(find.byType(BackdropFilter), findsNothing);
    expect(tester.element(media), same(element));
    await tester.tapAt(center);
    expect(taps, 1);
  });

  testWidgets('Zoom backdrop uses a translucent tint from the current theme',
      (tester) async {
    for (final color in [Colors.white, const Color(0xFF101521)]) {
      final pages = PageController();
      addTearDown(pages.dispose);
      await mount(
        tester,
        pages,
        theme: ThemeData(
          brightness:
              color == Colors.white ? Brightness.light : Brightness.dark,
          scaffoldBackgroundColor: color,
        ),
      );
      final center = tester.getCenter(find.byKey(photo));
      final first = await tester.startGesture(center - const Offset(35, 0));
      final second = await tester.startGesture(center + const Offset(35, 0));
      await first.moveBy(const Offset(-30, 0));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 120));

      final blur = tester.widget<BackdropFilter>(find.byType(BackdropFilter));
      expect(
        (blur.child as ColoredBox).color,
        color.withValues(alpha: 0.32),
      );
      await second.up();
      await first.up();
      await tester.pumpAndSettle();
      expect(find.byType(BackdropFilter), findsNothing);
    }
  });

  testWidgets(
      'Video keeps playing on the same player through overlay and return',
      (tester) async {
    final previousPlatform = VideoPlayerPlatform.instance;
    final platform = _TestVideoPlatform();
    VideoPlayerPlatform.instance = platform;
    addTearDown(() => VideoPlayerPlatform.instance = previousPlatform);
    final player = VideoPlayerController.networkUrl(
      Uri.parse('https://example.test/feed.mp4'),
    );
    await tester.runAsync(player.initialize);
    await player.play();
    final initialPauses = platform.pauses;
    final pages = PageController();
    addTearDown(pages.dispose);
    await mount(tester, pages, media: VideoPlayer(player, key: photo));
    final element = tester.element(find.byType(VideoPlayer));
    final center = tester.getCenter(find.byType(VideoPlayer));
    final first = await tester.startGesture(center - const Offset(35, 0));
    final second = await tester.startGesture(center + const Offset(35, 0));
    await first.moveBy(const Offset(-30, 0));
    await second.moveBy(const Offset(20, 20));
    await tester.pump();
    platform.position = const Duration(seconds: 3);
    await tester.pump(const Duration(milliseconds: 150));
    expect(find.byType(BackdropFilter), findsOneWidget);
    expect(tester.element(find.byType(VideoPlayer)), same(element));
    expect(player.value.position, const Duration(seconds: 3));
    expect(player.value.isPlaying, isTrue);

    await first.up();
    await second.up();
    platform.position = const Duration(seconds: 4);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.byType(BackdropFilter), findsOneWidget);
    expect(tester.element(find.byType(VideoPlayer)), same(element));
    await tester.pumpAndSettle();
    expect(find.byType(BackdropFilter), findsNothing);
    expect(tester.element(find.byType(VideoPlayer)), same(element));
    expect(player.value.position, const Duration(seconds: 4));
    expect(player.value.isPlaying, isTrue);
    expect(platform.creations, 1);
    expect(platform.pauses, initialPauses);
    expect(platform.disposals, 0);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.runAsync(player.dispose);
  });

  double scale(WidgetTester tester) {
    final transform = find.ancestor(
      of: find.byKey(photo),
      matching: find.byType(Transform),
    );
    if (transform.evaluate().isEmpty) return 1;
    return tester.widget<Transform>(transform.first).transform.storage[0];
  }

  testWidgets('Two fingers scale both ways and return on release or cancel',
      (tester) async {
    final controller = PageController();
    addTearDown(controller.dispose);
    await mount(tester, controller);
    final center = tester.getCenter(find.byKey(photo));
    final photoWidth = tester.getSize(find.byKey(photo)).width;

    for (final cancel in [false, true]) {
      final first = await tester.startGesture(center - const Offset(30, 0));
      final second = await tester.startGesture(center + const Offset(30, 0));
      expect(scale(tester), 1);
      await first.moveBy(const Offset(-100, 0));
      await second.moveBy(const Offset(100, 0));
      await tester.pump();
      expect(scale(tester), 3);
      expect(tester.getRect(find.byKey(photo)).width, photoWidth * 3);
      expect(controller.offset, 0);

      await first.moveBy(const Offset(80, 0));
      await second.moveBy(const Offset(-80, 0));
      await tester.pump();
      expect(scale(tester), closeTo(100 / 60, 0.01));
      if (cancel) {
        await second.cancel();
      } else {
        await second.up();
      }
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 80));
      expect(scale(tester), inExclusiveRange(1, 100 / 60));
      await tester.pumpAndSettle();
      expect(scale(tester), 1);
      await first.up();
    }
  });

  testWidgets('The overlay moves and rotates, then returns the same photo',
      (tester) async {
    final controller = PageController();
    addTearDown(controller.dispose);
    var taps = 0;
    await mount(tester, controller, onTap: () => taps++);
    final original = tester.getRect(find.byKey(photo));
    final photoElement = tester.element(find.byKey(photo));
    final center = original.center;
    final first = await tester.startGesture(center - const Offset(40, 0));
    final second = await tester.startGesture(center + const Offset(40, 0));

    await first.moveTo(center + const Offset(0, -40));
    await second.moveTo(center + const Offset(0, 40));
    await tester.pump();
    final transforms = find
        .ancestor(of: find.byKey(photo), matching: find.byType(Transform))
        .evaluate()
        .map((element) => (element.widget as Transform).transform)
        .toList();
    expect(transforms[1].storage[1], closeTo(math.sin(math.pi / 2), 0.01));
    expect(photoElement, same(tester.element(find.byKey(photo))));
    await tester.tapAt(center);
    expect(taps, 0);

    const shift = Offset(55, 45);
    await first.moveTo(center + shift + const Offset(0, -10));
    await second.moveTo(center + shift + const Offset(0, 10));
    await tester.pump();
    expect(scale(tester), 0.6);
    expect(tester.getCenter(find.byKey(photo)), center + shift);
    expect(controller.offset, 0);

    await first.cancel();
    await tester.pumpAndSettle();
    expect(tester.getRect(find.byKey(photo)), original);
    expect(photoElement, same(tester.element(find.byKey(photo))));
    await second.up();
  });

  testWidgets('A started vertical scroll wins over a late second finger',
      (tester) async {
    final controller = PageController();
    addTearDown(controller.dispose);
    await mount(tester, controller);
    final center = tester.getCenter(find.byKey(photo));
    final first = await tester.startGesture(center);
    await first.moveBy(const Offset(0, -35));
    await first.moveBy(const Offset(0, -60));
    await tester.pump();
    expect(controller.offset, greaterThan(0));

    final second = await tester.startGesture(center + const Offset(40, -55));
    await second.moveBy(const Offset(40, 0));
    await tester.pump();
    expect(scale(tester), 1);
    await second.up();
    await first.up();
    await tester.pumpAndSettle();
  });

  testWidgets('A touch outside the photo cannot join a pinch', (tester) async {
    final controller = PageController();
    addTearDown(controller.dispose);
    await mount(tester, controller);
    final center = tester.getCenter(find.byKey(photo));
    final first = await tester.startGesture(center);
    final second = await tester.startGesture(center + const Offset(160, 0));
    await second.moveBy(const Offset(50, 0));
    await first.moveBy(const Offset(-25, 0));
    await tester.pump();
    expect(scale(tester), 1);
    await second.up();
    await first.up();
  });

  testWidgets('A tap still reaches the post and holding one finger never zooms',
      (tester) async {
    final controller = PageController();
    addTearDown(controller.dispose);
    var taps = 0;
    await mount(tester, controller, onTap: () => taps++);
    await tester.tap(find.byKey(photo));
    expect(taps, 1);
    final pointer =
        await tester.startGesture(tester.getCenter(find.byKey(photo)));
    await tester.pump(const Duration(seconds: 1));
    expect(scale(tester), 1);
    await pointer.up();
  });
}

class _TestVideoPlatform extends VideoPlayerPlatform {
  int creations = 0;
  int pauses = 0;
  int disposals = 0;
  Duration position = Duration.zero;

  @override
  Future<void> init() async {}

  @override
  Future<int> createWithOptions(VideoCreationOptions options) async =>
      ++creations;

  @override
  Stream<VideoEvent> videoEventsFor(int playerId) => Stream.value(
        VideoEvent(
          eventType: VideoEventType.initialized,
          duration: const Duration(seconds: 10),
          size: const Size(400, 400),
        ),
      );

  @override
  Widget buildViewWithOptions(VideoViewOptions options) =>
      const ColoredBox(color: Colors.blue);

  @override
  Future<void> play(int playerId) async {}

  @override
  Future<void> pause(int playerId) async {
    pauses++;
  }

  @override
  Future<void> dispose(int playerId) async {
    disposals++;
  }

  @override
  Future<void> setLooping(int playerId, bool looping) async {}

  @override
  Future<void> setVolume(int playerId, double volume) async {}

  @override
  Future<void> setPlaybackSpeed(int playerId, double speed) async {}

  @override
  Future<Duration> getPosition(int playerId) async => position;
}
