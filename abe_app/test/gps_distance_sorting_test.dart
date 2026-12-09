import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:abe_app/core/services/device_location_service.dart';
import 'package:abe_app/core/theme/abe_theme.dart';
import 'package:abe_app/features/portfolio/presentation/screens/discovery_feed_screen.dart';

void main() {
  group('Live GPS Distance Sorting & City Auto-Detection (Milestone B1)', () {
    test('detectLaunchCity identifies CPT and JHB accurately', () {
      const seaPoint = DeviceCoordinates(latitude: -33.9180, longitude: 18.3880);
      const sandton = DeviceCoordinates(latitude: -26.1076, longitude: 28.0567);

      expect(DeviceLocationService.detectLaunchCity(seaPoint), 'CPT');
      expect(DeviceLocationService.detectLaunchCity(sandton), 'JHB');

      final cptToJhbKm = DeviceLocationService.haversineKm(
        seaPoint.latitude,
        seaPoint.longitude,
        sandton.latitude,
        sandton.longitude,
      );
      expect(cptToJhbKm, greaterThan(1200));
      expect(cptToJhbKm, lessThan(1350));
    });

    testWidgets('DiscoveryFeedScreen auto-detects JHB when GPS returns Sandton',
        (tester) async {
      String? autoDetectedCity;
      await tester.pumpWidget(
        MaterialApp(
          theme: AbeTheme.lightTheme,
          home: DiscoveryFeedScreen(
            initialCityFilter: 'CPT',
            locationResolver: () async => const DeviceCoordinates(
              latitude: -26.1076,
              longitude: 28.0567,
            ),
            onCityAutoDetected: (city) => autoDetectedCity = city,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(autoDetectedCity, 'JHB');
      expect(find.textContaining('Near your location in Johannesburg'),
          findsOneWidget);
      // Closest artist to Sandton (-26.1076, 28.0567) is Thando Mokoena (~0 km).
      expect(find.text('Thando Mokoena'), findsOneWidget);
    });

    testWidgets('DiscoveryFeedScreen falls back to Preferred City when GPS is denied',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AbeTheme.lightTheme,
          home: DiscoveryFeedScreen(
            initialCityFilter: 'CPT',
            locationResolver: () async => null,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('Showing artists closest to you in Cape Town'),
          findsOneWidget);
      expect(find.text('Nadia Jacobs'), findsOneWidget);
    });
  });
}
