import 'package:abe_app/core/theme/abe_theme.dart';
import 'package:abe_app/shared/widgets/glossit_splash_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('GlossitSplashScreen', () {
    testWidgets(
      'plays full choreography, reveals wordmark, and invokes onFinished once',
      (WidgetTester tester) async {
        var finishCount = 0;

        await tester.pumpWidget(
          MaterialApp(
            theme: AbeTheme.lightTheme,
            home: GlossitSplashScreen(
              onFinished: () => finishCount++,
            ),
          ),
        );

        expect(find.byKey(const Key('glossit_splash_screen')), findsOneWidget);
        expect(find.byKey(const Key('glossit_splash_canvas')), findsOneWidget);
        expect(find.text('Glossit'), findsOneWidget);
        expect(find.text('VERIFIED BEAUTY STUDIOS'), findsOneWidget);

        // At t = 0, wordmark is hidden and onFinished has not fired.
        final initialOpacity = tester.widget<Opacity>(find.byType(Opacity));
        expect(initialOpacity.opacity, equals(0.0));
        expect(finishCount, equals(0));

        // Mid-animation checkpoints: finger slide-in, brush sweep, brush exit.
        await tester.pump(const Duration(milliseconds: 400));
        expect(finishCount, equals(0));

        await tester.pump(const Duration(milliseconds: 1100));
        expect(finishCount, equals(0));

        await tester.pump(const Duration(milliseconds: 1200));
        expect(finishCount, equals(0));

        // Advance past the 3.55s duration and settle.
        await tester.pumpAndSettle();

        final completedOpacity = tester.widget<Opacity>(find.byType(Opacity));
        expect(completedOpacity.opacity, equals(1.0));
        expect(finishCount, equals(1));

        final customPaint = tester.widget<CustomPaint>(
          find.byKey(const Key('glossit_splash_canvas')),
        );
        final painter = customPaint.painter! as GlossitSplashPainter;
        expect(painter.progress, equals(1.0));
      },
    );

    testWidgets(
      'respects MediaQuery.disableAnimations by showing final frame and notifying post-frame',
      (WidgetTester tester) async {
        var finishCount = 0;

        await tester.pumpWidget(
          MediaQuery(
            data: const MediaQueryData(
              size: Size(390, 844),
              disableAnimations: true,
            ),
            child: MaterialApp(
              theme: AbeTheme.lightTheme,
              home: GlossitSplashScreen(
                onFinished: () => finishCount++,
              ),
            ),
          ),
        );

        // First frame already renders the completed state; post-frame callback
        // fires on the next microtask/frame pump.
        final customPaint = tester.widget<CustomPaint>(
          find.byKey(const Key('glossit_splash_canvas')),
        );
        final painter = customPaint.painter! as GlossitSplashPainter;
        expect(painter.progress, equals(1.0));

        final completedOpacity = tester.widget<Opacity>(find.byType(Opacity));
        expect(completedOpacity.opacity, equals(1.0));

        await tester.pump();
        expect(finishCount, equals(1));
      },
    );

    testWidgets(
      'supports custom brandName and duration and scales cleanly across viewports',
      (WidgetTester tester) async {
        var finished = false;

        await tester.binding.setSurfaceSize(const Size(306, 652));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await tester.pumpWidget(
          MaterialApp(
            theme: AbeTheme.lightTheme,
            home: GlossitSplashScreen(
              brandName: 'Glossit Studio',
              duration: const Duration(milliseconds: 1200),
              onFinished: () => finished = true,
            ),
          ),
        );

        expect(find.text('Glossit Studio'), findsOneWidget);
        await tester.pump(const Duration(milliseconds: 600));
        expect(finished, isFalse);

        // Resize to a wide tablet viewport mid-animation to confirm edge
        // anchoring and brush transforms scale without errors.
        await tester.binding.setSurfaceSize(const Size(1024, 768));
        await tester.pumpAndSettle();

        expect(finished, isTrue);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
