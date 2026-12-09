import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:abe_app/core/services/firebase_backend_service.dart';
import 'package:abe_app/core/services/push_notification_service.dart';
import 'package:abe_app/core/theme/abe_theme.dart';
import 'package:abe_app/features/profile/presentation/screens/account_profile_screen.dart';

void main() {
  group('Push Notifications & FCM Token Sync (Milestone B2)', () {
    test('buildFcmTokenUpdatePayload outputs rules-compliant fields and caps token length', () {
      final payload = FirebaseBackendService.buildFcmTokenUpdatePayload(
        fcmToken: '  fcm_token_abc_123  ',
        bookingRemindersEnabled: true,
      );
      expect(payload, <String, dynamic>{
        'fcmToken': 'fcm_token_abc_123',
        'bookingRemindersEnabled': true,
      });

      final oversized = FirebaseBackendService.buildFcmTokenUpdatePayload(
        fcmToken: 'x' * 600,
      );
      expect((oversized['fcmToken'] as String).length, 512);
      expect(oversized.containsKey('bookingRemindersEnabled'), isFalse);
    });

    test('PushNotificationService safely no-ops when Firebase is not initialised', () async {
      final token = await PushNotificationService.instance.syncTokenForUser(
        uid: 'uid_test_01',
        bookingRemindersEnabled: true,
      );
      expect(token, isNull);
    });

    testWidgets('AccountProfileScreen Booking Reminders toggle fires callback',
        (tester) async {
      bool? latestValue;
      await tester.pumpWidget(
        MaterialApp(
          theme: AbeTheme.lightTheme,
          home: AccountProfileScreen(
            userFullName: 'Aqeelah',
            userEmail: 'aqeelah@abe.co.za',
            activeCityFilter: 'CPT',
            activeRole: AbeAppRole.client,
            previewMode: false,
            onCityChanged: (_) {},
            onRoleSelected: (_) {},
            onOpenAuth: () {},
            initialBookingRemindersEnabled: true,
            onBookingRemindersChanged: (val) => latestValue = val,
          ),
        ),
      );

      final toggle = find.byKey(const Key('profile_notifications_switch'));
      await tester.ensureVisible(toggle);
      await tester.pumpAndSettle();
      await tester.tap(toggle);
      await tester.pumpAndSettle();

      expect(latestValue, isFalse);
    });
  });
}
