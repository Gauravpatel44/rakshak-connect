import 'package:flutter/material.dart';
import '../services/adaptive_performance_service.dart';

/// Provider for reactive device performance profile and adaptive visual density
class PerformanceProvider extends ChangeNotifier {
  final AdaptivePerformanceService _service = AdaptivePerformanceService();

  bool _isInitialized = false;
  bool get isInitialized => _isInitialized;

  PerformanceProfile get profile => _service.activeProfile;
  PerformanceModeSetting get setting => _service.currentSetting;
  DeviceHardwareInfo get hardware => _service.hardwareInfo;

  // Visual tokens
  int get sosRippleCount => _service.sosRippleCount;
  double get cardElevation => _service.cardElevation;
  bool get enableBlur => _service.enableBlur;
  bool get enableHeavyShadows => _service.enableHeavyShadows;
  Duration get pageTransitionDuration => _service.pageTransitionDuration;

  /// Initializes hardware detection and resolves initial profile
  Future<void> initialize() async {
    if (_isInitialized) return;
    await _service.initialize();
    _isInitialized = true;
    notifyListeners();
  }

  /// Sets user-specified performance mode
  Future<void> setMode(PerformanceModeSetting newSetting) async {
    if (_service.currentSetting == newSetting) return;
    await _service.setPerformanceSetting(newSetting);
    notifyListeners();
  }
}
