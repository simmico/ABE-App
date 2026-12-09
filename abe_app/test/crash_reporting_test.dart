import 'package:flutter_test/flutter_test.dart';

import 'package:abe_app/core/services/crash_reporting_service.dart';

void main() {
  group('Firebase Crashlytics Service (Milestone B3)', () {
    test('isSupportedPlatform disables Crashlytics on Web and uninitialised runtimes', () {
      expect(
        CrashReportingService.isSupportedPlatform(
          isWeb: true,
          firebaseReady: true,
        ),
        isFalse,
      );
      expect(
        CrashReportingService.isSupportedPlatform(
          isWeb: false,
          firebaseReady: false,
        ),
        isFalse,
      );
      expect(
        CrashReportingService.isSupportedPlatform(
          isWeb: false,
          firebaseReady: true,
        ),
        isTrue,
      );
    });

    test('CrashReportingService safely no-ops when Firebase is not initialised', () async {
      final enabled = await CrashReportingService.instance.initialise();
      expect(enabled, isFalse);
      expect(CrashReportingService.instance.isEnabled, isFalse);

      await CrashReportingService.instance.setUserIdentifier('uid_test_01');
      await CrashReportingService.instance.recordNonFatalError(
        StateError('non-fatal test'),
        StackTrace.current,
        reason: 'unit test',
      );
    });
  });
}
