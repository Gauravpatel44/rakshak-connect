import 'package:flutter_test/flutter_test.dart';
import 'package:sos_app/models/sos_dispatch_result.dart';
import 'package:sos_app/services/sms_service.dart';

void main() {
  group('LocationFix Tests', () {
    test('Correctly computes mapsUrl and coordinates flag', () {
      const fix = LocationFix(
        latitude: 28.6139,
        longitude: 77.2090,
        type: LocationFixType.liveGps,
        accuracyMeters: 5.2,
      );

      expect(fix.hasCoordinates, isTrue);
      expect(fix.mapsUrl, 'https://maps.google.com/?q=28.6139,77.209');
      expect(fix.displayDescription, contains('Live GPS Fix'));
      expect(fix.displayDescription, contains('±5m'));
    });

    test('Handles unavailable location gracefully without throwing', () {
      const fix = LocationFix(
        type: LocationFixType.unavailable,
      );

      expect(fix.hasCoordinates, isFalse);
      expect(fix.mapsUrl, isEmpty);
      expect(fix.displayDescription, contains('Unavailable'));
    });

    test('Formats last-known location with age label', () {
      final fiveMinutesAgo = DateTime.now().subtract(const Duration(minutes: 5));
      final fix = LocationFix(
        latitude: 28.6139,
        longitude: 77.2090,
        type: LocationFixType.lastKnown,
        timestamp: fiveMinutesAgo,
      );

      expect(fix.hasCoordinates, isTrue);
      expect(fix.displayDescription, contains('5m ago'));
    });
  });

  group('SosDispatchResult Channel Calculations', () {
    test('Calculates direct and total contact dispatch counts correctly', () {
      final dispatch = SosDispatchResult(
        triggeredAt: DateTime.now(),
        locationFix: const LocationFix(
          latitude: 28.6139,
          longitude: 77.2090,
          type: LocationFixType.liveGps,
        ),
        smsStatuses: const [
          SmsRecipientStatus(
            recipientName: 'Mom',
            phone: '+919876543210',
            state: SmsDeliveryState.directSent,
          ),
          SmsRecipientStatus(
            recipientName: 'Dad',
            phone: '+919876543211',
            state: SmsDeliveryState.directSent,
          ),
          SmsRecipientStatus(
            recipientName: 'Sister',
            phone: '+919876543212',
            state: SmsDeliveryState.draftOpened,
          ),
          SmsRecipientStatus(
            recipientName: 'Neighbor',
            phone: '+919876543213',
            state: SmsDeliveryState.failed,
          ),
        ],
        callStatus: const CallStatus(
          targetName: 'Mom',
          phone: '+919876543210',
          state: CallDeliveryState.directDialed,
        ),
        cloudSyncStatus: const CloudSyncStatus(
          state: CloudSyncState.synced,
          alertId: 'alert-123',
        ),
        whatsAppStatus: const WhatsAppStatus(
          state: WhatsAppDeliveryState.launched,
          recipientName: 'Mom',
        ),
        batteryLevel: 68,
        isCharging: true,
        isOnline: true,
        overallStatus: SosOverallStatus.success,
      );

      expect(dispatch.directSmsCount, 2);
      expect(dispatch.draftSmsCount, 1);
      expect(dispatch.totalContactsNotified, 3);
      expect(dispatch.anyChannelSucceeded, isTrue);
      expect(dispatch.callStatus.isSuccessful, isTrue);
      expect(dispatch.cloudSyncStatus.isSuccessful, isTrue);
    });
  });

  group('Emergency Message Builder Tests (SMS vs WhatsApp Parity)', () {
    final smsService = SmsService();
    const fix = LocationFix(
      latitude: 28.6139,
      longitude: 77.2090,
      type: LocationFixType.liveGps,
    );

    test('buildEmergencyMessage for SMS includes battery and network info', () {
      final msg = smsService.buildEmergencyMessage(
        userName: 'Gaurav',
        locationFix: fix,
        batteryLevel: 85,
        isOnline: true,
      );

      expect(msg, contains('EMERGENCY ALERT!'));
      expect(msg, contains('Gaurav needs immediate help!'));
      expect(msg, contains('Location: https://maps.google.com/?q=28.6139,77.209'));
      expect(msg, contains('Battery: 85%'));
      expect(msg, contains('Network: Online'));
    });

    test('buildWhatsAppEmergencyMessage includes battery and network info with WhatsApp formatting', () {
      final waMsg = smsService.buildWhatsAppEmergencyMessage(
        userName: 'Gaurav',
        locationFix: fix,
        batteryLevel: 85,
        isOnline: true,
      );

      expect(waMsg, contains('*EMERGENCY ALERT!*'));
      expect(waMsg, contains('*Gaurav* needs immediate help!'));
      expect(waMsg, contains('*Location:* https://maps.google.com/?q=28.6139,77.209'));
      expect(waMsg, contains('*Battery:* 85%'));
      expect(waMsg, contains('*Network:* Online'));
      expect(waMsg, contains('_Sent via Rakshak Connect_'));
    });

    test('buildWhatsAppEmergencyMessage handles zero-internet offline mode', () {
      final waMsg = smsService.buildWhatsAppEmergencyMessage(
        userName: 'Gaurav',
        locationFix: fix,
        batteryLevel: 42,
        isOnline: false,
      );

      expect(waMsg, contains('*Battery:* 42%'));
      expect(waMsg, contains('*Mode:* Zero-Internet SOS (SMS Link)'));
    });
  });
}

