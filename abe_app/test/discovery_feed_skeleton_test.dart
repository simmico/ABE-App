import 'package:abe_app/core/config/brand_config.dart';
import 'package:abe_app/core/theme/abe_theme.dart';
import 'package:abe_app/features/booking/domain/models/booking_modifier.dart';
import 'package:abe_app/features/portfolio/presentation/screens/discovery_feed_screen.dart';
import 'package:abe_app/features/portfolio/presentation/widgets/discovery_feed_skeleton.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('DiscoveryFeedSkeleton & EmptyState Widget Tests', () {
    testWidgets(
      'DiscoveryFeedSkeletonCard and DiscoveryFeedSkeletonGrid render cleanly with Warm Luxury tokens',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: AbeTheme.lightTheme,
            home: const Scaffold(
              backgroundColor: BrandConfig.bgCream,
              body: SingleChildScrollView(
                child: DiscoveryFeedSkeletonGrid(
                  itemCount: 2,
                  crossAxisCount: 2,
                ),
              ),
            ),
          ),
        );

        expect(
          find.byKey(const Key('discovery_feed_skeleton_grid')),
          findsOneWidget,
        );
        expect(find.byType(DiscoveryFeedSkeletonCard), findsNWidgets(2));

        await tester.pumpAndSettle();
        expect(find.byType(DiscoveryFeedSkeletonCard), findsNWidgets(2));
      },
    );

    testWidgets(
      'DiscoveryEmptyStateIllustration renders default copy and invokes reset callback',
      (WidgetTester tester) async {
        bool resetTapped = false;

        await tester.pumpWidget(
          MaterialApp(
            theme: AbeTheme.lightTheme,
            home: Scaffold(
              backgroundColor: BrandConfig.bgCream,
              body: DiscoveryEmptyStateIllustration(
                onResetFilters: () {
                  resetTapped = true;
                },
              ),
            ),
          ),
        );

        expect(
          find.byKey(const Key('discovery_empty_state_illustration')),
          findsOneWidget,
        );
        expect(find.text('No matching nail looks found'), findsOneWidget);
        expect(
          find.text('Verified studio & partner salon bookings only'),
          findsOneWidget,
        );
        expect(find.text('CPT • JHB'), findsOneWidget);

        await tester.tap(
          find.byKey(const Key('discovery_empty_state_reset_button')),
        );
        await tester.pump();

        expect(resetTapped, isTrue);
      },
    );

    testWidgets(
      'DiscoveryFeedScreen(isLoading: true) renders DiscoveryFeedSkeletonGrid cleanly at mobile viewport',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(
          MaterialApp(
            theme: AbeTheme.lightTheme,
            home: DiscoveryFeedScreen(
              initialCityFilter: 'CPT',
              isLoading: true,
              locationResolver: () async => null,
            ),
          ),
        );

        expect(
          find.byKey(const Key('discovery_feed_skeleton_grid')),
          findsOneWidget,
        );
        expect(find.byType(DiscoveryFeedSkeletonCard), findsNWidgets(4));
        expect(find.byKey(const Key('artist_card_tech_cpt_01')), findsNothing);

        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('discovery_feed_skeleton_grid')),
          findsOneWidget,
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: AbeTheme.lightTheme,
            home: DiscoveryFeedScreen(
              initialCityFilter: 'CPT',
              isLoading: false,
              locationResolver: () async => null,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('discovery_feed_skeleton_grid')),
          findsNothing,
        );
        expect(find.byKey(const Key('artist_card_tech_cpt_01')), findsOneWidget);
      },
    );

    test(
      'DiscoveryFeedScreen.buildDefaultSeedCatalog aligns modifiers with BookingModifier.standardPresets and uses glossit.co.za URLs',
      () {
        final catalog = DiscoveryFeedScreen.buildDefaultSeedCatalog();
        final presets = BookingModifier.standardPresets();

        expect(catalog, isNotEmpty);
        for (final item in catalog) {
          expect(item.photoUrl, startsWith('https://assets.glossit.co.za/'));
          expect(item.photoUrl.contains('abe.co.za'), isFalse);
          expect(item.allowedModifiers.length, presets.length);
          for (var i = 0; i < presets.length; i++) {
            expect(item.allowedModifiers[i].id, presets[i].id);
            expect(item.allowedModifiers[i].name, presets[i].name);
            expect(
              item.allowedModifiers[i].additionalPriceZar,
              presets[i].priceZar,
            );
            expect(
              item.allowedModifiers[i].additionalDurationMinutes,
              presets[i].durationMinutes,
            );
          }
        }
      },
    );
  });
}
