import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import '../constants/app_routes.dart';
import '../main.dart';

/// Manages the persistent lock-screen accessible Medical ID (ICE) notification
/// for paramedics, first responders, and hospital staff.
class MedicalIdNotificationService {
  MedicalIdNotificationService._();

  static const int notificationId = 9991;
  static const String _channelId = 'medical_id_lockscreen_channel';
  static const String _channelName = 'Emergency Medical ID (ICE)';

  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  static bool _isInitialized = false;

  /// Initialize notification plugin for medical ID lock screen access
  static Future<void> initialize() async {
    if (_isInitialized) return;
    const android = AndroidInitializationSettings('@mipmap/ic_launcher');
    const initSettings = InitializationSettings(android: android);

    try {
      await _plugin.initialize(
        initSettings,
        onDidReceiveNotificationResponse: _onNotificationTapped,
      );
      _isInitialized = true;
    } catch (e) {
      debugPrint('⚠️ MedicalIdNotificationService init error: $e');
    }
  }

  /// Handles notification tap, navigating directly to the read-only EmergencyMedicalIdScreen
  static void _onNotificationTapped(NotificationResponse response) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final navState = RakshakConnectApp.navigatorKey.currentState;
      navState?.pushNamed(AppRoutes.emergencyMedicalId);
    });
  }

  /// Displays or updates the persistent low-priority Medical ID lock screen notification
  static Future<void> showMedicalIdNotification({
    required String bloodGroup,
    String? patientName,
  }) async {
    await initialize();

    final androidDetails = AndroidNotificationDetails(
      _channelId,
      _channelName,
      channelDescription:
          'Provides instant lock-screen access to your emergency medical ID for first responders.',
      importance: Importance.low,
      priority: Priority.low,
      ongoing: true,
      autoCancel: false,
      showWhen: false,
      color: const Color(0xFFD32F2F),
      visibility: NotificationVisibility.public, // Crucial for lock screen visibility
      icon: '@mipmap/ic_launcher',
    );

    final notificationDetails = NotificationDetails(android: androidDetails);

    final title = 'Medical ID (ICE) • Blood: ${bloodGroup.isNotEmpty ? bloodGroup : "Not specified"}';
    final body = patientName != null && patientName.isNotEmpty
        ? 'Patient: $patientName • Tap to open for paramedics & first responders'
        : 'Tap to view medical profile & emergency contacts for first responders';

    try {
      await _plugin.show(
        notificationId,
        title,
        body,
        notificationDetails,
      );
    } catch (e) {
      debugPrint('⚠️ MedicalIdNotificationService show error: $e');
    }
  }

  /// Dismisses the persistent lock screen notification
  static Future<void> dismissMedicalIdNotification() async {
    try {
      await _plugin.cancel(notificationId);
    } catch (e) {
      debugPrint('⚠️ MedicalIdNotificationService dismiss error: $e');
    }
  }
}
