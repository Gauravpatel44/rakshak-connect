import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sos_app/services/battery_optimization_service.dart';
import 'package:sos_app/services/medical_id_notification_service.dart';
import 'package:sos_app/services/permission_coordinator.dart';
import 'package:sos_app/widgets/dialogs/permission_disclosure_dialog.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('MedicalIdNotificationService Tests', () {
    test('Notification ID is configured consistently', () {
      expect(MedicalIdNotificationService.notificationId, 9991);
    });
  });

  group('BatteryOptimizationService Tests', () {
    test('Default non-android or unmocked returns true/safe', () async {
      final service = BatteryOptimizationService();
      // In flutter test host environment (windows/linux/macos), isBatteryOptimizationIgnored returns true
      final isIgnored = await service.isBatteryOptimizationIgnored();
      expect(isIgnored, isTrue);
    });
  });

  group('PermissionDisclosureDialog Widget Tests', () {
    testWidgets('Renders Location disclosure dialog with educational bullets', (tester) async {
      bool proceedCalled = false;
      bool cancelCalled = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PermissionDisclosureDialog(
              type: EmergencyPermissionType.location,
              onProceed: () => proceedCalled = true,
              onCancel: () => cancelCalled = true,
            ),
          ),
        ),
      );

      expect(find.text('Location Permission Disclosure'), findsOneWidget);
      expect(find.textContaining('Rakshak Connect collects location data'), findsOneWidget);
      expect(find.text('CONTINUE'), findsOneWidget);
      expect(find.text('NOT NOW'), findsOneWidget);

      await tester.tap(find.text('CONTINUE'));
      await tester.pump();
      expect(proceedCalled, isTrue);
      expect(cancelCalled, isFalse);
    });

    testWidgets('Renders Direct SMS disclosure dialog with emergency disclosure', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PermissionDisclosureDialog(
              type: EmergencyPermissionType.sms,
              onProceed: () {},
              onCancel: () {},
            ),
          ),
        ),
      );

      expect(find.text('Direct SMS Permission Disclosure'), findsOneWidget);
      expect(find.textContaining('SMS permission to transmit real-time emergency distress alerts'), findsOneWidget);
    });

    testWidgets('Renders Emergency Phone Call disclosure dialog', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PermissionDisclosureDialog(
              type: EmergencyPermissionType.phoneCall,
              onProceed: () {},
              onCancel: () {},
            ),
          ),
        ),
      );

      expect(find.text('Emergency Phone Call Disclosure'), findsOneWidget);
      expect(find.textContaining('helpline 112'), findsOneWidget);
    });

    testWidgets('Renders Microphone audio disclosure dialog', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PermissionDisclosureDialog(
              type: EmergencyPermissionType.microphone,
              onProceed: () {},
              onCancel: () {},
            ),
          ),
        ),
      );

      expect(find.text('Ambient Audio Recording Disclosure'), findsOneWidget);
      expect(find.textContaining('20-second ambient audio'), findsOneWidget);
    });

    test('PermissionCoordinator exposes SMS permission correctly', () {
      final coordinator = PermissionCoordinator.instance;
      expect(coordinator, isNotNull);
    });
  });
}
