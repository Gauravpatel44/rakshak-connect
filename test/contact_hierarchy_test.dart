import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sos_app/models/contact_model.dart';
import 'package:sos_app/widgets/contact_tile.dart';
import 'package:sos_app/models/sos_dispatch_result.dart';
import 'package:sos_app/services/audio_recorder_service.dart';
import 'package:sos_app/services/firestore_service.dart';
import 'package:sos_app/services/location_service.dart';
import 'package:sos_app/services/privacy_service.dart';
import 'package:sos_app/services/sms_service.dart';
import 'package:sos_app/services/sos_coordinator.dart';

class MockLocationService implements LocationService {
  @override
  Future<LocationFix> getEmergencyLocationFix({
    Duration liveTimeout = const Duration(seconds: 6),
  }) async {
    return const LocationFix(
      latitude: 28.6139,
      longitude: 77.2090,
      type: LocationFixType.liveGps,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class MockAudioRecorderService implements AudioRecorderService {
  @override
  Future<String?> startEmergencyRecording({int durationSeconds = 20}) async => null;
  @override
  Future<String?> stopRecording() async => null;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class MockSmsService implements SmsService {
  String? lastCalledNumber;
  String? lastCalledName;

  @override
  Future<Map<String, dynamic>> getDeviceDiagnostics() async {
    return {'batteryLevel': 90, 'isCharging': false, 'isOnline': true};
  }

  @override
  Future<List<SmsRecipientStatus>> dispatchEmergencySmsMultiChannel({
    required List<ContactModel> contacts,
    required LocationFix locationFix,
    required String userName,
    int? batteryLevel,
    bool isOnline = true,
  }) async {
    return contacts
        .map((c) => SmsRecipientStatus(
              recipientName: c.name,
              phone: c.phone,
              state: SmsDeliveryState.directSent,
            ))
        .toList();
  }

  @override
  Future<CallStatus> dispatchEmergencyCall({
    required String phoneNumber,
    String targetName = 'Emergency Services',
  }) async {
    lastCalledNumber = phoneNumber;
    lastCalledName = targetName;
    return CallStatus(
      targetName: targetName,
      phone: phoneNumber,
      state: CallDeliveryState.directDialed,
    );
  }

  @override
  Future<WhatsAppStatus> sendWhatsAppAlertStructured({
    required ContactModel contact,
    required LocationFix locationFix,
    required String userName,
    int? batteryLevel,
    bool isOnline = true,
  }) async {
    return WhatsAppStatus(
      state: WhatsAppDeliveryState.launched,
      recipientName: contact.name,
      phone: contact.phone,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class MockFirestoreService implements FirestoreService {
  @override
  Future<String> saveAlert(dynamic alert) async => 'alert-doc-123';
  @override
  Future<void> updateAlertStatus(String alertId, dynamic status) async {}
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('ContactModel Primary Responder Tests', () {
    test('Correctly identifies Primary vs Secondary responder attributes', () {
      const primary = ContactModel(
        contactId: 'c1',
        userId: 'u1',
        name: 'Mom',
        phone: '+919876543210',
        relationship: 'Mother',
        isFavorite: true,
      );

      const secondary = ContactModel(
        contactId: 'c2',
        userId: 'u1',
        name: 'Neighbor',
        phone: '+919876543211',
        relationship: 'Neighbor',
        isFavorite: false,
      );

      expect(primary.isPrimaryResponder, isTrue);
      expect(primary.priorityBadgeLabel, 'PRIMARY RESPONDER');
      expect(primary.channelsDescription, contains('Direct Call'));
      expect(primary.channelsDescription, contains('WhatsApp'));

      expect(secondary.isPrimaryResponder, isFalse);
      expect(secondary.priorityBadgeLabel, 'SECONDARY RESPONDER');
      expect(secondary.channelsDescription, 'SMS Alert');
    });
  });

  group('Emergency Calling Fallback Chain Tests', () {
    late MockSmsService mockSms;
    late SosCoordinator coordinator;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      mockSms = MockSmsService();
      coordinator = SosCoordinator(
        locationService: MockLocationService(),
        smsService: mockSms,
        audioRecorderService: MockAudioRecorderService(),
        firestoreService: MockFirestoreService(),
        privacyService: PrivacyService(),
      );
    });

    test('Dials designated Primary Contact first when available', () async {
      final contacts = [
        const ContactModel(
          contactId: 'c1',
          userId: 'u1',
          name: 'Dad',
          phone: '+919876543211',
          relationship: 'Father',
          isFavorite: false,
        ),
        const ContactModel(
          contactId: 'c2',
          userId: 'u1',
          name: 'Mom',
          phone: '+919876543210',
          relationship: 'Mother',
          isFavorite: true,
        ),
      ];

      await coordinator.executeSosDispatch(
        userId: 'u1',
        userName: 'Gaurav',
        contacts: contacts,
      );

      expect(mockSms.lastCalledNumber, '+919876543210');
      expect(mockSms.lastCalledName, 'Mom');
    });

    test('Falls back to national emergency services (112) when contacts are empty', () async {
      await coordinator.executeSosDispatch(
        userId: 'u1',
        userName: 'Gaurav',
        contacts: [],
      );

      expect(mockSms.lastCalledNumber, '112');
      expect(mockSms.lastCalledName, contains('112'));
    });
  });

  group('ContactTile Widget Rendering Tests', () {
    testWidgets('Renders contact name prominently and badges without overflow', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 3.0; // 360dp width

      const contact = ContactModel(
        contactId: 'c1',
        userId: 'u1',
        name: 'Karan Agarwal',
        phone: '+919428656897',
        relationship: 'Friend',
        isFavorite: false,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ContactTile(
              contact: contact,
              onEdit: () {},
              onDelete: () {},
              onToggleFavorite: () {},
            ),
          ),
        ),
      );

      expect(find.text('Karan Agarwal'), findsOneWidget);
      expect(find.text('+919428656897'), findsOneWidget);
      expect(find.text('SECONDARY'), findsOneWidget);
      expect(find.text('Friend'), findsOneWidget);
      expect(find.text('KA'), findsOneWidget);
    });
  });
}
