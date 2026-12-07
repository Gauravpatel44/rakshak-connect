/// Granular channel-level status definitions for active SOS emergency dispatch.
library;

/// SMS delivery states for an emergency contact
enum SmsDeliveryState {
  /// Sent silently in background via native Android SmsManager
  directSent,

  /// Fallback: native SMS composer draft was launched
  draftOpened,

  /// SEND_SMS permission was denied and composer failed
  permissionDenied,

  /// Transmission encountered an error
  failed,
}

/// Status of SMS dispatch for a single recipient
class SmsRecipientStatus {
  final String recipientName;
  final String phone;
  final SmsDeliveryState state;
  final String? details;

  const SmsRecipientStatus({
    required this.recipientName,
    required this.phone,
    required this.state,
    this.details,
  });

  bool get isSuccessful =>
      state == SmsDeliveryState.directSent || state == SmsDeliveryState.draftOpened;

  String get stateLabel {
    switch (state) {
      case SmsDeliveryState.directSent:
        return 'Direct SMS Sent';
      case SmsDeliveryState.draftOpened:
        return 'SMS Draft Opened';
      case SmsDeliveryState.permissionDenied:
        return 'Permission Denied';
      case SmsDeliveryState.failed:
        return 'Failed';
    }
  }
}

/// Call delivery states
enum CallDeliveryState {
  /// Initiated directly via ACTION_CALL
  directDialed,

  /// Opened phone dialer via ACTION_DIAL
  dialerOpened,

  /// Skipped (e.g. no number configured or cancelled)
  skipped,

  /// Dialing error
  failed,
}

/// Status of emergency calling
class CallStatus {
  final String targetName;
  final String phone;
  final CallDeliveryState state;
  final String? details;

  const CallStatus({
    required this.targetName,
    required this.phone,
    required this.state,
    this.details,
  });

  bool get isSuccessful =>
      state == CallDeliveryState.directDialed || state == CallDeliveryState.dialerOpened;

  String get stateLabel {
    switch (state) {
      case CallDeliveryState.directDialed:
        return 'Call Placed ($targetName)';
      case CallDeliveryState.dialerOpened:
        return 'Dialer Opened ($targetName)';
      case CallDeliveryState.skipped:
        return 'Call Skipped';
      case CallDeliveryState.failed:
        return 'Call Failed';
    }
  }
}

/// Cloud sync states
enum CloudSyncState {
  /// Successfully recorded to Firestore
  synced,

  /// Queued in local persistent storage for auto-sync when connection returns
  queuedOffline,

  /// Skipped because user disabled cloud synchronization in Privacy Settings
  skippedPrivacy,

  /// Firestore error or write failure
  failed,
}

/// Cloud synchronization status
class CloudSyncStatus {
  final CloudSyncState state;
  final String? alertId;
  final String? errorMessage;

  const CloudSyncStatus({
    required this.state,
    this.alertId,
    this.errorMessage,
  });

  bool get isSuccessful =>
      state == CloudSyncState.synced ||
      state == CloudSyncState.queuedOffline ||
      state == CloudSyncState.skippedPrivacy;

  String get stateLabel {
    switch (state) {
      case CloudSyncState.synced:
        return 'Cloud Synced';
      case CloudSyncState.queuedOffline:
        return 'Offline Queued (Zero-Internet)';
      case CloudSyncState.skippedPrivacy:
        return 'Cloud Sync Disabled (Local Only)';
      case CloudSyncState.failed:
        return 'Sync Failed';
    }
  }
}

/// WhatsApp dispatch states
enum WhatsAppDeliveryState {
  /// Launched external WhatsApp app
  launched,

  /// Skipped because device has no internet connection
  skippedOffline,

  /// Skipped because no favorite contact was chosen
  skippedNoFavorite,

  /// WhatsApp application unavailable or launch error
  failed,
}

/// WhatsApp dispatch status
class WhatsAppStatus {
  final WhatsAppDeliveryState state;
  final String? recipientName;
  final String? phone;
  final String? errorMessage;

  const WhatsAppStatus({
    required this.state,
    this.recipientName,
    this.phone,
    this.errorMessage,
  });

  String get stateLabel {
    switch (state) {
      case WhatsAppDeliveryState.launched:
        return 'WhatsApp Sent (${recipientName ?? 'Favorite'})';
      case WhatsAppDeliveryState.skippedOffline:
        return 'WhatsApp Skipped (Offline)';
      case WhatsAppDeliveryState.skippedNoFavorite:
        return 'WhatsApp Skipped (No Favorite)';
      case WhatsAppDeliveryState.failed:
        return 'WhatsApp Unavailable';
    }
  }
}

/// Quality/freshness of acquired location
enum LocationFixType {
  /// Real-time live satellite GPS or network fix
  liveGps,

  /// Stored last-known position fallback (when indoor or signal lost)
  lastKnown,

  /// Location hardware unavailable
  unavailable,
}

/// Location fix snapshot during active emergency
class LocationFix {
  final double? latitude;
  final double? longitude;
  final LocationFixType type;
  final double? accuracyMeters;
  final DateTime? timestamp;

  const LocationFix({
    this.latitude,
    this.longitude,
    required this.type,
    this.accuracyMeters,
    this.timestamp,
  });

  bool get hasCoordinates => latitude != null && longitude != null;

  String get mapsUrl =>
      hasCoordinates ? 'https://maps.google.com/?q=$latitude,$longitude' : '';

  String get displayDescription {
    switch (type) {
      case LocationFixType.liveGps:
        final acc = accuracyMeters != null ? ' (±${accuracyMeters!.round()}m)' : '';
        return 'Live GPS Fix$acc';
      case LocationFixType.lastKnown:
        if (timestamp != null) {
          final ageMinutes = DateTime.now().difference(timestamp!).inMinutes;
          final ageLabel = ageMinutes <= 1 ? 'just now' : '${ageMinutes}m ago';
          return 'Last Known Location ($ageLabel)';
        }
        return 'Last Known Location';
      case LocationFixType.unavailable:
        return 'Location Unavailable (Indoors/Offline)';
    }
  }
}

/// Overall outcome calculation of the multi-channel SOS
enum SosOverallStatus {
  /// All primary channels (SMS + Call + Sync/Offline) completed
  success,

  /// At least one critical channel delivered (e.g. direct SMS sent or call placed) but cloud or other channel failed
  partialSuccess,

  /// All emergency communication channels failed
  failed,
}

/// Comprehensive dispatch summary capturing granular per-channel outcomes
class SosDispatchResult {
  final DateTime triggeredAt;
  final LocationFix locationFix;
  final List<SmsRecipientStatus> smsStatuses;
  final CallStatus callStatus;
  final CloudSyncStatus cloudSyncStatus;
  final WhatsAppStatus whatsAppStatus;
  final int? batteryLevel;
  final bool isCharging;
  final bool isOnline;
  final String? audioPath;
  final SosOverallStatus overallStatus;

  const SosDispatchResult({
    required this.triggeredAt,
    required this.locationFix,
    required this.smsStatuses,
    required this.callStatus,
    required this.cloudSyncStatus,
    required this.whatsAppStatus,
    this.batteryLevel,
    this.isCharging = false,
    this.isOnline = false,
    this.audioPath,
    required this.overallStatus,
  });

  int get directSmsCount =>
      smsStatuses.where((s) => s.state == SmsDeliveryState.directSent).length;

  int get draftSmsCount =>
      smsStatuses.where((s) => s.state == SmsDeliveryState.draftOpened).length;

  int get totalContactsNotified =>
      smsStatuses.where((s) => s.isSuccessful).length;

  bool get anyChannelSucceeded =>
      totalContactsNotified > 0 ||
      callStatus.isSuccessful ||
      cloudSyncStatus.isSuccessful;
}
