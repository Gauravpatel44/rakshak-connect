import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/alert_model.dart';
import 'firestore_service.dart';

/// Metadata-rich queued alert item tracking retry history and backoff
class QueuedAlertItem {
  final AlertModel alert;
  final int attemptCount;
  final DateTime? lastAttempt;
  final DateTime enqueuedAt;

  const QueuedAlertItem({
    required this.alert,
    this.attemptCount = 0,
    this.lastAttempt,
    required this.enqueuedAt,
  });

  bool get shouldAttemptNow {
    if (attemptCount == 0 || lastAttempt == null) return true;
    final minutesSinceLast = DateTime.now().difference(lastAttempt!).inMinutes;

    // Exponential backoff: 0m -> 1m -> 2m -> 5m -> 15m
    if (attemptCount <= 2) return minutesSinceLast >= 1;
    if (attemptCount <= 4) return minutesSinceLast >= 2;
    if (attemptCount <= 6) return minutesSinceLast >= 5;
    return minutesSinceLast >= 15;
  }

  QueuedAlertItem withIncrementedAttempt() {
    return QueuedAlertItem(
      alert: alert,
      attemptCount: attemptCount + 1,
      lastAttempt: DateTime.now(),
      enqueuedAt: enqueuedAt,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'alert': alert.toJsonMap(),
      'attemptCount': attemptCount,
      'lastAttempt': lastAttempt?.toIso8601String(),
      'enqueuedAt': enqueuedAt.toIso8601String(),
    };
  }

  factory QueuedAlertItem.fromMap(Map<String, dynamic> map) {
    AlertModel alert;
    if (map.containsKey('alert') && map['alert'] is Map<String, dynamic>) {
      alert = AlertModel.fromMap(map['alert'] as Map<String, dynamic>, '');
    } else {
      // Legacy backwards-compatibility
      alert = AlertModel.fromMap(map, '');
    }

    return QueuedAlertItem(
      alert: alert,
      attemptCount: (map['attemptCount'] as num?)?.toInt() ?? 0,
      lastAttempt: map['lastAttempt'] != null
          ? DateTime.tryParse(map['lastAttempt'].toString())
          : null,
      enqueuedAt: map['enqueuedAt'] != null
          ? (DateTime.tryParse(map['enqueuedAt'].toString()) ?? DateTime.now())
          : DateTime.now(),
    );
  }

  String toJson() => jsonEncode(toMap());

  factory QueuedAlertItem.fromJson(String source) =>
      QueuedAlertItem.fromMap(jsonDecode(source) as Map<String, dynamic>);
}

/// Handles local caching, exponential backoff retries, and background synchronization of offline SOS alerts
class OfflineQueueService {
  static const String _queueKey = 'pending_offline_alerts_v2';
  static const String _legacyQueueKey = 'pending_offline_alerts';
  static const int _maxRetriesLimit = 15;

  /// Observable pending alerts count for reactive UI synchronization badges
  static final ValueNotifier<int> pendingAlertsCount = ValueNotifier<int>(0);

  static Timer? _autoSyncTimer;
  static bool _isSyncing = false;

  /// Initialize periodic auto-sync worker
  static void initializeAutoSync(FirestoreService firestoreService) {
    refreshPendingCount();

    _autoSyncTimer?.cancel();
    // Periodically checks for and syncs pending offline alerts every 30 seconds
    _autoSyncTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (pendingAlertsCount.value > 0 && !_isSyncing) {
        syncPendingAlerts(firestoreService);
      }
    });
  }

  /// Updates the pending count notifier
  static Future<int> refreshPendingCount() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final list = prefs.getStringList(_queueKey) ??
          prefs.getStringList(_legacyQueueKey) ??
          [];
      pendingAlertsCount.value = list.length;
      return list.length;
    } catch (_) {
      return 0;
    }
  }

  /// Save an alert to local storage when network or Firestore is unavailable
  static Future<void> enqueueOfflineAlert(AlertModel alert) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final list = prefs.getStringList(_queueKey) ?? [];

      final item = QueuedAlertItem(
        alert: alert,
        attemptCount: 0,
        enqueuedAt: DateTime.now(),
      );

      // Deduplicate: avoid re-adding the same alert within 15 seconds
      final isDuplicate = list.any((raw) {
        try {
          final existing = QueuedAlertItem.fromJson(raw);
          return existing.alert.userId == alert.userId &&
              existing.alert.time.difference(alert.time).inSeconds.abs() < 15;
        } catch (_) {
          return false;
        }
      });

      if (!isDuplicate) {
        list.add(item.toJson());
        await prefs.setStringList(_queueKey, list);
        pendingAlertsCount.value = list.length;
        debugPrint(
            '📡 OfflineQueueService: Alert safely enqueued locally (${list.length} pending).');
      }
    } catch (e) {
      debugPrint('⚠️ OfflineQueueService: Failed to cache offline alert: $e');
    }
  }

  /// Get all pending offline alerts
  static Future<List<AlertModel>> getPendingAlerts() async {
    try {
      final items = await _getRawQueueItems();
      return items.map((i) => i.alert).toList();
    } catch (_) {
      return [];
    }
  }

  static Future<List<QueuedAlertItem>> _getRawQueueItems() async {
    final prefs = await SharedPreferences.getInstance();
    final list = prefs.getStringList(_queueKey) ?? [];

    // Check legacy queue if v2 is empty
    if (list.isEmpty) {
      final legacyList = prefs.getStringList(_legacyQueueKey) ?? [];
      if (legacyList.isNotEmpty) {
        final migrated = <QueuedAlertItem>[];
        for (final raw in legacyList) {
          try {
            final map = jsonDecode(raw) as Map<String, dynamic>;
            final alert = AlertModel.fromMap(map, '');
            migrated.add(QueuedAlertItem(
              alert: alert,
              enqueuedAt: alert.time,
            ));
          } catch (_) {}
        }
        await prefs.remove(_legacyQueueKey);
        await prefs.setStringList(
            _queueKey, migrated.map((m) => m.toJson()).toList());
        return migrated;
      }
    }

    final items = <QueuedAlertItem>[];
    for (final raw in list) {
      try {
        items.add(QueuedAlertItem.fromJson(raw));
      } catch (_) {}
    }
    return items;
  }

  /// Sync all pending offline alerts to Firestore with backoff and retry tracking
  static Future<int> syncPendingAlerts(FirestoreService firestoreService) async {
    if (_isSyncing) return 0;
    _isSyncing = true;

    try {
      final prefs = await SharedPreferences.getInstance();
      final items = await _getRawQueueItems();
      if (items.isEmpty) {
        pendingAlertsCount.value = 0;
        return 0;
      }

      int syncedCount = 0;
      final remaining = <QueuedAlertItem>[];

      for (final item in items) {
        if (!item.shouldAttemptNow) {
          remaining.add(item);
          continue;
        }

        try {
          await firestoreService.saveAlert(item.alert);
          syncedCount++;
        } catch (_) {
          final updated = item.withIncrementedAttempt();
          // Drop if exceeded retry threshold to prevent poisoning queue
          if (updated.attemptCount < _maxRetriesLimit) {
            remaining.add(updated);
          } else {
            debugPrint(
                '⚠️ OfflineQueueService: Dropping alert after $_maxRetriesLimit failed attempts.');
          }
        }
      }

      await prefs.setStringList(
        _queueKey,
        remaining.map((r) => r.toJson()).toList(),
      );
      pendingAlertsCount.value = remaining.length;

      if (syncedCount > 0) {
        debugPrint(
            '✅ OfflineQueueService: Synced $syncedCount offline alert(s) to Firestore (${remaining.length} remaining).');
      }
      return syncedCount;
    } catch (e) {
      debugPrint('⚠️ OfflineQueueService: Sync loop error: $e');
      return 0;
    } finally {
      _isSyncing = false;
    }
  }

  /// Clear all offline queued items
  static Future<void> clearQueue() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_queueKey);
      await prefs.remove(_legacyQueueKey);
      pendingAlertsCount.value = 0;
    } catch (_) {}
  }

  static void dispose() {
    _autoSyncTimer?.cancel();
    _autoSyncTimer = null;
  }
}
