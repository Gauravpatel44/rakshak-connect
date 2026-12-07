import 'dart:async';
import 'package:flutter/foundation.dart';
import '../models/alert_model.dart';
import '../models/contact_model.dart';
import '../models/sos_dispatch_result.dart';
import '../providers/alert_provider.dart';
import 'audio_recorder_service.dart';
import 'firestore_service.dart';
import 'location_service.dart';
import 'offline_queue_service.dart';
import 'privacy_service.dart';
import 'sms_service.dart';

/// Pure domain orchestration service for active SOS emergency dispatch.
/// Coordinates sensor acquisition, offline persistence, telephony channels,
/// and cloud sync while remaining decoupled from presentation state.
class SosCoordinator {
  final LocationService _locationService;
  final SmsService _smsService;
  final AudioRecorderService _audioRecorderService;
  final FirestoreService _firestoreService;
  final PrivacyService _privacyService;

  SosCoordinator({
    LocationService? locationService,
    SmsService? smsService,
    AudioRecorderService? audioRecorderService,
    FirestoreService? firestoreService,
    PrivacyService? privacyService,
  })  : _locationService = locationService ?? LocationService(),
        _smsService = smsService ?? SmsService(),
        _audioRecorderService = audioRecorderService ?? AudioRecorderService(),
        _firestoreService = firestoreService ?? FirestoreService(),
        _privacyService = privacyService ?? PrivacyService();

  /// Stop any active in-flight ambient audio recording
  Future<void> cancelRecording() async {
    await _audioRecorderService.stopRecording();
  }

  /// Executes the multi-stage emergency SOS pipeline:
  ///   1. Check audio privacy & start 20s ambient recording
  ///   2. Query hardware diagnostics (battery & network)
  ///   3. Acquire GPS location fix with 6s timeout & last-known fallback
  ///   4. Local offline persistence upfront (Zero-Internet safe)
  ///   5. Firestore cloud sync attempt (or skipped per privacy settings)
  ///   6. Direct native SMS (or multi-recipient composer draft)
  ///   7. Emergency phone call dispatch (Direct ACTION_CALL or ACTION_DIAL)
  ///   8. WhatsApp alert dispatch (to primary contact if online)
  ///   9. Aggregate outcome into [SosDispatchResult] and update cloud status
  Future<SosDispatchResult> executeSosDispatch({
    required String userId,
    required String userName,
    required List<ContactModel> contacts,
    String? emergencyPhoneNumber,
    void Function(SosState stage)? onStageChanged,
    bool Function()? isCancelled,
    void Function(String? audioPath)? onAudioRecorded,
    void Function(LocationFix locationFix)? onLocationAcquired,
  }) async {
    final alertTime = DateTime.now();
    bool isOfflineMode = false;
    String? lastRecordedAudioPath;

    onStageChanged?.call(SosState.acquiringLocation);

    // 1. Ambient Audio Recording (checked against PrivacyService)
    final audioAllowed = await _privacyService.getEmergencyAudioEnabled();
    if (audioAllowed) {
      try {
        final audioTarget = await _audioRecorderService
            .startEmergencyRecording(durationSeconds: 20)
            .timeout(const Duration(milliseconds: 1500), onTimeout: () => null);
        lastRecordedAudioPath = audioTarget;
        onAudioRecorded?.call(audioTarget);
      } catch (e) {
        debugPrint('⚠️ SosCoordinator: Audio recording initiation error: $e');
      }
    } else {
      debugPrint('🔒 SosCoordinator: Ambient audio recording skipped per privacy settings.');
    }

    // 2. Query device diagnostics (battery & network status)
    Map<String, dynamic> diagnostics = {};
    try {
      diagnostics = await _smsService
          .getDeviceDiagnostics()
          .timeout(const Duration(milliseconds: 1000), onTimeout: () => {});
    } catch (_) {}

    final batteryLevel = (diagnostics['batteryLevel'] as num?)?.toInt();
    final isCharging = diagnostics['isCharging'] == true;
    final deviceOnline = diagnostics['isOnline'] == true;

    // 3. Acquire location with emergency timeout & last-known fallback
    final locationFix = await _locationService.getEmergencyLocationFix();
    onLocationAcquired?.call(locationFix);

    if (isCancelled?.call() == true) {
      return _buildCancelledResult(alertTime, locationFix, lastRecordedAudioPath, batteryLevel, isCharging, deviceOnline);
    }

    onStageChanged?.call(SosState.savingLocally);

    // 4. Build AlertModel and persist locally upfront (Zero-Internet safe)
    final alert = AlertModel(
      alertId: '',
      userId: userId,
      latitude: locationFix.latitude ?? 0.0,
      longitude: locationFix.longitude ?? 0.0,
      time: alertTime,
      status: AlertStatus.sending,
      contactsNotified: contacts.length,
      audioPath: lastRecordedAudioPath,
      batteryLevel: batteryLevel,
      locationType: locationFix.type.name,
    );

    await OfflineQueueService.enqueueOfflineAlert(alert);

    onStageChanged?.call(SosState.dispatchingChannels);

    // 5. Cloud Sync (respecting PrivacyService cloudSyncEnabled toggle)
    final cloudSyncAllowed = await _privacyService.getCloudSyncEnabled();
    CloudSyncStatus cloudSyncStatus;
    String? firestoreAlertId;

    if (!cloudSyncAllowed) {
      debugPrint('🔒 SosCoordinator: Cloud sync disabled by privacy settings. Operating local-only.');
      isOfflineMode = true;
      cloudSyncStatus = const CloudSyncStatus(
        state: CloudSyncState.skippedPrivacy,
        errorMessage: 'Cloud sync disabled by privacy settings',
      );
    } else {
      try {
        firestoreAlertId = await _firestoreService
            .saveAlert(alert)
            .timeout(const Duration(milliseconds: 3500));
        isOfflineMode = false;
        cloudSyncStatus = CloudSyncStatus(
          state: CloudSyncState.synced,
          alertId: firestoreAlertId,
        );
      } catch (networkErr) {
        debugPrint('📡 SosCoordinator: Network/Firestore unavailable ($networkErr). Preserved in offline queue.');
        isOfflineMode = true;
        cloudSyncStatus = CloudSyncStatus(
          state: CloudSyncState.queuedOffline,
          errorMessage: networkErr.toString(),
        );
      }
    }

    if (isCancelled?.call() == true) {
      return _buildCancelledResult(alertTime, locationFix, lastRecordedAudioPath, batteryLevel, isCharging, deviceOnline);
    }

    // 6. Multi-channel SMS dispatch (Direct background SMS or composer fallback)
    final smsStatuses = await _smsService.dispatchEmergencySmsMultiChannel(
      contacts: contacts,
      locationFix: locationFix,
      userName: userName,
      batteryLevel: batteryLevel,
      isOnline: !isOfflineMode && deviceOnline,
    );

    if (isCancelled?.call() == true) {
      return _buildCancelledResult(alertTime, locationFix, lastRecordedAudioPath, batteryLevel, isCharging, deviceOnline);
    }

    // 7. Emergency Calling (Call primary favorite contact or 112)
    onStageChanged?.call(SosState.callingEmergency);
    final favoriteContact = contacts.where((c) => c.isFavorite).firstOrNull;
    final fallbackContact = contacts.firstOrNull;
    final targetCallNumber = emergencyPhoneNumber ??
        (favoriteContact != null
            ? favoriteContact.phone
            : (fallbackContact != null ? fallbackContact.phone : '112'));
    final targetCallName = emergencyPhoneNumber != null
        ? 'Emergency Services (112)'
        : (favoriteContact != null
            ? favoriteContact.name
            : (fallbackContact != null ? fallbackContact.name : 'Emergency Services (112)'));

    final callStatus = await _smsService.dispatchEmergencyCall(
      phoneNumber: targetCallNumber,
      targetName: targetCallName,
    );

    // 8. WhatsApp dispatch to favorite contact (if online and favorite exists)
    WhatsAppStatus whatsAppStatus;
    if (isOfflineMode) {
      whatsAppStatus = const WhatsAppStatus(
        state: WhatsAppDeliveryState.skippedOffline,
      );
    } else if (favoriteContact != null) {
      whatsAppStatus = await _smsService.sendWhatsAppAlertStructured(
        contact: favoriteContact,
        locationFix: locationFix,
        userName: userName,
        batteryLevel: batteryLevel,
        isOnline: !isOfflineMode && deviceOnline,
      );
    } else {
      whatsAppStatus = const WhatsAppStatus(
        state: WhatsAppDeliveryState.skippedNoFavorite,
      );
    }

    // 9. Compute Overall Outcome
    final anySmsDelivered = smsStatuses.any((s) => s.isSuccessful);
    final isCloudSynced = cloudSyncStatus.state == CloudSyncState.synced;

    SosOverallStatus overallStatus;
    if (anySmsDelivered &&
        (isCloudSynced ||
            cloudSyncStatus.state == CloudSyncState.queuedOffline ||
            cloudSyncStatus.state == CloudSyncState.skippedPrivacy)) {
      overallStatus = SosOverallStatus.success;
    } else if (anySmsDelivered || callStatus.isSuccessful) {
      overallStatus = SosOverallStatus.partialSuccess;
    } else {
      overallStatus = SosOverallStatus.failed;
    }

    final result = SosDispatchResult(
      triggeredAt: alertTime,
      locationFix: locationFix,
      smsStatuses: smsStatuses,
      callStatus: callStatus,
      cloudSyncStatus: cloudSyncStatus,
      whatsAppStatus: whatsAppStatus,
      batteryLevel: batteryLevel,
      isCharging: isCharging,
      isOnline: !isOfflineMode && deviceOnline,
      audioPath: lastRecordedAudioPath,
      overallStatus: overallStatus,
    );

    // Update Firestore status if alert was created
    if (firestoreAlertId != null) {
      try {
        final alertStatus = overallStatus == SosOverallStatus.failed
            ? AlertStatus.failed
            : AlertStatus.success;
        await _firestoreService.updateAlertStatus(firestoreAlertId, alertStatus);
      } catch (_) {}
    }

    return result;
  }

  SosDispatchResult _buildCancelledResult(
    DateTime alertTime,
    LocationFix locationFix,
    String? audioPath,
    int? batteryLevel,
    bool isCharging,
    bool isOnline,
  ) {
    return SosDispatchResult(
      triggeredAt: alertTime,
      locationFix: locationFix,
      smsStatuses: const [],
      callStatus: const CallStatus(
        state: CallDeliveryState.skipped,
        targetName: '',
        phone: '',
      ),
      cloudSyncStatus: const CloudSyncStatus(
        state: CloudSyncState.failed,
        errorMessage: 'Alert cancelled by user',
      ),
      whatsAppStatus: const WhatsAppStatus(
        state: WhatsAppDeliveryState.skippedOffline,
      ),
      batteryLevel: batteryLevel,
      isCharging: isCharging,
      isOnline: isOnline,
      audioPath: audioPath,
      overallStatus: SosOverallStatus.failed,
    );
  }

  void dispose() {
    _audioRecorderService.dispose();
  }
}
