import 'package:flutter_test/flutter_test.dart';
import 'package:sos_app/models/alert_model.dart';
import 'package:sos_app/services/offline_queue_service.dart';

void main() {
  group('QueuedAlertItem Resilience & Backoff Tests', () {
    final sampleAlert = AlertModel(
      alertId: 'offline-alert-001',
      userId: 'user-xyz',
      latitude: 28.6139,
      longitude: 77.2090,
      time: DateTime.now(),
      status: AlertStatus.sending,
      contactsNotified: 3,
      batteryLevel: 45,
      locationType: 'liveGps',
    );

    test('Initial QueuedAlertItem attempts immediately', () {
      final item = QueuedAlertItem(
        alert: sampleAlert,
        attemptCount: 0,
        enqueuedAt: DateTime.now(),
      );

      expect(item.shouldAttemptNow, isTrue);
      expect(item.attemptCount, 0);
      expect(item.lastAttempt, isNull);
    });

    test('Exponential backoff suppresses rapid retries', () {
      final now = DateTime.now();

      // Attempt 1: Just failed 10 seconds ago -> should NOT attempt now
      final failedRecently = QueuedAlertItem(
        alert: sampleAlert,
        attemptCount: 1,
        lastAttempt: now.subtract(const Duration(seconds: 10)),
        enqueuedAt: now.subtract(const Duration(minutes: 5)),
      );
      expect(failedRecently.shouldAttemptNow, isFalse);

      // Attempt 1: Failed 70 seconds ago -> SHOULD attempt now (>= 1m)
      final failed1MinAgo = QueuedAlertItem(
        alert: sampleAlert,
        attemptCount: 1,
        lastAttempt: now.subtract(const Duration(seconds: 70)),
        enqueuedAt: now.subtract(const Duration(minutes: 5)),
      );
      expect(failed1MinAgo.shouldAttemptNow, isTrue);

      // Attempt 3: Failed 1 minute ago -> should NOT attempt (requires >= 2m)
      final failed3rd1MinAgo = QueuedAlertItem(
        alert: sampleAlert,
        attemptCount: 3,
        lastAttempt: now.subtract(const Duration(minutes: 1)),
        enqueuedAt: now.subtract(const Duration(minutes: 10)),
      );
      expect(failed3rd1MinAgo.shouldAttemptNow, isFalse);

      // Attempt 3: Failed 3 minutes ago -> SHOULD attempt (>= 2m)
      final failed3rd3MinAgo = QueuedAlertItem(
        alert: sampleAlert,
        attemptCount: 3,
        lastAttempt: now.subtract(const Duration(minutes: 3)),
        enqueuedAt: now.subtract(const Duration(minutes: 10)),
      );
      expect(failed3rd3MinAgo.shouldAttemptNow, isTrue);
    });

    test('Serializes to and from JSON map cleanly with metadata', () {
      final original = QueuedAlertItem(
        alert: sampleAlert,
        attemptCount: 2,
        lastAttempt: DateTime.now().subtract(const Duration(minutes: 4)),
        enqueuedAt: DateTime.now().subtract(const Duration(minutes: 10)),
      );

      final jsonStr = original.toJson();
      final restored = QueuedAlertItem.fromJson(jsonStr);

      expect(restored.alert.userId, sampleAlert.userId);
      expect(restored.alert.latitude, closeTo(sampleAlert.latitude, 0.001));
      expect(restored.alert.batteryLevel, 45);
      expect(restored.alert.locationType, 'liveGps');
      expect(restored.attemptCount, 2);
      expect(restored.lastAttempt, isNotNull);
    });

    test('withIncrementedAttempt updates counters properly', () {
      final item = QueuedAlertItem(
        alert: sampleAlert,
        attemptCount: 1,
        enqueuedAt: DateTime.now(),
      );

      final next = item.withIncrementedAttempt();
      expect(next.attemptCount, 2);
      expect(next.lastAttempt, isNotNull);
      expect(next.alert.alertId, sampleAlert.alertId);
    });
  });
}
