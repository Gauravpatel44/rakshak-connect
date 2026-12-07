import 'package:flutter_test/flutter_test.dart';
import 'package:sos_app/utils/phone_number_validator.dart';

void main() {
  group('PhoneNumberValidator Tests', () {
    test('Validates 10-digit Indian mobile numbers in various formats', () {
      // Raw 10 digits
      expect(PhoneNumberValidator.isValid('9876543210'), isTrue);
      expect(PhoneNumberValidator.isValid('8765432109'), isTrue);
      expect(PhoneNumberValidator.isValid('7654321098'), isTrue);
      expect(PhoneNumberValidator.isValid('6543210987'), isTrue);

      // With +91 prefix
      expect(PhoneNumberValidator.isValid('+919876543210'), isTrue);
      expect(PhoneNumberValidator.isValid('+91 98765 43210'), isTrue);
      expect(PhoneNumberValidator.isValid('+91-98765-43210'), isTrue);

      // With 0 prefix
      expect(PhoneNumberValidator.isValid('09876543210'), isTrue);

      // With 91 prefix without plus
      expect(PhoneNumberValidator.isValid('919876543210'), isTrue);
    });

    test('Validates standard international E.164 numbers', () {
      expect(PhoneNumberValidator.isValid('+14155552671'), isTrue); // US
      expect(PhoneNumberValidator.isValid('+447911123456'), isTrue); // UK
      expect(PhoneNumberValidator.isValid('+61412345678'), isTrue); // Australia
    });

    test('Rejects invalid numbers', () {
      // Too short
      expect(PhoneNumberValidator.isValid('12345'), isFalse);
      expect(PhoneNumberValidator.isValid('919876'), isFalse);

      // Non-mobile Indian prefix (starts with 1-5)
      expect(PhoneNumberValidator.isValid('1234567890'), isFalse);
      expect(PhoneNumberValidator.isValid('2345678901'), isFalse);
      expect(PhoneNumberValidator.isValid('5432109876'), isFalse);

      // Non-digit alphabetic input
      expect(PhoneNumberValidator.isValid('abcdefghij'), isFalse);
      expect(PhoneNumberValidator.isValid('98765abcde'), isFalse);

      // Repetitive dummy numbers
      expect(PhoneNumberValidator.isValid('0000000000'), isFalse);
      expect(PhoneNumberValidator.isValid('9999999999'), isFalse);
      expect(PhoneNumberValidator.isValid('7777777777'), isFalse);

      // Empty / whitespace
      expect(PhoneNumberValidator.isValid(''), isFalse);
      expect(PhoneNumberValidator.isValid('   '), isFalse);
    });

    test('Normalizes Indian numbers to E.164 with +91', () {
      expect(PhoneNumberValidator.normalizeToE164('9876543210'), '+919876543210');
      expect(PhoneNumberValidator.normalizeToE164('+919876543210'), '+919876543210');
      expect(PhoneNumberValidator.normalizeToE164('09876543210'), '+919876543210');
      expect(PhoneNumberValidator.normalizeToE164('919876543210'), '+919876543210');
      expect(PhoneNumberValidator.normalizeToE164('+91 98765 43210'), '+919876543210');
    });

    test('Normalizes numbers for WhatsApp API without plus sign', () {
      expect(PhoneNumberValidator.normalizeForWhatsApp('9876543210'), '919876543210');
      expect(PhoneNumberValidator.normalizeForWhatsApp('+919876543210'), '919876543210');
      expect(PhoneNumberValidator.normalizeForWhatsApp('+14155552671'), '14155552671');
    });

    test('Form validator returns proper error messages', () {
      expect(PhoneNumberValidator.validate(null), isNotNull);
      expect(PhoneNumberValidator.validate(''), isNotNull);
      expect(PhoneNumberValidator.validate('12345'), isNotNull);
      expect(PhoneNumberValidator.validate('9876543210'), isNull);
    });
  });
}
