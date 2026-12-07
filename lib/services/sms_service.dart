import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/contact_model.dart';
import '../models/sos_dispatch_result.dart';
import '../utils/phone_number_validator.dart';
import 'direct_call_service.dart';

/// Handles SMS, phone calls, device diagnostics, and WhatsApp messaging for emergency alerts
class SmsService {
  static const MethodChannel _telephonyChannel =
      MethodChannel('com.gaurav.rakshak_connect/emergency_telephony');

  /// Fetches real-time hardware diagnostics (battery level, charging, internet & network type)
  Future<Map<String, dynamic>> getDeviceDiagnostics() async {
    try {
      final res = await _telephonyChannel
          .invokeMapMethod<String, dynamic>('getDeviceDiagnostics');
      if (res != null) return res;
    } catch (e) {
      debugPrint('⚠️ SmsService: getDeviceDiagnostics failed ($e)');
    }

    return {
      'batteryLevel': -1,
      'isCharging': false,
      'networkType': 'unknown',
      'isOnline': false,
    };
  }

  /// Dispatches emergency SMS to contacts via multi-recipient SMS composer draft (`sms:` URI).
  /// This approach requires ZERO sensitive Android permissions and is 100% compliant with
  /// Google Play Protect and Google Play Store policies.
  Future<List<SmsRecipientStatus>> dispatchEmergencySmsMultiChannel({
    required List<ContactModel> contacts,
    required LocationFix locationFix,
    required String userName,
    int? batteryLevel,
    bool isOnline = false,
  }) async {
    if (contacts.isEmpty) return [];

    final message = buildEmergencyMessage(
      userName: userName,
      locationFix: locationFix,
      batteryLevel: batteryLevel,
      isOnline: isOnline,
    );

    // Launch native SMS composer with all recipients pre-filled and message ready
    final draftOpened = await sendBulkEmergencySms(
      contacts: contacts,
      latitude: locationFix.latitude ?? 0.0,
      longitude: locationFix.longitude ?? 0.0,
      userName: userName,
      customMessage: message,
    );

    return contacts.map((contact) {
      return SmsRecipientStatus(
        recipientName: contact.name,
        phone: contact.phone,
        state: draftOpened
            ? SmsDeliveryState.draftOpened
            : SmsDeliveryState.failed,
        details: draftOpened ? 'Composer opened' : 'Launch failed',
      );
    }).toList();
  }

  /// Builds a comprehensive, clear emergency text message
  String buildEmergencyMessage({
    required String userName,
    required LocationFix locationFix,
    int? batteryLevel,
    bool isOnline = false,
  }) {
    final locationText = locationFix.hasCoordinates
        ? 'Location: ${locationFix.mapsUrl}\n(${locationFix.displayDescription})'
        : 'Location: GPS unavailable indoors';

    final batteryText = (batteryLevel != null && batteryLevel >= 0)
        ? 'Battery: $batteryLevel%'
        : '';

    final networkText = isOnline
        ? 'Network: Online'
        : 'Mode: Zero-Internet SOS (SMS Link)';

    final parts = [
      'EMERGENCY ALERT!',
      '$userName needs immediate help!',
      locationText,
      if (batteryText.isNotEmpty) batteryText,
      networkText,
      'Please respond or call immediately!',
      '-- Rakshak Connect',
    ];

    return parts.join('\n\n');
  }

  /// Initiates emergency call using direct ACTION_CALL if permitted, or ACTION_DIAL fallback
  Future<CallStatus> dispatchEmergencyCall({
    required String phoneNumber,
    String targetName = 'Emergency Services',
  }) async {
    if (phoneNumber.trim().isEmpty) {
      return CallStatus(
        targetName: targetName,
        phone: phoneNumber,
        state: CallDeliveryState.skipped,
        details: 'No phone number provided',
      );
    }

    final clean = PhoneNumberValidator.sanitize(phoneNumber);
    final success = await DirectCallService.makeCall(clean);
    return CallStatus(
      targetName: targetName,
      phone: clean,
      state: success ? CallDeliveryState.directDialed : CallDeliveryState.dialerOpened,
      details: success ? 'Direct call initiated' : 'Fallback to dialer',
    );
  }

  /// Send emergency SMS to MULTIPLE contacts in a single native SMS draft.
  Future<bool> sendBulkEmergencySms({
    required List<ContactModel> contacts,
    required double latitude,
    required double longitude,
    required String userName,
    String? customMessage,
  }) async {
    if (contacts.isEmpty) return false;

    final message = customMessage ??
        'EMERGENCY ALERT!\n\n'
        '$userName needs immediate help!\n\n'
        'Location: https://maps.google.com/?q=$latitude,$longitude\n\n'
        'Please respond immediately!\n\n'
        '-- Rakshak Connect';

    final encodedMessage = Uri.encodeComponent(message);

    // Comma-separate all phone numbers for multi-recipient SMS draft
    final phonesComma = contacts.map((c) => c.phone).join(',');
    final smsUriComma = Uri.parse('sms:$phonesComma?body=$encodedMessage');

    try {
      if (await canLaunchUrl(smsUriComma)) {
        await launchUrl(smsUriComma);
        return true;
      }

      // Fallback for legacy OEM SMS apps that expect semicolon separation
      final phonesSemicolon = contacts.map((c) => c.phone).join(';');
      final smsUriSemicolon =
          Uri.parse('sms:$phonesSemicolon?body=$encodedMessage');
      if (await canLaunchUrl(smsUriSemicolon)) {
        await launchUrl(smsUriSemicolon);
        return true;
      }

      return await sendGenericSms(message);
    } catch (_) {
      return false;
    }
  }

  /// Send emergency SMS to a SINGLE contact.
  Future<bool> sendEmergencySms({
    required ContactModel contact,
    required double latitude,
    required double longitude,
    required String userName,
  }) async {
    return sendBulkEmergencySms(
      contacts: [contact],
      latitude: latitude,
      longitude: longitude,
      userName: userName,
    );
  }

  /// Builds a formatted emergency message for WhatsApp with rich markdown styling
  String buildWhatsAppEmergencyMessage({
    required String userName,
    required LocationFix locationFix,
    int? batteryLevel,
    bool isOnline = true,
  }) {
    final locationText = locationFix.hasCoordinates
        ? '*Location:* ${locationFix.mapsUrl}\n(${locationFix.displayDescription})'
        : '*Location:* GPS unavailable indoors';

    final batteryText = (batteryLevel != null && batteryLevel >= 0)
        ? '*Battery:* $batteryLevel%'
        : '';

    final networkText = isOnline
        ? '*Network:* Online'
        : '*Mode:* Zero-Internet SOS (SMS Link)';

    final parts = [
      '*EMERGENCY ALERT!*',
      '*$userName* needs immediate help!',
      locationText,
      if (batteryText.isNotEmpty) batteryText,
      networkText,
      'Please respond or call immediately!',
      '_Sent via Rakshak Connect_',
    ];

    return parts.join('\n\n');
  }

  /// Send emergency WhatsApp message to a contact
  Future<WhatsAppStatus> sendWhatsAppAlertStructured({
    required ContactModel contact,
    required LocationFix locationFix,
    required String userName,
    int? batteryLevel,
    bool isOnline = true,
  }) async {
    final message = buildWhatsAppEmergencyMessage(
      userName: userName,
      locationFix: locationFix,
      batteryLevel: batteryLevel,
      isOnline: isOnline,
    );

    final encodedMessage = Uri.encodeComponent(message);
    final phone = PhoneNumberValidator.normalizeForWhatsApp(contact.phone);
    final waUri = Uri.parse('https://wa.me/$phone?text=$encodedMessage');

    try {
      if (await canLaunchUrl(waUri)) {
        await launchUrl(waUri, mode: LaunchMode.externalApplication);
        return WhatsAppStatus(
          state: WhatsAppDeliveryState.launched,
          recipientName: contact.name,
          phone: contact.phone,
        );
      }
      return WhatsAppStatus(
        state: WhatsAppDeliveryState.failed,
        recipientName: contact.name,
        phone: contact.phone,
        errorMessage: 'WhatsApp not installed or cannot handle URL',
      );
    } catch (e) {
      return WhatsAppStatus(
        state: WhatsAppDeliveryState.failed,
        recipientName: contact.name,
        phone: contact.phone,
        errorMessage: e.toString(),
      );
    }
  }

  /// Legacy WhatsApp alert returning bool
  Future<bool> sendWhatsAppAlert({
    required ContactModel contact,
    required double latitude,
    required double longitude,
    required String userName,
  }) async {
    final locationFix = LocationFix(
      latitude: latitude,
      longitude: longitude,
      type: LocationFixType.liveGps,
    );
    final result = await sendWhatsAppAlertStructured(
      contact: contact,
      locationFix: locationFix,
      userName: userName,
    );
    return result.state == WhatsAppDeliveryState.launched;
  }

  /// Share location via platform share sheet
  Future<bool> shareLocationLink(double latitude, double longitude) async {
    final locationLink = 'https://maps.google.com/?q=$latitude,$longitude';
    final uri = Uri.parse(locationLink);
    try {
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
        return true;
      }
      return false;
    } catch (_) {
      return false;
    }
  }

  /// Send generic text message
  Future<bool> sendGenericSms(String message) async {
    final encoded = Uri.encodeComponent(message);
    final smsUri = Uri.parse('sms:?body=$encoded');
    try {
      if (await canLaunchUrl(smsUri)) {
        await launchUrl(smsUri);
        return true;
      }
      return false;
    } catch (_) {
      return false;
    }
  }

  /// Make a phone call (delegates to DirectCallService for native direct dial)
  Future<bool> makeCall(String phoneNumber) =>
      DirectCallService.makeCall(phoneNumber);
}
