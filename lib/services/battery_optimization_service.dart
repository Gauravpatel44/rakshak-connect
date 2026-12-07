import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../constants/app_colors.dart';

/// Service managing Android Doze Mode & Battery Optimization exemptions
/// to guarantee continuous background execution during active emergency SOS alerts.
class BatteryOptimizationService {
  static const _telephonyChannel =
      MethodChannel('com.gaurav.rakshak_connect/emergency_telephony');

  /// Checks if Rakshak Connect is exempt from battery optimizations (Doze mode)
  Future<bool> isBatteryOptimizationIgnored() async {
    if (!Platform.isAndroid) return true;
    try {
      final res = await _telephonyChannel
          .invokeMethod<bool>('isBatteryOptimizationIgnored');
      return res ?? false;
    } catch (_) {
      return true;
    }
  }

  /// Requests the system to exempt Rakshak Connect from battery optimizations
  Future<bool> requestIgnoreBatteryOptimizations() async {
    if (!Platform.isAndroid) return true;
    try {
      final res = await _telephonyChannel
          .invokeMethod<bool>('requestIgnoreBatteryOptimizations');
      return res ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Displays an educational prompt explaining why battery exemption is required
  Future<bool> showOptimizationRationaleDialog(BuildContext context) async {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogCtx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Row(
          children: [
            Icon(Icons.battery_charging_full_rounded,
                color: Color(0xFF388E3C), size: 26),
            SizedBox(width: 10),
            Expanded(
              child: Text(
                'Background Reliability',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFF388E3C).withAlpha(isDark ? 35 : 20),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFF388E3C).withAlpha(80)),
              ),
              child: const Row(
                children: [
                  Icon(Icons.shield_rounded, color: Color(0xFF388E3C), size: 22),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Prevent Android from terminating SOS tracking when screen is turned off.',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF388E3C),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              'Modern Android devices (Samsung, Xiaomi, OnePlus, Vivo) aggressively put apps to sleep after a few minutes.\n\n'
              'To ensure your emergency distress alerts and live GPS breadcrumbs continue streaming if your phone is locked or in your pocket, please allow Rakshak Connect to run unrestricted in the background.',
              style: TextStyle(fontSize: 13, height: 1.45),
            ),
            const SizedBox(height: 10),
            Text(
              '💡 Tip: Select "Unrestricted" or "Don\'t optimize" on the next screen.',
              style: TextStyle(
                fontSize: 11.5,
                fontStyle: FontStyle.italic,
                color: Theme.of(dialogCtx).colorScheme.onSurface.withAlpha(150),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(false),
            child: const Text('LATER', style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(dialogCtx).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: const Text(
              'ALLOW UNRESTRICTED',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5),
            ),
          ),
        ],
      ),
    );

    if (result == true) {
      await requestIgnoreBatteryOptimizations();
      return true;
    }
    return false;
  }
}
