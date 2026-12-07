import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import '../widgets/dialogs/permission_disclosure_dialog.dart';

/// Centralized coordinator for managing sensitive runtime permissions
/// with prominent upfront disclosures conforming to Google Play Store policy.
class PermissionCoordinator {
  PermissionCoordinator._();
  static final PermissionCoordinator instance = PermissionCoordinator._();

  /// Maps emergency permission enum to permission_handler Permission
  Permission _mapTypeToPermission(EmergencyPermissionType type) {
    switch (type) {
      case EmergencyPermissionType.location:
        return Permission.locationWhenInUse;
      case EmergencyPermissionType.sms:
        return Permission.sms;
      case EmergencyPermissionType.phoneCall:
        return Permission.phone;
      case EmergencyPermissionType.microphone:
        return Permission.microphone;
      case EmergencyPermissionType.notifications:
        return Permission.notification;
    }
  }

  /// Checks whether a specific emergency permission is currently granted
  Future<bool> isGranted(EmergencyPermissionType type) async {
    final permission = _mapTypeToPermission(type);
    return await permission.isGranted;
  }

  /// Requests a sensitive permission with prominent upfront disclosure
  Future<bool> requestWithDisclosure(
    BuildContext context,
    EmergencyPermissionType type,
  ) async {
    final permission = _mapTypeToPermission(type);
    final currentStatus = await permission.status;

    if (currentStatus.isGranted) {
      return true;
    }

    if (!context.mounted) return false;

    // Display upfront educational prominent disclosure before system prompt
    final shouldProceed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogCtx) => PermissionDisclosureDialog(
        type: type,
        onProceed: () => Navigator.of(dialogCtx).pop(true),
        onCancel: () => Navigator.of(dialogCtx).pop(false),
      ),
    );

    if (shouldProceed != true) {
      return false;
    }

    final newStatus = await permission.request();
    return newStatus.isGranted;
  }

  /// Sequentially checks and requests essential core permissions (Location, Calling)
  Future<Map<EmergencyPermissionType, bool>> requestCoreEmergencyPermissions(
    BuildContext context,
  ) async {
    final results = <EmergencyPermissionType, bool>{};

    for (final type in [
      EmergencyPermissionType.location,
      EmergencyPermissionType.phoneCall,
    ]) {
      if (!context.mounted) break;
      final granted = await requestWithDisclosure(context, type);
      results[type] = granted;
    }
    // SMS via standard system composer requires zero special runtime permissions
    results[EmergencyPermissionType.sms] = true;

    return results;
  }
}
