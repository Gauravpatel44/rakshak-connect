import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sos_app/models/medical_profile_model.dart';

void main() {
  group('MedicalProfileModel Privacy & Insurance Tests', () {
    test('Empty profile has correct privacy and insurance defaults', () {
      final profile = MedicalProfileModel.empty('user_123');

      expect(profile.userId, 'user_123');
      expect(profile.insuranceProvider, isEmpty);
      expect(profile.insurancePolicyNumber, isEmpty);
      expect(profile.isLockScreenVisible, isTrue);
      expect(profile.hasInfo, isFalse);
    });

    test('Serialization to/from Map preserves insurance and lock screen settings', () {
      final now = DateTime.now();
      final profile = MedicalProfileModel(
        userId: 'user_456',
        bloodGroup: 'B+',
        allergies: 'Peanuts',
        medications: 'Inhaler',
        medicalConditions: 'Asthma',
        isOrganDonor: true,
        emergencyDoctorName: 'Dr. Mehta',
        emergencyDoctorPhone: '+919876543210',
        insuranceProvider: 'Star Health',
        insurancePolicyNumber: 'SH-9928374',
        isLockScreenVisible: false,
        updatedAt: now,
      );

      final map = profile.toMap();
      expect(map['insuranceProvider'], 'Star Health');
      expect(map['insurancePolicyNumber'], 'SH-9928374');
      expect(map['isLockScreenVisible'], isFalse);
      expect(map['updatedAt'], isA<Timestamp>());

      final restored = MedicalProfileModel.fromMap(map);
      expect(restored.userId, 'user_456');
      expect(restored.bloodGroup, 'B+');
      expect(restored.insuranceProvider, 'Star Health');
      expect(restored.insurancePolicyNumber, 'SH-9928374');
      expect(restored.isLockScreenVisible, isFalse);
      expect(restored.hasInfo, isTrue);
    });

    test('JSON map round-trip preserves all fields', () {
      final now = DateTime.now();
      final profile = MedicalProfileModel(
        userId: 'user_789',
        insuranceProvider: 'HDFC ERGO',
        insurancePolicyNumber: 'POL-12345',
        isLockScreenVisible: true,
        updatedAt: now,
      );

      final jsonMap = profile.toJsonMap();
      expect(jsonMap['insuranceProvider'], 'HDFC ERGO');
      expect(jsonMap['insurancePolicyNumber'], 'POL-12345');
      expect(jsonMap['isLockScreenVisible'], isTrue);
      expect(jsonMap['updatedAt'], isA<String>());

      final fromJson = MedicalProfileModel.fromMap(jsonMap);
      expect(fromJson.insuranceProvider, 'HDFC ERGO');
      expect(fromJson.insurancePolicyNumber, 'POL-12345');
      expect(fromJson.isLockScreenVisible, isTrue);
    });

    test('copyWith modifies insurance and lock screen visibility correctly', () {
      final original = MedicalProfileModel.empty('user_001');
      final updated = original.copyWith(
        insuranceProvider: 'Care Health',
        insurancePolicyNumber: 'CARE-883',
        isLockScreenVisible: false,
      );

      expect(updated.insuranceProvider, 'Care Health');
      expect(updated.insurancePolicyNumber, 'CARE-883');
      expect(updated.isLockScreenVisible, isFalse);
      expect(updated.userId, 'user_001');
    });

    test('hasInfo returns true if insurance provider is populated', () {
      final profile = MedicalProfileModel(
        userId: 'user_002',
        insuranceProvider: 'Star Health',
        updatedAt: DateTime.now(),
      );

      expect(profile.hasInfo, isTrue);
    });
  });
}
