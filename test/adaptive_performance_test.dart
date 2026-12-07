import 'package:flutter_test/flutter_test.dart';
import 'package:sos_app/services/adaptive_performance_service.dart';
import 'package:sos_app/providers/performance_provider.dart';

void main() {
  group('AdaptivePerformanceService Profile Resolution Tests', () {
    final service = AdaptivePerformanceService();

    test('Resolves Low profile for budget devices (<=3GB RAM or low-RAM flag)', () {
      // 2GB RAM budget phone
      const lowHardware1 = DeviceHardwareInfo(
        totalRamMb: 2048,
        isLowRamDevice: false,
        cpuCores: 4,
        androidSdk: 28,
      );
      expect(
        service.resolveProfile(hardware: lowHardware1),
        PerformanceProfile.low,
      );

      // Low RAM flag from Android OS
      const lowHardware2 = DeviceHardwareInfo(
        totalRamMb: 4096,
        isLowRamDevice: true,
        cpuCores: 8,
        androidSdk: 30,
      );
      expect(
        service.resolveProfile(hardware: lowHardware2),
        PerformanceProfile.low,
      );

      // 4 cores or fewer
      const lowHardware3 = DeviceHardwareInfo(
        totalRamMb: 3072,
        isLowRamDevice: false,
        cpuCores: 4,
        androidSdk: 29,
      );
      expect(
        service.resolveProfile(hardware: lowHardware3),
        PerformanceProfile.low,
      );
    });

    test('Resolves Balanced profile for mid-range devices (4GB-6GB RAM)', () {
      const midHardware = DeviceHardwareInfo(
        totalRamMb: 4096,
        isLowRamDevice: false,
        cpuCores: 6,
        androidSdk: 33,
      );
      expect(
        service.resolveProfile(hardware: midHardware),
        PerformanceProfile.balanced,
      );
    });

    test('Resolves High profile for flagship devices (>=6GB RAM and >=8 cores)', () {
      const flagshipHardware1 = DeviceHardwareInfo(
        totalRamMb: 6144,
        isLowRamDevice: false,
        cpuCores: 8,
        androidSdk: 34,
      );
      expect(
        service.resolveProfile(hardware: flagshipHardware1),
        PerformanceProfile.high,
      );

      const flagshipHardware2 = DeviceHardwareInfo(
        totalRamMb: 12288,
        isLowRamDevice: false,
        cpuCores: 8,
        androidSdk: 34,
      );
      expect(
        service.resolveProfile(hardware: flagshipHardware2),
        PerformanceProfile.high,
      );
    });

    test('Honors manual user settings override regardless of hardware specs', () {
      const flagshipHardware = DeviceHardwareInfo(
        totalRamMb: 12288,
        isLowRamDevice: false,
        cpuCores: 8,
        androidSdk: 34,
      );

      // User forces Low (Battery Saver) on flagship phone
      expect(
        service.resolveProfile(
          hardware: flagshipHardware,
          setting: PerformanceModeSetting.low,
        ),
        PerformanceProfile.low,
      );

      const lowHardware = DeviceHardwareInfo(
        totalRamMb: 2048,
        isLowRamDevice: true,
        cpuCores: 4,
        androidSdk: 26,
      );

      // User forces High Quality on budget phone
      expect(
        service.resolveProfile(
          hardware: lowHardware,
          setting: PerformanceModeSetting.high,
        ),
        PerformanceProfile.high,
      );
    });
  });

  group('Adaptive Visual Density & Token Tests', () {
    final service = AdaptivePerformanceService();

    test('Verifies token scaling across Low, Balanced, and High profiles', () async {
      // Simulate Low Profile
      await service.setPerformanceSetting(PerformanceModeSetting.low);
      expect(service.sosRippleCount, 1);
      expect(service.cardElevation, 1.0);
      expect(service.enableBlur, isFalse);
      expect(service.enableHeavyShadows, isFalse);
      expect(service.pageTransitionDuration, const Duration(milliseconds: 200));

      // Simulate Balanced Profile
      await service.setPerformanceSetting(PerformanceModeSetting.balanced);
      expect(service.sosRippleCount, 2);
      expect(service.cardElevation, 3.0);
      expect(service.enableBlur, isTrue);
      expect(service.enableHeavyShadows, isTrue);
      expect(service.pageTransitionDuration, const Duration(milliseconds: 280));

      // Simulate High Profile
      await service.setPerformanceSetting(PerformanceModeSetting.high);
      expect(service.sosRippleCount, 3);
      expect(service.cardElevation, 4.0);
      expect(service.enableBlur, isTrue);
      expect(service.enableHeavyShadows, isTrue);
      expect(service.pageTransitionDuration, const Duration(milliseconds: 320));

      // Reset to Auto
      await service.setPerformanceSetting(PerformanceModeSetting.auto);
    });
  });

  group('PerformanceProvider State Tests', () {
    test('Notifies listeners when user changes mode setting', () async {
      final provider = PerformanceProvider();
      int notificationCount = 0;
      provider.addListener(() => notificationCount++);

      await provider.setMode(PerformanceModeSetting.low);
      expect(notificationCount, 1);
      expect(provider.setting, PerformanceModeSetting.low);
      expect(provider.profile, PerformanceProfile.low);

      await provider.setMode(PerformanceModeSetting.high);
      expect(notificationCount, 2);
      expect(provider.setting, PerformanceModeSetting.high);
      expect(provider.profile, PerformanceProfile.high);
    });
  });
}
