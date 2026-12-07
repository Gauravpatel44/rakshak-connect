import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sos_app/services/privacy_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('PrivacyService Tests', () {
    late PrivacyService privacyService;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      privacyService = PrivacyService();
    });

    test('Default privacy settings are applied correctly', () async {
      final audio = await privacyService.getEmergencyAudioEnabled();
      final cloud = await privacyService.getCloudSyncEnabled();
      final medical = await privacyService.getIsMedicalIdPublic();
      final audioRetention = await privacyService.getAudioRetentionDays();
      final locRetention = await privacyService.getLocationRetentionDays();
      final analytics = await privacyService.getAnalyticsEnabled();

      expect(audio, isTrue);
      expect(cloud, isTrue);
      expect(medical, isTrue);
      expect(audioRetention, 7);
      expect(locRetention, 14);
      expect(analytics, isFalse);
    });

    test('Updating privacy settings persists and reflects immediately', () async {
      await privacyService.setEmergencyAudioEnabled(false);
      await privacyService.setCloudSyncEnabled(false);
      await privacyService.setIsMedicalIdPublic(false);
      await privacyService.setAudioRetentionDays(3);
      await privacyService.setLocationRetentionDays(30);
      await privacyService.setAnalyticsEnabled(true);

      expect(await privacyService.getEmergencyAudioEnabled(), isFalse);
      expect(await privacyService.getCloudSyncEnabled(), isFalse);
      expect(await privacyService.getIsMedicalIdPublic(), isFalse);
      expect(await privacyService.getAudioRetentionDays(), 3);
      expect(await privacyService.getLocationRetentionDays(), 30);
      expect(await privacyService.getAnalyticsEnabled(), isTrue);
    });

    test('formatBytes formats file sizes correctly', () {
      expect(PrivacyService.formatBytes(0), '0 B');
      expect(PrivacyService.formatBytes(-50), '0 B');
      expect(PrivacyService.formatBytes(512), '512 B');
      expect(PrivacyService.formatBytes(2048), '2.0 KB');
      expect(PrivacyService.formatBytes(1572864), '1.5 MB');
    });
  });
}
