import 'package:flutter/material.dart';

/// Permission category metadata for prominent disclosure
enum EmergencyPermissionType {
  location,
  sms,
  phoneCall,
  microphone,
  notifications,
}

/// Educational prominent disclosure modal meeting Google Play Store policy guidelines
class PermissionDisclosureDialog extends StatelessWidget {
  final EmergencyPermissionType type;
  final VoidCallback onProceed;
  final VoidCallback onCancel;

  const PermissionDisclosureDialog({
    super.key,
    required this.type,
    required this.onProceed,
    required this.onCancel,
  });

  IconData get _icon {
    switch (type) {
      case EmergencyPermissionType.location:
        return Icons.location_on_rounded;
      case EmergencyPermissionType.sms:
        return Icons.sms_rounded;
      case EmergencyPermissionType.phoneCall:
        return Icons.phone_in_talk_rounded;
      case EmergencyPermissionType.microphone:
        return Icons.mic_rounded;
      case EmergencyPermissionType.notifications:
        return Icons.notifications_active_rounded;
    }
  }

  Color get _color {
    switch (type) {
      case EmergencyPermissionType.location:
        return const Color(0xFF1976D2);
      case EmergencyPermissionType.sms:
        return const Color(0xFFE65100);
      case EmergencyPermissionType.phoneCall:
        return const Color(0xFF388E3C);
      case EmergencyPermissionType.microphone:
        return const Color(0xFFD32F2F);
      case EmergencyPermissionType.notifications:
        return const Color(0xFF7B1FA2);
    }
  }

  String get _title {
    switch (type) {
      case EmergencyPermissionType.location:
        return 'Location Permission Disclosure';
      case EmergencyPermissionType.sms:
        return 'Direct SMS Permission Disclosure';
      case EmergencyPermissionType.phoneCall:
        return 'Emergency Phone Call Disclosure';
      case EmergencyPermissionType.microphone:
        return 'Ambient Audio Recording Disclosure';
      case EmergencyPermissionType.notifications:
        return 'Emergency Notifications Disclosure';
    }
  }

  String get _primaryPurpose {
    switch (type) {
      case EmergencyPermissionType.location:
        return 'Rakshak Connect collects location data to attach your precise GPS coordinates to emergency SOS distress messages and enable live route navigation to nearby police and hospitals, even when the app is running in the background during an active emergency.';
      case EmergencyPermissionType.sms:
        return 'Rakshak Connect uses SMS permission to transmit real-time emergency distress alerts directly to your trusted contacts in the background when you activate the SOS alarm or panic button.';
      case EmergencyPermissionType.phoneCall:
        return 'Rakshak Connect uses phone call permission to immediately dial your primary emergency responder or national emergency services (112) when an SOS alert is triggered.';
      case EmergencyPermissionType.microphone:
        return 'Rakshak Connect accesses the microphone strictly to capture a 20-second ambient audio recording as emergency evidence when SOS is activated. This can be completely disabled in Privacy Settings.';
      case EmergencyPermissionType.notifications:
        return 'Rakshak Connect uses notification permissions to display active SOS tracking status and provide lock-screen Medical ID access for first responders.';
    }
  }

  List<String> get _bulletPoints {
    switch (type) {
      case EmergencyPermissionType.location:
        return [
          'Acquires coordinates only when SOS is active or you view the map',
          'Generates Google Maps distress links for trusted contacts',
          'Never used for commercial tracking or background ad profiling',
        ];
      case EmergencyPermissionType.sms:
        return [
          'Sends alerts silently when network or internet is unavailable',
          'Transmits only to emergency contacts explicitly chosen by you',
          'Standard carrier SMS rates may apply depending on your plan',
        ];
      case EmergencyPermissionType.phoneCall:
        return [
          'Dials your designated Primary Responder first',
          'Falls back to emergency helpline 112 if contacts are unreachable',
          'Initiated only upon SOS confirmation or manual call action',
        ];
      case EmergencyPermissionType.microphone:
        return [
          'Records 20 seconds of ambient background sound during active SOS',
          'Stored locally and subject to automated 7-day data retention',
          'Can be permanently toggled off in Privacy & Data Settings',
        ];
      case EmergencyPermissionType.notifications:
        return [
          'Displays active GPS tracking foreground service banner',
          'Enables lock-screen Medical ID access for paramedics',
          'Alerts you to nearby emergency safety advisories',
        ];
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: _color.withAlpha(isDark ? 40 : 25),
              shape: BoxShape.circle,
            ),
            child: Icon(_icon, color: _color, size: 24),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              _title,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: _color.withAlpha(isDark ? 25 : 15),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: _color.withAlpha(60)),
              ),
              child: Text(
                _primaryPurpose,
                style: const TextStyle(fontSize: 12.5, height: 1.4),
              ),
            ),
            const SizedBox(height: 14),
            const Text(
              'How this permission is used:',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.grey),
            ),
            const SizedBox(height: 6),
            ..._bulletPoints.map((pt) => Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.check_circle_rounded, size: 15, color: _color),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          pt,
                          style: const TextStyle(fontSize: 12, height: 1.35),
                        ),
                      ),
                    ],
                  ),
                )),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.grey.withAlpha(20),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Row(
                children: [
                  Icon(Icons.lock_rounded, size: 14, color: Colors.grey),
                  SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Rakshak Connect never sells your data or uses it for advertising.',
                      style: TextStyle(fontSize: 10.5, color: Colors.grey),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: onCancel,
          child: const Text('NOT NOW', style: TextStyle(color: Colors.grey)),
        ),
        ElevatedButton(
          onPressed: onProceed,
          style: ElevatedButton.styleFrom(
            backgroundColor: _color,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          child: const Text(
            'CONTINUE',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
          ),
        ),
      ],
    );
  }
}
