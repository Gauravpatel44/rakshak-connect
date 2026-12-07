import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sos_app/models/alert_model.dart';
import 'package:sos_app/models/contact_model.dart';
import 'package:sos_app/models/sos_dispatch_result.dart';
import 'package:sos_app/services/audio_recorder_service.dart';
import 'package:sos_app/services/firestore_service.dart';
import 'package:sos_app/services/location_service.dart';
import 'package:sos_app/services/privacy_service.dart';
import 'package:sos_app/services/sms_service.dart';
import 'package:sos_app/services/sos_coordinator.dart';

// Decoupled test fakes implementing service interfaces without triggering platform initializers
class FakeLocationService implements LocationService {
  LocationFix returnFix;
  FakeLocationService({required this.returnFix});

  @override
  Future<LocationFix> getEmergencyLocationFix({
    Duration liveTimeout = const Duration(seconds: 6),
  }) async {
    return returnFix;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FakeAudioRecorderService implements AudioRecorderService {
  bool recordingStarted = false;
  bool recordingStopped = false;
  String? audioPathToReturn;

  FakeAudioRecorderService({this.audioPathToReturn = '/tmp/emergency_audio.m4a'});

  @override
  Future<String?> startEmergencyRecording({int durationSeconds = 20}) async {
    recordingStarted = true;
    return audioPathToReturn;
  }

  @override
  Future<String?> stopRecording() async {
    recordingStopped = true;
    return audioPathToReturn;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FakeFirestoreService implements FirestoreService {
  bool saveAlertCalled = false;
  bool shouldThrow = false;
  String? lastUpdatedStatusId;
  AlertStatus? lastUpdatedStatus;

  @override
  Future<String> saveAlert(AlertModel alert) async {
    saveAlertCalled = true;
    if (shouldThrow) {
      throw Exception('Firestore offline');
    }
    return 'mock-alert-doc-id-123';
  }

  @override
  Future<void> updateAlertStatus(String alertId, AlertStatus status) async {
    lastUpdatedStatusId = alertId;
    lastUpdatedStatus = status;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FakeSmsService implements SmsService {
  List<SmsRecipientStatus> smsToReturn;
  CallStatus callToReturn;
  WhatsAppStatus whatsAppToReturn;
  Map<String, dynamic> diagnosticsToReturn;

  FakeSmsService({
    required this.smsToReturn,
    required this.callToReturn,
    required this.whatsAppToReturn,
    this.diagnosticsToReturn = const {'batteryLevel': 85, 'isCharging': false, 'isOnline': true},
  });

  @override
  Future<Map<String, dynamic>> getDeviceDiagnostics() async {
    return diagnosticsToReturn;
  }

  @override
  Future<List<SmsRecipientStatus>> dispatchEmergencySmsMultiChannel({
    required List<ContactModel> contacts,
    required LocationFix locationFix,
    required String userName,
    int? batteryLevel,
    bool isOnline = true,
  }) async {
    return smsToReturn;
  }

  @override
  Future<CallStatus> dispatchEmergencyCall({
    required String phoneNumber,
    String targetName = 'Emergency Services',
  }) async {
    return callToReturn;
  }

  @override
  Future<WhatsAppStatus> sendWhatsAppAlertStructured({
    required ContactModel contact,
    required LocationFix locationFix,
    required String userName,
    int? batteryLevel,
    bool isOnline = true,
  }) async {
    return whatsAppToReturn;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final List<ContactModel> testContacts = [
    const ContactModel(
      contactId: 'c1',
      userId: 'user-123',
      name: 'Mom',
      phone: '+919876543210',
      relationship: 'Mother',
      isFavorite: true,
    ),
    const ContactModel(
      contactId: 'c2',
      userId: 'user-123',
      name: 'Dad',
      phone: '+919876543211',
      relationship: 'Father',
      isFavorite: false,
    ),
  ];

  group('SosCoordinator Unit Tests', () {
    late PrivacyService privacyService;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      privacyService = PrivacyService();
      await privacyService.setCloudSyncEnabled(true);
      await privacyService.setEmergencyAudioEnabled(true);
    });

    test('Coordinates fix is correctly captured and propagated to dispatch result', () async {
      final fakeLocation = FakeLocationService(
        returnFix: const LocationFix(
          latitude: 28.6139,
          longitude: 77.2090,
          type: LocationFixType.liveGps,
          accuracyMeters: 4.5,
        ),
      );
      final fakeAudio = FakeAudioRecorderService();
      final fakeFirestore = FakeFirestoreService();
      final fakeSms = FakeSmsService(
        smsToReturn: const [
          SmsRecipientStatus(
            recipientName: 'Mom',
            phone: '+919876543210',
            state: SmsDeliveryState.directSent,
          ),
        ],
        callToReturn: const CallStatus(
          targetName: 'Mom',
          phone: '+919876543210',
          state: CallDeliveryState.directDialed,
        ),
        whatsAppToReturn: const WhatsAppStatus(
          state: WhatsAppDeliveryState.launched,
          recipientName: 'Mom',
        ),
      );

      final coordinator = SosCoordinator(
        locationService: fakeLocation,
        smsService: fakeSms,
        audioRecorderService: fakeAudio,
        firestoreService: fakeFirestore,
        privacyService: privacyService,
      );

      final result = await coordinator.executeSosDispatch(
        userId: 'user-123',
        userName: 'Gaurav',
        contacts: testContacts,
      );

      expect(result.locationFix.hasCoordinates, isTrue);
      expect(result.locationFix.latitude, 28.6139);
      expect(result.locationFix.longitude, 77.2090);
      expect(result.locationFix.type, LocationFixType.liveGps);
      expect(result.overallStatus, SosOverallStatus.success);
      expect(fakeFirestore.saveAlertCalled, isTrue);
      expect(result.cloudSyncStatus.state, CloudSyncState.synced);
    });

    test('Unavailable location fallback handles missing coordinates gracefully', () async {
      final fakeLocation = FakeLocationService(
        returnFix: const LocationFix(
          type: LocationFixType.unavailable,
        ),
      );
      final fakeAudio = FakeAudioRecorderService();
      final fakeFirestore = FakeFirestoreService();
      final fakeSms = FakeSmsService(
        smsToReturn: const [
          SmsRecipientStatus(
            recipientName: 'Mom',
            phone: '+919876543210',
            state: SmsDeliveryState.directSent,
          ),
        ],
        callToReturn: const CallStatus(
          targetName: 'Mom',
          phone: '+919876543210',
          state: CallDeliveryState.directDialed,
        ),
        whatsAppToReturn: const WhatsAppStatus(
          state: WhatsAppDeliveryState.skippedOffline,
        ),
      );

      final coordinator = SosCoordinator(
        locationService: fakeLocation,
        smsService: fakeSms,
        audioRecorderService: fakeAudio,
        firestoreService: fakeFirestore,
        privacyService: privacyService,
      );

      final result = await coordinator.executeSosDispatch(
        userId: 'user-123',
        userName: 'Gaurav',
        contacts: testContacts,
      );

      expect(result.locationFix.hasCoordinates, isFalse);
      expect(result.locationFix.type, LocationFixType.unavailable);
      expect(result.overallStatus, SosOverallStatus.success);
    });

    test('Audio recording respects user privacy toggle when disabled', () async {
      await privacyService.setEmergencyAudioEnabled(false);

      final fakeLocation = FakeLocationService(
        returnFix: const LocationFix(type: LocationFixType.unavailable),
      );
      final fakeAudio = FakeAudioRecorderService();
      final fakeFirestore = FakeFirestoreService();
      final fakeSms = FakeSmsService(
        smsToReturn: const [
          SmsRecipientStatus(
            recipientName: 'Mom',
            phone: '+919876543210',
            state: SmsDeliveryState.directSent,
          ),
        ],
        callToReturn: const CallStatus(
          targetName: 'Mom',
          phone: '+919876543210',
          state: CallDeliveryState.directDialed,
        ),
        whatsAppToReturn: const WhatsAppStatus(
          state: WhatsAppDeliveryState.skippedOffline,
        ),
      );

      final coordinator = SosCoordinator(
        locationService: fakeLocation,
        smsService: fakeSms,
        audioRecorderService: fakeAudio,
        firestoreService: fakeFirestore,
        privacyService: privacyService,
      );

      final result = await coordinator.executeSosDispatch(
        userId: 'user-123',
        userName: 'Gaurav',
        contacts: testContacts,
      );

      expect(fakeAudio.recordingStarted, isFalse);
      expect(result.audioPath, isNull);
    });

    test('Cloud sync respects privacy toggle and produces skippedPrivacy state', () async {
      await privacyService.setCloudSyncEnabled(false);

      final fakeLocation = FakeLocationService(
        returnFix: const LocationFix(type: LocationFixType.unavailable),
      );
      final fakeAudio = FakeAudioRecorderService();
      final fakeFirestore = FakeFirestoreService();
      final fakeSms = FakeSmsService(
        smsToReturn: const [
          SmsRecipientStatus(
            recipientName: 'Mom',
            phone: '+919876543210',
            state: SmsDeliveryState.directSent,
          ),
        ],
        callToReturn: const CallStatus(
          targetName: 'Mom',
          phone: '+919876543210',
          state: CallDeliveryState.directDialed,
        ),
        whatsAppToReturn: const WhatsAppStatus(
          state: WhatsAppDeliveryState.skippedOffline,
        ),
      );

      final coordinator = SosCoordinator(
        locationService: fakeLocation,
        smsService: fakeSms,
        audioRecorderService: fakeAudio,
        firestoreService: fakeFirestore,
        privacyService: privacyService,
      );

      final result = await coordinator.executeSosDispatch(
        userId: 'user-123',
        userName: 'Gaurav',
        contacts: testContacts,
      );

      expect(fakeFirestore.saveAlertCalled, isFalse);
      expect(result.cloudSyncStatus.state, CloudSyncState.skippedPrivacy);
      expect(result.overallStatus, SosOverallStatus.success);
    });

    test('Cancellation mid-dispatch gracefully halts execution early', () async {
      final fakeLocation = FakeLocationService(
        returnFix: const LocationFix(
          latitude: 28.6139,
          longitude: 77.2090,
          type: LocationFixType.liveGps,
        ),
      );
      final fakeAudio = FakeAudioRecorderService();
      final fakeFirestore = FakeFirestoreService();
      final fakeSms = FakeSmsService(
        smsToReturn: [],
        callToReturn: const CallStatus(targetName: 'Mom', phone: '123', state: CallDeliveryState.failed),
        whatsAppToReturn: const WhatsAppStatus(state: WhatsAppDeliveryState.failed),
      );

      final coordinator = SosCoordinator(
        locationService: fakeLocation,
        smsService: fakeSms,
        audioRecorderService: fakeAudio,
        firestoreService: fakeFirestore,
        privacyService: privacyService,
      );

      final result = await coordinator.executeSosDispatch(
        userId: 'user-123',
        userName: 'Gaurav',
        contacts: testContacts,
        isCancelled: () => true, // Cancel immediately after location check
      );

      expect(result.overallStatus, SosOverallStatus.failed);
      expect(result.cloudSyncStatus.errorMessage, contains('cancelled by user'));
      expect(result.callStatus.state, CallDeliveryState.skipped);
      expect(fakeFirestore.saveAlertCalled, isFalse);
    });

    test('Network failure during Firestore sync transitions to queuedOffline', () async {
      final fakeLocation = FakeLocationService(
        returnFix: const LocationFix(type: LocationFixType.unavailable),
      );
      final fakeAudio = FakeAudioRecorderService();
      final fakeFirestore = FakeFirestoreService()..shouldThrow = true;
      final fakeSms = FakeSmsService(
        smsToReturn: const [
          SmsRecipientStatus(
            recipientName: 'Mom',
            phone: '+919876543210',
            state: SmsDeliveryState.directSent,
          ),
        ],
        callToReturn: const CallStatus(
          targetName: 'Mom',
          phone: '+919876543210',
          state: CallDeliveryState.directDialed,
        ),
        whatsAppToReturn: const WhatsAppStatus(
          state: WhatsAppDeliveryState.skippedOffline,
        ),
      );

      final coordinator = SosCoordinator(
        locationService: fakeLocation,
        smsService: fakeSms,
        audioRecorderService: fakeAudio,
        firestoreService: fakeFirestore,
        privacyService: privacyService,
      );

      final result = await coordinator.executeSosDispatch(
        userId: 'user-123',
        userName: 'Gaurav',
        contacts: testContacts,
      );

      expect(result.cloudSyncStatus.state, CloudSyncState.queuedOffline);
      // Because SMS succeeded and offline queue preserved the alert, overall status is still success
      expect(result.overallStatus, SosOverallStatus.success);
    });
  });
}
