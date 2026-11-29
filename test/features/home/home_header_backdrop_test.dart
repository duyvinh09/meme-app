import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meme_app/features/home/widgets/home_header_backdrop.dart';

void main() {
  testWidgets('Header tint follows scroll distance in both directions',
      (tester) async {
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    await tester.pumpWidget(Directionality(
      textDirection: TextDirection.ltr,
      child: Stack(children: [
        ListView(controller: scroll, children: const [SizedBox(height: 1600)]),
        HomeHeaderBackdrop(
            scroll: scroll,
            background: Colors.white,
            child: const Text('MeMe')),
      ]),
    ));
    Future<double> tintAt(double offset) async {
      scroll.jumpTo(offset);
      await tester.pump();
      final filter = find.byType(BackdropFilter);
      expect(tester.widget<BackdropFilter>(filter).enabled, offset > 0);
      return tester
          .widget<ColoredBox>(
              find.descendant(of: filter, matching: find.byType(ColoredBox)))
          .color
          .a;
    }

    expect(await tintAt(0), 0);
    expect(await tintAt(3), inExclusiveRange(0, 0.02));
    final midpoint = await tintAt(36);
    expect(midpoint, closeTo(0.36, 0.01));
    expect(await tintAt(72), closeTo(0.72, 0.001));
    expect(await tintAt(100), closeTo(0.72, 0.001));
    expect(await tintAt(36), midpoint);
    expect(await tintAt(50), greaterThan(midpoint));
    expect(await tintAt(0), 0);
  });
}
