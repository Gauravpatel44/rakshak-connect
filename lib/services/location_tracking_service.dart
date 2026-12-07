import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/breadcrumb_model.dart';
import 'breadcrumb_storage_service.dart';

/// Tracking accuracy and interval profiles
enum TrackingProfile {
  /// Everyday live map monitoring: battery-friendly (15m filter, 8s interval)
  normal,

  /// Active emergency SOS: maximum precision with native Android foreground service & wakelock
  activeSos,
}

/// Service to handle continuous background-aware GPS breadcrumb tracking and cloud sync
class LocationTrackingService {
  static const String _legacyBreadcrumbsKey = 'persisted_breadcrumbs';
  static const String _legacyTotalDistanceKey = 'persisted_total_distance';
  static const int _maxBreadcrumbsLimit = 1000;

  final FirebaseFirestore? _firestoreInstance;
  FirebaseFirestore get _firestore =>
      _firestoreInstance ?? FirebaseFirestore.instance;
  final BreadcrumbStorageService _storageService = BreadcrumbStorageService();
  StreamSubscription<Position>? _positionSub;

  LocationTrackingService({FirebaseFirestore? firestore})
      : _firestoreInstance = firestore;

  final List<BreadcrumbModel> _breadcrumbs = [];
  double _totalDistanceMeters = 0.0;
  bool _isTracking = false;
  TrackingProfile _currentProfile = TrackingProfile.normal;

  bool get isTracking => _isTracking;
  TrackingProfile get currentProfile => _currentProfile;
  List<BreadcrumbModel> get breadcrumbs => List.unmodifiable(_breadcrumbs);
  double get totalDistanceMeters => _totalDistanceMeters;

  /// Initialize in-memory state with restored trail from local storage
  void initializeWithSavedTrail(
      List<BreadcrumbModel> trail, double totalDistance) {
    _breadcrumbs.clear();
    _breadcrumbs.addAll(trail);
    _totalDistanceMeters = totalDistance;
  }

  /// Add the initial GPS fix as the first breadcrumb and persist
  Future<void> addInitialBreadcrumb(BreadcrumbModel point) async {
    if (_breadcrumbs.isEmpty) {
      _breadcrumbs.add(point);
      await _storageService.appendPoint(point, _totalDistanceMeters);
    }
  }

  DateTime? _lastCloudSyncTime;
  double _lastSavedDistanceMeters = 0.0;

  /// Start streaming GPS breadcrumbs with profile-aware settings and background foreground service
  void startTracking({
    required String userId,
    String? alertId,
    TrackingProfile profile = TrackingProfile.normal,
    required void Function(BreadcrumbModel point, double totalDistance) onNewPoint,
    void Function(String error)? onError,
  }) {
    if (_isTracking && _currentProfile == profile) return;
    _isTracking = true;
    _currentProfile = profile;
    _lastCloudSyncTime = null;
    _lastSavedDistanceMeters = _totalDistanceMeters;

    _positionSub?.cancel();

    late final LocationSettings locationSettings;
    if (defaultTargetPlatform == TargetPlatform.android) {
      if (profile == TrackingProfile.activeSos) {
        // High-urgency SOS mode: 3m displacement, 2s interval, Android Foreground Service with wakelock
        locationSettings = AndroidSettings(
          accuracy: LocationAccuracy.bestForNavigation,
          distanceFilter: 3,
          intervalDuration: const Duration(seconds: 2),
          foregroundNotificationConfig: const ForegroundNotificationConfig(
            notificationTitle: 'Rakshak Connect Active Protection',
            notificationText: 'Emergency background location tracking is active',
            enableWakeLock: true,
            setOngoing: true,
          ),
        );
      } else {
        // Normal viewing mode: 15m displacement, 8s interval (conserves battery)
        locationSettings = AndroidSettings(
          accuracy: LocationAccuracy.high,
          distanceFilter: 15,
          intervalDuration: const Duration(seconds: 8),
        );
      }
    } else if (defaultTargetPlatform == TargetPlatform.iOS ||
        defaultTargetPlatform == TargetPlatform.macOS) {
      locationSettings = AppleSettings(
        accuracy: profile == TrackingProfile.activeSos
            ? LocationAccuracy.bestForNavigation
            : LocationAccuracy.high,
        distanceFilter: profile == TrackingProfile.activeSos ? 3 : 15,
        activityType: ActivityType.fitness,
        pauseLocationUpdatesAutomatically: false,
      );
    } else {
      locationSettings = LocationSettings(
        accuracy: profile == TrackingProfile.activeSos
            ? LocationAccuracy.high
            : LocationAccuracy.medium,
        distanceFilter: profile == TrackingProfile.activeSos ? 3 : 15,
      );
    }

    _positionSub = Geolocator.getPositionStream(
      locationSettings: locationSettings,
    ).listen(
      (position) {
        final newPoint = BreadcrumbModel(
          latitude: position.latitude,
          longitude: position.longitude,
          altitude: position.altitude,
          speed: position.speed,
          heading: position.heading,
          accuracy: position.accuracy,
          timestamp: DateTime.now(),
        );

        // Calculate distance increment
        if (_breadcrumbs.isNotEmpty) {
          final last = _breadcrumbs.last;
          final dist = Geolocator.distanceBetween(
            last.latitude,
            last.longitude,
            newPoint.latitude,
            newPoint.longitude,
          );
          _totalDistanceMeters += dist;
        }

        _breadcrumbs.add(newPoint);
        if (_breadcrumbs.length > _maxBreadcrumbsLimit) {
          _breadcrumbs.removeAt(0);
        }

        // Real-time live UI update (fluid on every fix)
        onNewPoint(newPoint, _totalDistanceMeters);

        // Fast streaming append to dedicated local file store
        _storageService.appendPoint(newPoint, _totalDistanceMeters);

        // Throttled cloud sync: write to Firestore every 15s or 25m delta (protects quota)
        final now = DateTime.now();
        final distanceDelta =
            (_totalDistanceMeters - _lastSavedDistanceMeters).abs();
        if (_lastCloudSyncTime == null ||
            now.difference(_lastCloudSyncTime!).inSeconds >= 15 ||
            distanceDelta >= 25.0) {
          _lastCloudSyncTime = now;
          _lastSavedDistanceMeters = _totalDistanceMeters;
          _syncBreadcrumbToFirestore(userId, alertId, newPoint);
        }
      },
      onError: (err) {
        debugPrint('⚠️ LocationTrackingService: GPS Stream Error: $err');
        if (onError != null) onError(err.toString());
      },
    );
  }

  /// Stop tracking and cancel GPS subscription
  void stopTracking() {
    _isTracking = false;
    _positionSub?.cancel();
    _positionSub = null;
    saveTrailLocally();
  }

  /// Save full breadcrumbs trail to dedicated persistent storage
  Future<void> saveTrailLocally() async {
    final toSave = _breadcrumbs.length > _maxBreadcrumbsLimit
        ? _breadcrumbs.sublist(_breadcrumbs.length - _maxBreadcrumbsLimit)
        : _breadcrumbs;
    await _storageService.saveFullTrail(toSave);
  }

  /// Load persisted breadcrumbs from dedicated storage (with legacy SharedPreferences migration fallback)
  Future<List<BreadcrumbModel>> loadSavedTrail() async {
    final trail = await _storageService.loadSavedTrail();
    if (trail.isNotEmpty) return trail;

    // Check for legacy SharedPreferences trail and migrate if found
    try {
      final prefs = await SharedPreferences.getInstance();
      final legacyList = prefs.getStringList(_legacyBreadcrumbsKey);
      if (legacyList != null && legacyList.isNotEmpty) {
        final migrated =
            legacyList.map((s) => BreadcrumbModel.fromJson(s)).toList();
        await _storageService.saveFullTrail(migrated);
        await prefs.remove(_legacyBreadcrumbsKey);
        return migrated;
      }
    } catch (_) {}

    return [];
  }

  /// Load persisted cumulative distance from dedicated storage or legacy prefs
  Future<double> loadSavedDistance() async {
    final dist = await _storageService.loadSavedTotalDistance();
    if (dist > 0.0) return dist;

    try {
      final prefs = await SharedPreferences.getInstance();
      final legacyDist = prefs.getDouble(_legacyTotalDistanceKey) ?? 0.0;
      if (legacyDist > 0.0) {
        await prefs.remove(_legacyTotalDistanceKey);
        return legacyDist;
      }
    } catch (_) {}

    return 0.0;
  }

  /// Clear both local in-memory trail and persistent storage
  Future<void> clearTrail() async {
    _breadcrumbs.clear();
    _totalDistanceMeters = 0.0;
    await _storageService.clearTrail();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_legacyBreadcrumbsKey);
      await prefs.remove(_legacyTotalDistanceKey);
    } catch (_) {}
  }

  /// Push individual breadcrumb to Firestore in background
  Future<void> _syncBreadcrumbToFirestore(
    String userId,
    String? alertId,
    BreadcrumbModel point,
  ) async {
    try {
      if (userId.isEmpty) return;

      // 1. Update latest live location on user profile for instant lookup
      await _firestore.collection('users').doc(userId).set({
        'lastKnownLocation': {
          'latitude': point.latitude,
          'longitude': point.longitude,
          'speed': point.speed,
          'heading': point.heading,
          'accuracy': point.accuracy,
          'updatedAt': FieldValue.serverTimestamp(),
        }
      }, SetOptions(merge: true));

      // 2. If an active SOS alert ID is provided, record to emergency_alerts breadcrumb subcollection
      if (alertId != null && alertId.isNotEmpty) {
        await _firestore
            .collection('emergency_alerts')
            .doc(alertId)
            .collection('breadcrumbs')
            .add(point.toMap());
      }
    } catch (e) {
      debugPrint('📡 LocationTrackingService: Cloud sync failed: $e');
    }
  }

  /// Stream breadcrumbs for a given active alert from Firestore (for emergency contacts)
  Stream<List<BreadcrumbModel>> streamAlertBreadcrumbs(String alertId) {
    return _firestore
        .collection('emergency_alerts')
        .doc(alertId)
        .collection('breadcrumbs')
        .orderBy('timestamp', descending: false)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => BreadcrumbModel.fromMap(doc.data()))
            .toList());
  }

  void dispose() {
    stopTracking();
  }
}
