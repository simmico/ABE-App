import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart';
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

    test('PushNotificationService registers getToken(), syncs onTokenRefresh, and clears on sign-out', () async {
      final refreshController = StreamController<String>.broadcast();
      final foregroundController = StreamController<RemoteMessage>.broadcast();
      final savedWrites = <Map<String, dynamic>>[];
      final notices = <ForegroundPushNotice>[];

      final service = PushNotificationService.forTesting(
        requestPermissionAndConfigure: () async => true,
        getToken: () async => '  fcm_live_token_01  ',
        onTokenRefresh: () => refreshController.stream,
        onForegroundMessage: () => foregroundController.stream,
        saveToken: ({
          required String uid,
          required String fcmToken,
          bool? bookingRemindersEnabled,
        }) async {
          savedWrites.add(<String, dynamic>{
            'uid': uid,
            'fcmToken': fcmToken,
            'bookingRemindersEnabled': bookingRemindersEnabled,
          });
          return const FirebaseWriteResult(success: true);
        },
      );

      final initialToken = await service.syncTokenForUser(
        uid: 'uid_client_01',
        bookingRemindersEnabled: true,
        onForegroundNotice: notices.add,
      );
      expect(initialToken, equals('fcm_live_token_01'));
      expect(savedWrites, hasLength(1));
      expect(savedWrites.last, <String, dynamic>{
        'uid': 'uid_client_01',
        'fcmToken': 'fcm_live_token_01',
        'bookingRemindersEnabled': true,
      });

      refreshController.add('fcm_refreshed_token_02');
      await Future<void>.delayed(Duration.zero);
      expect(savedWrites, hasLength(2));
      expect(savedWrites.last, <String, dynamic>{
        'uid': 'uid_client_01',
        'fcmToken': 'fcm_refreshed_token_02',
        'bookingRemindersEnabled': true,
      });

      foregroundController.add(
        const RemoteMessage(
          notification: RemoteNotification(
            title: 'Booking Confirmed',
            body: 'Your appointment starts at 10:00.',
          ),
        ),
      );
      await Future<void>.delayed(Duration.zero);
      expect(notices, hasLength(1));
      expect(notices.single.title, 'Booking Confirmed');
      expect(notices.single.body, 'Your appointment starts at 10:00.');

      await service.clearTokenForUser('uid_client_01');
      expect(savedWrites, hasLength(3));
      expect(savedWrites.last, <String, dynamic>{
        'uid': 'uid_client_01',
        'fcmToken': '',
        'bookingRemindersEnabled': null,
      });

      // Refresh events after sign-out must not persist under the previous user.
      refreshController.add('fcm_stale_after_signout');
      await Future<void>.delayed(Duration.zero);
      expect(savedWrites, hasLength(3));

      await refreshController.close();
      await foregroundController.close();
    });

    test('PushNotificationService clears token on opt-out and respects denied permission', () async {
      final savedWrites = <Map<String, dynamic>>[];

      final optOutService = PushNotificationService.forTesting(
        requestPermissionAndConfigure: () async => true,
        getToken: () async => 'fcm_unused',
        onTokenRefresh: () => const Stream<String>.empty(),
        saveToken: ({
          required String uid,
          required String fcmToken,
          bool? bookingRemindersEnabled,
        }) async {
          savedWrites.add(<String, dynamic>{
            'uid': uid,
            'fcmToken': fcmToken,
            'bookingRemindersEnabled': bookingRemindersEnabled,
          });
          return const FirebaseWriteResult(success: true);
        },
      );

      final optOutResult = await optOutService.syncTokenForUser(
        uid: 'uid_client_02',
        bookingRemindersEnabled: false,
      );
      expect(optOutResult, isNull);
      expect(savedWrites.single, <String, dynamic>{
        'uid': 'uid_client_02',
        'fcmToken': '',
        'bookingRemindersEnabled': false,
      });

      final deniedService = PushNotificationService.forTesting(
        requestPermissionAndConfigure: () async => false,
        getToken: () async => 'should_not_fetch',
        onTokenRefresh: () => const Stream<String>.empty(),
        saveToken: ({
          required String uid,
          required String fcmToken,
          bool? bookingRemindersEnabled,
        }) async {
          savedWrites.add(<String, dynamic>{'uid': uid, 'fcmToken': fcmToken});
          return const FirebaseWriteResult(success: true);
        },
      );
      final deniedResult = await deniedService.syncTokenForUser(
        uid: 'uid_client_03',
        bookingRemindersEnabled: true,
      );
      expect(deniedResult, isNull);
      expect(savedWrites, hasLength(1));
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
