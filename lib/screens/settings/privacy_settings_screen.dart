import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../constants/app_colors.dart';
import '../../providers/alert_provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/medical_profile_provider.dart';
import '../../services/audio_recorder_service.dart';
import '../../services/breadcrumb_storage_service.dart';
import '../../services/medical_id_notification_service.dart';
import '../../services/privacy_service.dart';

/// Screen for managing privacy settings, cloud sync, auto-retention rules,
/// local disk metrics, and one-tap emergency data wiping.
class PrivacySettingsScreen extends StatefulWidget {
  const PrivacySettingsScreen({super.key});

  @override
  State<PrivacySettingsScreen> createState() => _PrivacySettingsScreenState();
}

class _PrivacySettingsScreenState extends State<PrivacySettingsScreen> {
  final PrivacyService _privacy = PrivacyService();

  bool _isLoading = true;
  bool _audioEnabled = true;
  bool _cloudSyncEnabled = true;
  bool _isMedicalIdPublic = true;
  int _audioRetentionDays = 7;
  int _locationRetentionDays = 14;

  // Storage Metrics
  int _audioBytes = 0;
  int _audioCount = 0;
  int _trailBytes = 0;
  int _trailCount = 0;

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    setState(() => _isLoading = true);

    final audio = await _privacy.getEmergencyAudioEnabled();
    final cloud = await _privacy.getCloudSyncEnabled();
    final medical = await _privacy.getIsMedicalIdPublic();
    final audioDays = await _privacy.getAudioRetentionDays();
    final locDays = await _privacy.getLocationRetentionDays();
    final metrics = await _privacy.getStorageMetrics();

    if (mounted) {
      setState(() {
        _audioEnabled = audio;
        _cloudSyncEnabled = cloud;
        _isMedicalIdPublic = medical;
        _audioRetentionDays = audioDays;
        _locationRetentionDays = locDays;
        _audioBytes = metrics['audioBytes'] ?? 0;
        _audioCount = metrics['audioCount'] ?? 0;
        _trailBytes = metrics['trailBytes'] ?? 0;
        _trailCount = metrics['trailCount'] ?? 0;
        _isLoading = false;
      });
    }
  }

  Future<void> _refreshMetrics() async {
    final metrics = await _privacy.getStorageMetrics();
    if (mounted) {
      setState(() {
        _audioBytes = metrics['audioBytes'] ?? 0;
        _audioCount = metrics['audioCount'] ?? 0;
        _trailBytes = metrics['trailBytes'] ?? 0;
        _trailCount = metrics['trailCount'] ?? 0;
      });
    }
  }

  // ── Action Handlers ───────────────────────────────────────────────────────

  Future<void> _toggleAudio(bool val) async {
    setState(() => _audioEnabled = val);
    await _privacy.setEmergencyAudioEnabled(val);
  }

  Future<void> _toggleCloudSync(bool val) async {
    setState(() => _cloudSyncEnabled = val);
    await _privacy.setCloudSyncEnabled(val);
  }

  Future<void> _toggleMedicalPublic(bool val) async {
    setState(() => _isMedicalIdPublic = val);
    await _privacy.setIsMedicalIdPublic(val);
    if (mounted) {
      final profile = context.read<MedicalProfileProvider>().profile;
      if (profile != null) {
        if (val && profile.isLockScreenVisible && profile.bloodGroup != 'Unknown' && profile.bloodGroup.isNotEmpty) {
          MedicalIdNotificationService.showMedicalIdNotification(
            bloodGroup: profile.bloodGroup,
          );
        } else {
          MedicalIdNotificationService.dismissMedicalIdNotification();
        }
      }
    }
  }

  Future<void> _setAudioRetention(int? days) async {
    if (days == null) return;
    setState(() => _audioRetentionDays = days);
    await _privacy.setAudioRetentionDays(days);
  }

  Future<void> _setLocationRetention(int? days) async {
    if (days == null) return;
    setState(() => _locationRetentionDays = days);
    await _privacy.setLocationRetentionDays(days);
  }

  Future<void> _runMaintenanceNow() async {
    await _privacy.purgeExpiredData();
    await _refreshMetrics();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Retention cleanup complete. Expired records purged.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _clearAudioFiles() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete All Audio Recordings?'),
        content: const Text(
          'This will permanently delete all ambient microphone recordings saved on this device. This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete All'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await AudioRecorderService.clearAllRecordings();
      await _refreshMetrics();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('All local audio recordings deleted.'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  Future<void> _clearBreadcrumbTrail() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Clear GPS Breadcrumb Trail?'),
        content: const Text(
          'This will delete your entire offline GPS movement history and reset total distance. This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Clear Trail'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await BreadcrumbStorageService().clearTrail();
      await _refreshMetrics();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('GPS breadcrumb trail cleared.'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  Future<void> _clearAllAlertHistory() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Wipe All Alert History?'),
        content: const Text(
          'This will permanently remove all emergency alert records and evidence from both this device and your cloud account.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Wipe Everything'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      final user = context.read<AppAuthProvider>().user;
      if (user != null) {
        await context.read<AlertProvider>().clearAllAlerts(user.uid);
        await _refreshMetrics();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('All emergency alert history has been wiped.'),
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        appBar: AppBar(title: const Text('Privacy & Data Controls')),
        body: const Center(
          child: CircularProgressIndicator(color: AppColors.primary),
        ),
      );
    }

    final alertsCount = context.watch<AlertProvider>().alerts.length;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Privacy & Data Controls'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Refresh Metrics',
            onPressed: _refreshMetrics,
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // ── Data Sovereignty & Collection Controls ─────────────────────────
          _SectionHeader(title: 'DATA COLLECTION & SHARING'),
          _CardContainer(
            children: [
              _SwitchTile(
                icon: Icons.mic_rounded,
                title: 'Ambient Audio Recording',
                subtitle:
                    'Captures 20s of ambient microphone evidence when SOS is activated to document the emergency.',
                value: _audioEnabled,
                onChanged: _toggleAudio,
              ),
              const Divider(height: 1, indent: 56),
              _SwitchTile(
                icon: Icons.cloud_sync_rounded,
                title: 'Cloud Synchronization',
                subtitle:
                    'Syncs active alerts to Firebase for family live-tracking. When disabled, SOS runs 100% locally via direct SMS & phone calls.',
                value: _cloudSyncEnabled,
                onChanged: _toggleCloudSync,
              ),
              const Divider(height: 1, indent: 56),
              _SwitchTile(
                icon: Icons.lock_open_rounded,
                title: 'Lock-Screen Medical ID',
                subtitle:
                    'Permits emergency first responders to inspect your ICE digital medical card without phone passcode.',
                value: _isMedicalIdPublic,
                onChanged: _toggleMedicalPublic,
              ),
            ],
          ),

          const SizedBox(height: 20),

          // ── Auto-Retention Policies ────────────────────────────────────────
          _SectionHeader(title: 'AUTOMATIC DATA RETENTION'),
          _CardContainer(
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Automatic Data Expiration',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Rakshak Connect automatically purges old recordings and trail history from your device to respect your privacy and save storage.',
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Audio Retention Dropdown
                    Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Purge emergency audio after:',
                            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
                          ),
                        ),
                        const SizedBox(width: 8),
                        DropdownButton<int>(
                          value: _audioRetentionDays,
                          underline: const SizedBox(),
                          borderRadius: BorderRadius.circular(12),
                          dropdownColor: Theme.of(context).cardColor,
                          items: const [
                            DropdownMenuItem(value: 3, child: Text('3 Days')),
                            DropdownMenuItem(value: 7, child: Text('7 Days')),
                            DropdownMenuItem(value: 14, child: Text('14 Days')),
                            DropdownMenuItem(value: 30, child: Text('30 Days')),
                          ],
                          onChanged: _setAudioRetention,
                        ),
                      ],
                    ),
                    const Divider(height: 16),

                    // Location Retention Dropdown
                    Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Purge GPS trail history after:',
                            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
                          ),
                        ),
                        const SizedBox(width: 8),
                        DropdownButton<int>(
                          value: _locationRetentionDays,
                          underline: const SizedBox(),
                          borderRadius: BorderRadius.circular(12),
                          dropdownColor: Theme.of(context).cardColor,
                          items: const [
                            DropdownMenuItem(value: 7, child: Text('7 Days')),
                            DropdownMenuItem(value: 14, child: Text('14 Days')),
                            DropdownMenuItem(value: 30, child: Text('30 Days')),
                            DropdownMenuItem(value: 90, child: Text('90 Days')),
                          ],
                          onChanged: _setLocationRetention,
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    // Run Maintenance Now Button
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: _runMaintenanceNow,
                        icon: const Icon(Icons.cleaning_services_rounded, size: 18),
                        label: const Text('Run Retention Cleanup Now'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.primary,
                          side: const BorderSide(color: AppColors.primary),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 20),

          // ── Storage Metrics & Instant Wipe ────────────────────────────────
          _SectionHeader(title: 'DEVICE STORAGE & DATA WIPING'),
          _CardContainer(
            children: [
              // Audio Storage
              _StorageTile(
                icon: Icons.mic_external_on_rounded,
                title: 'Ambient Audio Files',
                subtitle: '$_audioCount file(s) on disk',
                sizeLabel: PrivacyService.formatBytes(_audioBytes),
                onClear: _audioCount > 0 ? _clearAudioFiles : null,
              ),
              const Divider(height: 1, indent: 56),

              // GPS Breadcrumb Trail
              _StorageTile(
                icon: Icons.timeline_rounded,
                title: 'GPS Breadcrumb Trail',
                subtitle: '$_trailCount points recorded',
                sizeLabel: PrivacyService.formatBytes(_trailBytes),
                onClear: _trailCount > 0 ? _clearBreadcrumbTrail : null,
              ),
              const Divider(height: 1, indent: 56),

              // Alert History
              _StorageTile(
                icon: Icons.history_edu_rounded,
                title: 'Emergency Alert History',
                subtitle: '$alertsCount alert(s) on record',
                sizeLabel: alertsCount > 0 ? 'Active' : 'Empty',
                onClear: alertsCount > 0 ? _clearAllAlertHistory : null,
              ),
            ],
          ),

          const SizedBox(height: 20),

          // ── Transparent Data Policy Card ──────────────────────────────────
          _PolicyCard(),

          const SizedBox(height: 24),
        ],
      ),
    );
  }
}

// ── Supporting UI Widgets ───────────────────────────────────────────────────

class _SectionHeader extends StatelessWidget {
  final String title;
  const _SectionHeader({required this.title});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Text(
        title,
        style: const TextStyle(
          fontWeight: FontWeight.w700,
          fontSize: 12,
          color: AppColors.textSecondary,
          letterSpacing: 1.0,
        ),
      ),
    );
  }
}

class _CardContainer extends StatelessWidget {
  final List<Widget> children;
  const _CardContainer({required this.children});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: AppColors.shadow,
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(children: children),
    );
  }
}

class _SwitchTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  const _SwitchTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppColors.primary.withAlpha(25),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: AppColors.primary, size: 22),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                    height: 1.3,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Switch(
            value: value,
            onChanged: onChanged,
            activeThumbColor: AppColors.primary,
          ),
        ],
      ),
    );
  }
}

class _StorageTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final String sizeLabel;
  final VoidCallback? onClear;

  const _StorageTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.sizeLabel,
    required this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppColors.primary.withAlpha(25),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: AppColors.primary, size: 20),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              sizeLabel,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const SizedBox(width: 8),
          IconButton(
            icon: const Icon(Icons.delete_outline_rounded, size: 20),
            color: onClear != null ? AppColors.error : AppColors.textHint,
            tooltip: 'Wipe Data',
            onPressed: onClear,
          ),
        ],
      ),
    );
  }
}

class _PolicyCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.primary.withAlpha(12),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.primary.withAlpha(40)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.shield_rounded, color: AppColors.primary, size: 22),
              SizedBox(width: 8),
              Text(
                'Rakshak Connect Privacy Charter',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                  color: AppColors.primary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _bulletItem(
            context,
            'Zero Telemetry Commercialization',
            'Your coordinates, audio clips, and medical records are never sold, advertised to, or shared with third parties.',
          ),
          const SizedBox(height: 8),
          _bulletItem(
            context,
            'Emergency-Only Sensor Access',
            'Microphone recording only initiates when SOS is explicitly triggered and automatically halts after 20 seconds.',
          ),
          const SizedBox(height: 8),
          _bulletItem(
            context,
            'Full Data Sovereignty',
            'You maintain the absolute right to wipe your location history, audio evidence, and alert records at any moment.',
          ),
        ],
      ),
    );
  }

  Widget _bulletItem(BuildContext context, String title, String description) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.only(top: 4, right: 8),
          child: Icon(Icons.check_circle_rounded, color: AppColors.success, size: 14),
        ),
        Expanded(
          child: RichText(
            text: TextSpan(
              style: TextStyle(
                fontSize: 12,
                color: Theme.of(context).colorScheme.onSurface.withAlpha(180),
                height: 1.3,
              ),
              children: [
                TextSpan(
                  text: '$title: ',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
                TextSpan(text: description),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
