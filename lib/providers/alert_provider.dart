import 'dart:async';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import '../models/alert_model.dart';
import '../models/contact_model.dart';
import '../models/sos_dispatch_result.dart';
import '../services/audio_recorder_service.dart';
import '../services/firestore_service.dart';
import '../services/offline_queue_service.dart';
import '../services/sos_coordinator.dart';

/// Enum for SOS trigger states with granular progress stages
enum SosState {
  idle,
  confirming,
  sending,
  acquiringLocation,
  savingLocally,
  dispatchingChannels,
  callingEmergency,
  success,
  partialSuccess,
  failed,
}

/// Manages SOS alert UI state, offline emergency fallback, audio recording, and alert history
class AlertProvider extends ChangeNotifier {
  final SosCoordinator _coordinator;
  final FirestoreService _firestoreService;

  AlertProvider({
    SosCoordinator? coordinator,
    FirestoreService? firestoreService,
  })  : _coordinator = coordinator ?? SosCoordinator(),
        _firestoreService = firestoreService ?? FirestoreService();

  SosState _sosState = SosState.idle;
  List<AlertModel> _alerts = [];
  String? _error;
  Position? _lastPosition;
  bool _isOfflineMode = false;
  String? _lastRecordedAudioPath;
  SosDispatchResult? _activeDispatchResult;

  // Filter state
  AlertStatusFilter _statusFilter = AlertStatusFilter.all;
  AlertDateFilter _dateFilter = AlertDateFilter.allTime;

  // Cancellation flag so an in-flight SOS can be aborted
  bool _cancelled = false;

  // Reference to the stream subscription so we can cancel it
  StreamSubscription<List<AlertModel>>? _alertsSub;

  // ── Getters ───────────────────────────────────────
  SosState get sosState => _sosState;
  List<AlertModel> get alerts => _alerts;
  String? get error => _error;
  Position? get lastPosition => _lastPosition;
  String? get lastRecordedAudioPath => _lastRecordedAudioPath;
  bool get isSending =>
      _sosState == SosState.sending ||
      _sosState == SosState.acquiringLocation ||
      _sosState == SosState.savingLocally ||
      _sosState == SosState.dispatchingChannels ||
      _sosState == SosState.callingEmergency;
  bool get isOfflineMode => _isOfflineMode;
  SosDispatchResult? get activeDispatchResult => _activeDispatchResult;

  // Filter getters
  AlertStatusFilter get statusFilter => _statusFilter;
  AlertDateFilter get dateFilter => _dateFilter;
  bool get hasActiveFilter =>
      _statusFilter != AlertStatusFilter.all ||
      _dateFilter != AlertDateFilter.allTime;

  /// Returns alerts filtered by active status and date filters
  List<AlertModel> get filteredAlerts {
    return _alerts.where((alert) {
      // 1. Status Filter
      if (_statusFilter == AlertStatusFilter.success &&
          alert.status != AlertStatus.success) {
        return false;
      }
      if (_statusFilter == AlertStatusFilter.failed &&
          alert.status != AlertStatus.failed) {
        return false;
      }
      if (_statusFilter == AlertStatusFilter.sending &&
          alert.status != AlertStatus.sending) {
        return false;
      }

      // 2. Date Filter
      final now = DateTime.now();
      final todayStart = DateTime(now.year, now.month, now.day);
      final alertDate = alert.time;

      if (_dateFilter == AlertDateFilter.today) {
        if (alertDate.isBefore(todayStart)) return false;
      } else if (_dateFilter == AlertDateFilter.thisWeek) {
        final weekAgo = todayStart.subtract(const Duration(days: 7));
        if (alertDate.isBefore(weekAgo)) return false;
      } else if (_dateFilter == AlertDateFilter.thisMonth) {
        final monthStart = DateTime(now.year, now.month, 1);
        if (alertDate.isBefore(monthStart)) return false;
      }

      return true;
    }).toList();
  }

  // ── Filter Actions ────────────────────────────────

  void setStatusFilter(AlertStatusFilter filter) {
    if (_statusFilter == filter) return;
    _statusFilter = filter;
    notifyListeners();
  }

  void setDateFilter(AlertDateFilter filter) {
    if (_dateFilter == filter) return;
    _dateFilter = filter;
    notifyListeners();
  }

  void setFilters({AlertStatusFilter? status, AlertDateFilter? date}) {
    bool changed = false;
    if (status != null && _statusFilter != status) {
      _statusFilter = status;
      changed = true;
    }
    if (date != null && _dateFilter != date) {
      _dateFilter = date;
      changed = true;
    }
    if (changed) notifyListeners();
  }

  void clearFilters() {
    if (!hasActiveFilter) return;
    _statusFilter = AlertStatusFilter.all;
    _dateFilter = AlertDateFilter.allTime;
    notifyListeners();
  }

  // ── Trigger SOS (Multi-Channel Granular Dispatch) ──────

  /// Initiates emergency SOS flow by delegating orchestration to [SosCoordinator]
  /// and translating stage callbacks into reactive UI state.
  Future<void> triggerSOS({
    required String userId,
    required String userName,
    required List<ContactModel> contacts,
    String? emergencyPhoneNumber,
  }) async {
    if (contacts.isEmpty) {
      _error = 'No emergency contacts found. Please add contacts first.';
      _setSosState(SosState.failed);
      return;
    }

    _cancelled = false;
    _isOfflineMode = false;
    _activeDispatchResult = null;
    _error = null;

    final result = await _coordinator.executeSosDispatch(
      userId: userId,
      userName: userName,
      contacts: contacts,
      emergencyPhoneNumber: emergencyPhoneNumber,
      onStageChanged: (stage) {
        if (!_cancelled) _setSosState(stage);
      },
      isCancelled: () => _cancelled,
      onAudioRecorded: (path) => _lastRecordedAudioPath = path,
      onLocationAcquired: (fix) {
        if (fix.hasCoordinates) {
          _lastPosition = Position(
            latitude: fix.latitude!,
            longitude: fix.longitude!,
            timestamp: fix.timestamp ?? DateTime.now(),
            accuracy: fix.accuracyMeters ?? 0.0,
            altitude: 0.0,
            altitudeAccuracy: 0.0,
            heading: 0.0,
            headingAccuracy: 0.0,
            speed: 0.0,
            speedAccuracy: 0.0,
          );
        }
      },
    );

    _activeDispatchResult = result;
    _isOfflineMode =
        result.cloudSyncStatus.state == CloudSyncState.queuedOffline ||
            result.cloudSyncStatus.state == CloudSyncState.skippedPrivacy;

    if (!_cancelled) {
      if (result.overallStatus == SosOverallStatus.success) {
        _setSosState(SosState.success);
      } else if (result.overallStatus == SosOverallStatus.partialSuccess) {
        _setSosState(SosState.partialSuccess);
      } else {
        _error = 'Emergency alert dispatch failed on all channels';
        _setSosState(SosState.failed);
      }
    }
  }

  // ── Load Alert History & Auto-Sync Offline Alerts ────────────

  void loadAlerts(String userId) {
    OfflineQueueService.syncPendingAlerts(_firestoreService).then((syncedCount) {
      if (syncedCount > 0) {
        notifyListeners();
      }
    });

    _alertsSub?.cancel();
    _alertsSub = _firestoreService.streamAlerts(userId).listen(
      (alerts) {
        _alerts = alerts;
        notifyListeners();
      },
      onError: (e) {
        _error = e.toString();
        notifyListeners();
      },
    );
  }

  /// Delete a single alert from Firestore, local list, and wipe its audio recording
  Future<bool> deleteAlert(String alertId, {String? audioPath}) async {
    try {
      if (audioPath != null && audioPath.isNotEmpty) {
        await AudioRecorderService.deleteAudioFile(audioPath);
      }
      if (alertId.isNotEmpty) {
        await _firestoreService.deleteAlert(alertId);
      }
      _alerts.removeWhere((a) => a.alertId == alertId);
      notifyListeners();
      return true;
    } catch (e) {
      debugPrint('⚠️ AlertProvider: Error deleting alert: $e');
      _error = 'Failed to delete alert: $e';
      notifyListeners();
      return false;
    }
  }

  /// Wipe all alert history for the user from Firestore and local storage
  Future<bool> clearAllAlerts(String userId) async {
    try {
      // 1. Delete associated local audio files
      for (final a in _alerts) {
        if (a.hasAudio) {
          await AudioRecorderService.deleteAudioFile(a.audioPath);
        }
      }
      // 2. Wipe from Firestore
      await _firestoreService.clearUserAlertHistory(userId);
      // 3. Clear local list
      _alerts.clear();
      notifyListeners();
      return true;
    } catch (e) {
      debugPrint('⚠️ AlertProvider: Error clearing alerts: $e');
      _error = 'Failed to clear alert history: $e';
      notifyListeners();
      return false;
    }
  }

  // ── Helpers ───────────────────────────────────────

  void resetSosState() {
    _cancelled = false;
    _isOfflineMode = false;
    _activeDispatchResult = null;
    _setSosState(SosState.idle);
    _error = null;
  }

  void cancelSOS() {
    _cancelled = true;
    _isOfflineMode = false;
    _activeDispatchResult = null;
    _coordinator.cancelRecording();
    _sosState = SosState.idle;
    _error = null;
    notifyListeners();
  }

  void _setSosState(SosState state) {
    _sosState = state;
    notifyListeners();
  }

  void reset() {
    _sosState = SosState.idle;
    _alerts = [];
    _statusFilter = AlertStatusFilter.all;
    _dateFilter = AlertDateFilter.allTime;
    _error = null;
    _lastPosition = null;
    _cancelled = false;
    _isOfflineMode = false;
    _activeDispatchResult = null;
    _coordinator.cancelRecording();
    notifyListeners();
  }

  @override
  void dispose() {
    _coordinator.dispose();
    _alertsSub?.cancel();
    super.dispose();
  }
}
