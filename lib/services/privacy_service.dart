import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'audio_recorder_service.dart';
import 'breadcrumb_storage_service.dart';

/// Central service managing user privacy preferences, data sovereignty controls,
/// and automatic data retention policies for Rakshak Connect.
class PrivacyService {
  static final PrivacyService _instance = PrivacyService._internal();
  factory PrivacyService() => _instance;
  PrivacyService._internal();

  static const String _keyAudioEnabled = 'privacy_audio_enabled';
  static const String _keyCloudSyncEnabled = 'privacy_cloud_sync_enabled';
  static const String _keyMedicalIdPublic = 'privacy_medical_id_public';
  static const String _keyAudioRetentionDays = 'privacy_audio_retention_days';
  static const String _keyLocationRetentionDays = 'privacy_location_retention_days';
  static const String _keyAnalyticsEnabled = 'privacy_analytics_enabled';

  SharedPreferences? _prefs;

  /// Ensure SharedPreferences is loaded
  Future<SharedPreferences> _getPrefs() async {
    _prefs ??= await SharedPreferences.getInstance();
    return _prefs!;
  }

  // ── Getters ─────────────────────────────────────────────────────────────

  /// Whether 20s ambient audio recording is enabled during SOS alerts
  Future<bool> getEmergencyAudioEnabled() async {
    final p = await _getPrefs();
    return p.getBool(_keyAudioEnabled) ?? true;
  }

  /// Synchronous cached getter (defaults to true if prefs not yet initialized)
  bool get emergencyAudioEnabledSync {
    return _prefs?.getBool(_keyAudioEnabled) ?? true;
  }

  /// Whether emergency alerts should sync to Firebase Firestore (cloud)
  /// or operate 100% offline & local
  Future<bool> getCloudSyncEnabled() async {
    final p = await _getPrefs();
    return p.getBool(_keyCloudSyncEnabled) ?? true;
  }

  bool get cloudSyncEnabledSync {
    return _prefs?.getBool(_keyCloudSyncEnabled) ?? true;
  }

  /// Whether Medical ID card is accessible from lock screen by first responders
  Future<bool> getIsMedicalIdPublic() async {
    final p = await _getPrefs();
    return p.getBool(_keyMedicalIdPublic) ?? true;
  }

  bool get isMedicalIdPublicSync {
    return _prefs?.getBool(_keyMedicalIdPublic) ?? true;
  }

  /// Number of days to retain ambient emergency audio files before auto-purge (default: 7)
  Future<int> getAudioRetentionDays() async {
    final p = await _getPrefs();
    return p.getInt(_keyAudioRetentionDays) ?? 7;
  }

  int get audioRetentionDaysSync {
    return _prefs?.getInt(_keyAudioRetentionDays) ?? 7;
  }

  /// Number of days to retain GPS breadcrumb trail before auto-purge (default: 14)
  Future<int> getLocationRetentionDays() async {
    final p = await _getPrefs();
    return p.getInt(_keyLocationRetentionDays) ?? 14;
  }

  int get locationRetentionDaysSync {
    return _prefs?.getInt(_keyLocationRetentionDays) ?? 14;
  }

  /// Whether anonymous diagnostic analytics are enabled (default: false)
  Future<bool> getAnalyticsEnabled() async {
    final p = await _getPrefs();
    return p.getBool(_keyAnalyticsEnabled) ?? false;
  }

  // ── Setters ─────────────────────────────────────────────────────────────

  Future<void> setEmergencyAudioEnabled(bool value) async {
    final p = await _getPrefs();
    await p.setBool(_keyAudioEnabled, value);
  }

  Future<void> setCloudSyncEnabled(bool value) async {
    final p = await _getPrefs();
    await p.setBool(_keyCloudSyncEnabled, value);
  }

  Future<void> setIsMedicalIdPublic(bool value) async {
    final p = await _getPrefs();
    await p.setBool(_keyMedicalIdPublic, value);
  }

  Future<void> setAudioRetentionDays(int days) async {
    final p = await _getPrefs();
    await p.setInt(_keyAudioRetentionDays, days);
  }

  Future<void> setLocationRetentionDays(int days) async {
    final p = await _getPrefs();
    await p.setInt(_keyLocationRetentionDays, days);
  }

  Future<void> setAnalyticsEnabled(bool value) async {
    final p = await _getPrefs();
    await p.setBool(_keyAnalyticsEnabled, value);
  }

  // ── Auto-Retention Maintenance & Disk Cleanup ───────────────────────────

  /// Purges expired data based on active user retention preferences.
  /// Intended to be called on app startup in the background.
  Future<void> purgeExpiredData() async {
    try {
      final audioDays = await getAudioRetentionDays();
      final locationDays = await getLocationRetentionDays();

      debugPrint('🧹 PrivacyService: Running automatic retention maintenance (Audio: $audioDays d, Location: $locationDays d)...');

      // 1. Purge expired audio
      final deletedRecordings = await AudioRecorderService.cleanOldRecordings(
        retentionDays: audioDays,
      );
      if (deletedRecordings > 0) {
        debugPrint('🧹 PrivacyService: Purged $deletedRecordings expired audio recording(s).');
      }

      // 2. Purge expired breadcrumb trail
      await BreadcrumbStorageService().pruneOldPoints(
        retentionDays: locationDays,
      );
    } catch (e) {
      debugPrint('⚠️ PrivacyService: Retention maintenance error: $e');
    }
  }

  /// Calculates storage metrics for audio recordings and breadcrumb trails
  Future<Map<String, dynamic>> getStorageMetrics() async {
    int audioBytes = 0;
    int audioCount = 0;
    int trailBytes = 0;
    int trailCount = 0;

    try {
      final dir = await getApplicationDocumentsDirectory();
      if (await dir.exists()) {
        final files = dir.listSync();
        for (final f in files) {
          if (f is File && f.path.contains('emergency_audio_') && f.path.endsWith('.m4a')) {
            audioCount++;
            audioBytes += await f.length();
          }
        }
      }
    } catch (_) {}

    try {
      trailBytes = await BreadcrumbStorageService().getTrailStorageBytes();
      final trail = await BreadcrumbStorageService().loadSavedTrail();
      trailCount = trail.length;
    } catch (_) {}

    return {
      'audioBytes': audioBytes,
      'audioCount': audioCount,
      'trailBytes': trailBytes,
      'trailCount': trailCount,
    };
  }

  /// Formats byte count to human-readable string (e.g. 1.2 MB or 45 KB)
  static String formatBytes(int bytes) {
    if (bytes <= 0) return '0 B';
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) {
      return '${(bytes / 1024).toStringAsFixed(1)} KB';
    }
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
}
