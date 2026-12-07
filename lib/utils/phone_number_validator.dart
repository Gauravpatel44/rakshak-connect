/// Validates and normalizes phone numbers for emergency contacts and SMS/dialer dispatch.
library;

class PhoneNumberValidator {
  PhoneNumberValidator._();

  // Indian mobile regex: exactly 10 digits starting with 6, 7, 8, or 9
  static final RegExp _indianMobileRegex = RegExp(r'^[6-9]\d{9}$');

  // International E.164 regex: + followed by 7 to 15 digits (first digit 1-9)
  static final RegExp _internationalE164Regex = RegExp(r'^\+[1-9]\d{6,14}$');

  /// Extracts clean digits and optional leading plus
  static String sanitize(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return '';
    final hasPlus = trimmed.startsWith('+');
    final digits = trimmed.replaceAll(RegExp(r'[^\d]'), '');
    return hasPlus ? '+$digits' : digits;
  }

  /// Extracts the 10-digit Indian mobile number if applicable
  static String? extractIndian10Digits(String raw) {
    String digits = raw.replaceAll(RegExp(r'[^\d]'), '');
    if (digits.startsWith('0')) {
      digits = digits.substring(1);
    }
    if (digits.length == 12 && digits.startsWith('91')) {
      digits = digits.substring(2);
    }
    if (digits.length == 10 && _indianMobileRegex.hasMatch(digits)) {
      // Reject obvious dummy repetitions like 9999999999
      if (_isDummyRepetition(digits)) return null;
      return digits;
    }
    return null;
  }

  static bool _isDummyRepetition(String digits) {
    final firstChar = digits[0];
    return digits.split('').every((c) => c == firstChar);
  }

  /// Validates if [raw] is a recognizable emergency-ready phone number:
  /// either a valid 10-digit Indian mobile or valid international E.164 number.
  static bool isValid(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return false;

    // Check Indian mobile
    if (extractIndian10Digits(trimmed) != null) return true;

    // Check International E.164
    final sanitized = sanitize(trimmed);
    if (sanitized.startsWith('+') && _internationalE164Regex.hasMatch(sanitized)) {
      final digits = sanitized.substring(1);
      if (_isDummyRepetition(digits)) return false;
      return true;
    }

    return false;
  }

  /// Form field validation helper returning error message or null
  static String? validate(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Phone number is required';
    }
    final trimmed = value.trim();
    if (!isValid(trimmed)) {
      return 'Enter a valid 10-digit mobile number (e.g. 9876543210)';
    }
    return null;
  }

  /// Normalizes number to clean standard E.164 format with '+' prefix
  /// Examples:
  ///   '9876543210'    → '+919876543210'
  ///   '+919876543210' → '+919876543210'
  ///   '09876543210'   → '+919876543210'
  ///   '+14155552671'  → '+14155552671'
  static String normalizeToE164(String raw) {
    final indian10 = extractIndian10Digits(raw);
    if (indian10 != null) {
      return '+91$indian10';
    }

    final sanitized = sanitize(raw);
    if (sanitized.startsWith('+')) {
      return sanitized;
    }
    return '+$sanitized';
  }

  /// Normalizes for WhatsApp API (`wa.me/<digits>` without '+')
  static String normalizeForWhatsApp(String raw) {
    final e164 = normalizeToE164(raw);
    return e164.replaceAll('+', '');
  }

  /// Formats for human readability (e.g. `+91 98765 43210`)
  static String formatDisplay(String raw) {
    final indian10 = extractIndian10Digits(raw);
    if (indian10 != null) {
      return '+91 ${indian10.substring(0, 5)} ${indian10.substring(5)}';
    }
    return raw.trim();
  }
}
