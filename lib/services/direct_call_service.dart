import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:url_launcher/url_launcher.dart';
import '../utils/phone_number_validator.dart';

/// Centralized service for initiating direct phone calls throughout the app.
/// Automatically handles phone number sanitization, runtime CALL_PHONE
/// permission checks/requests, and executes Android Intent.ACTION_CALL
/// (direct dial) rather than merely opening the dialer (ACTION_DIAL).
class DirectCallService {
  DirectCallService._();

  static const MethodChannel _telephonyChannel =
      MethodChannel('com.gaurav.rakshak_connect/emergency_telephony');

  /// Makes a direct phone call to [phoneNumber].
  ///
  /// 1. Sanitizes the phone number (removes spaces, brackets, hyphens).
  /// 2. Requests CALL_PHONE permission just-in-time if not already granted.
  /// 3. Invokes native Android ACTION_CALL to immediately dial the contact.
  /// 4. Gracefully falls back to system dialer if permission is denied or on non-Android devices.
  static Future<bool> makeCall(String phoneNumber) async {
    final clean = PhoneNumberValidator.sanitize(phoneNumber);
    if (clean.isEmpty) {
      debugPrint('⚠️ DirectCallService: empty phone number provided');
      return false;
    }

    // Request CALL_PHONE runtime permission if needed
    try {
      final status = await Permission.phone.status;
      if (!status.isGranted) {
        final requested = await Permission.phone.request();
        if (!requested.isGranted) {
          debugPrint('⚠️ DirectCallService: CALL_PHONE permission denied, falling back to dialer');
        }
      }
    } catch (e) {
      debugPrint('⚠️ DirectCallService: error checking/requesting phone permission: $e');
    }

    // Try native platform direct dial (ACTION_CALL)
    try {
      final res = await _telephonyChannel.invokeMapMethod<String, dynamic>(
        'makeDirectCall',
        {'phoneNumber': clean},
      );
      final status = res?['status'] as String?;
      if (status == 'direct_dialed' || status == 'dialer_opened') {
        return true;
      }
    } catch (e) {
      debugPrint('⚠️ DirectCallService: native makeDirectCall channel error ($e), using launchUrl fallback');
    }

    // Fallback: url_launcher tel: URI
    final telUri = Uri.parse('tel:$clean');
    try {
      if (await canLaunchUrl(telUri)) {
        await launchUrl(telUri);
        return true;
      }
    } catch (e) {
      debugPrint('⚠️ DirectCallService: launchUrl fallback failed: $e');
    }

    return false;
  }
}
