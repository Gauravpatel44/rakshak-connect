import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Available performance profile tiers for adaptive rendering
enum PerformanceProfile {
  low,
  balanced,
  high;

  String get displayName {
    switch (this) {
      case PerformanceProfile.low:
        return 'Low (Battery Saver)';
      case PerformanceProfile.balanced:
        return 'Balanced';
      case PerformanceProfile.high:
        return 'High Quality';
    }
  }

  String get description {
    switch (this) {
      case PerformanceProfile.low:
        return 'Optimized for older or budget devices. Minimal GPU shadows and single pulse animation for max battery life.';
      case PerformanceProfile.balanced:
        return 'Balanced fluid animations and moderate shadows for steady 60 FPS.';
      case PerformanceProfile.high:
        return 'Full rich visual depth, 3-ring SOS ripple, and fluid transitions for high-end devices.';
    }
  }
}

/// User configuration mode for performance
enum PerformanceModeSetting {
  auto,
  low,
  balanced,
  high;

  String get label {
    switch (this) {
      case PerformanceModeSetting.auto:
        return 'Auto (Adaptive)';
      case PerformanceModeSetting.low:
        return 'Low (Battery Saver)';
      case PerformanceModeSetting.balanced:
        return 'Balanced';
      case PerformanceModeSetting.high:
        return 'High Quality';
    }
  }
}

/// Snapshot of physical device hardware specifications
class DeviceHardwareInfo {
  final int totalRamMb;
  final bool isLowRamDevice;
  final int cpuCores;
  final int androidSdk;

  const DeviceHardwareInfo({
    required this.totalRamMb,
    required this.isLowRamDevice,
    required this.cpuCores,
    required this.androidSdk,
  });

  factory DeviceHardwareInfo.fallback() {
    int cores = 4;
    try {
      cores = Platform.numberOfProcessors;
    } catch (_) {}
    return DeviceHardwareInfo(
      totalRamMb: 4096,
      isLowRamDevice: false,
      cpuCores: cores,
      androidSdk: 33,
    );
  }

  @override
  String toString() =>
      'RAM: ${totalRamMb}MB, LowRAM: $isLowRamDevice, Cores: $cpuCores, SDK: $androidSdk';
}

/// Service that queries device capabilities and determines optimal rendering profiles
class AdaptivePerformanceService {
  static const String _prefSettingKey = 'perf_mode_setting';
  static const String _prefCachedProfileKey = 'perf_cached_profile';
  static const _channel =
      MethodChannel('com.gaurav.rakshak_connect/device_performance');

  static final AdaptivePerformanceService _instance =
      AdaptivePerformanceService._internal();
  factory AdaptivePerformanceService() => _instance;
  AdaptivePerformanceService._internal();

  DeviceHardwareInfo? _hardwareInfo;
  PerformanceProfile _activeProfile = PerformanceProfile.balanced;
  PerformanceModeSetting _currentSetting = PerformanceModeSetting.auto;

  PerformanceProfile get activeProfile => _activeProfile;
  PerformanceModeSetting get currentSetting => _currentSetting;
  DeviceHardwareInfo get hardwareInfo =>
      _hardwareInfo ?? DeviceHardwareInfo.fallback();

  /// Initialize and resolve the device performance profile
  Future<PerformanceProfile> initialize() async {
    try {
      final prefs = await SharedPreferences.getInstance();

      // Read saved setting
      final savedSettingIndex = prefs.getInt(_prefSettingKey);
      if (savedSettingIndex != null &&
          savedSettingIndex >= 0 &&
          savedSettingIndex < PerformanceModeSetting.values.length) {
        _currentSetting = PerformanceModeSetting.values[savedSettingIndex];
      }

      // Query hardware
      _hardwareInfo = await queryHardwareInfo();

      // Resolve profile
      _activeProfile = resolveProfile(
        hardware: _hardwareInfo!,
        setting: _currentSetting,
      );

      // Cache for instant sync retrieval on next cold start
      await prefs.setInt(_prefCachedProfileKey, _activeProfile.index);
    } catch (e) {
      debugPrint('⚠️ AdaptivePerformanceService initialization fallback: $e');
      _activeProfile = PerformanceProfile.balanced;
    }

    return _activeProfile;
  }

  /// Queries the Android native layer for RAM, low-ram flags, and CPU cores
  Future<DeviceHardwareInfo> queryHardwareInfo() async {
    if (!kIsWeb && Platform.isAndroid) {
      try {
        final res = await _channel
            .invokeMethod<Map>('getDevicePerformanceInfo')
            .timeout(const Duration(milliseconds: 1500));

        if (res != null) {
          return DeviceHardwareInfo(
            totalRamMb: (res['totalRamMb'] as num?)?.toInt() ?? 4096,
            isLowRamDevice: res['isLowRam'] == true,
            cpuCores: (res['cores'] as num?)?.toInt() ??
                Platform.numberOfProcessors,
            androidSdk: (res['sdkInt'] as num?)?.toInt() ?? 33,
          );
        }
      } catch (e) {
        debugPrint('⚠️ Native device performance query fallback: $e');
      }
    }

    return DeviceHardwareInfo.fallback();
  }

  /// Pure, deterministic resolver function (easily unit tested)
  PerformanceProfile resolveProfile({
    required DeviceHardwareInfo hardware,
    PerformanceModeSetting setting = PerformanceModeSetting.auto,
  }) {
    switch (setting) {
      case PerformanceModeSetting.low:
        return PerformanceProfile.low;
      case PerformanceModeSetting.balanced:
        return PerformanceProfile.balanced;
      case PerformanceModeSetting.high:
        return PerformanceProfile.high;
      case PerformanceModeSetting.auto:
        // Low tier: <= 3072 MB RAM, flagged as Low RAM device, or <= 4 CPU cores
        if (hardware.isLowRamDevice ||
            hardware.totalRamMb <= 3072 ||
            hardware.cpuCores <= 4) {
          return PerformanceProfile.low;
        }

        // Flagship tier: >= 6144 MB (6GB) RAM and >= 8 CPU cores
        if (hardware.totalRamMb >= 6144 && hardware.cpuCores >= 8) {
          return PerformanceProfile.high;
        }

        // Default to balanced for all modern mid-range devices
        return PerformanceProfile.balanced;
    }
  }

  /// Change user setting and persist
  Future<void> setPerformanceSetting(PerformanceModeSetting setting) async {
    _currentSetting = setting;
    _activeProfile = resolveProfile(
      hardware: hardwareInfo,
      setting: setting,
    );

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_prefSettingKey, setting.index);
      await prefs.setInt(_prefCachedProfileKey, _activeProfile.index);
    } catch (_) {}
  }

  // ── Adaptive Visual Tokens ──────────────────────────────────────────────

  /// Number of simultaneous animated ripple rings on SosButton
  int get sosRippleCount {
    switch (_activeProfile) {
      case PerformanceProfile.low:
        return 1;
      case PerformanceProfile.balanced:
        return 2;
      case PerformanceProfile.high:
        return 3;
    }
  }

  /// Physical elevation for cards and tiles
  double get cardElevation {
    switch (_activeProfile) {
      case PerformanceProfile.low:
        return 1.0;
      case PerformanceProfile.balanced:
        return 3.0;
      case PerformanceProfile.high:
        return 4.0;
    }
  }

  /// Whether Gaussian blur / BackdropFilter should be computed
  bool get enableBlur => _activeProfile != PerformanceProfile.low;

  /// Whether heavy spread shadows are rendered
  bool get enableHeavyShadows => _activeProfile != PerformanceProfile.low;

  /// Preferred page transition duration for snappy vs fluid feel
  Duration get pageTransitionDuration {
    switch (_activeProfile) {
      case PerformanceProfile.low:
        return const Duration(milliseconds: 200);
      case PerformanceProfile.balanced:
        return const Duration(milliseconds: 280);
      case PerformanceProfile.high:
        return const Duration(milliseconds: 320);
    }
  }
}
