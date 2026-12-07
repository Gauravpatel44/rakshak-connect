import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';
import '../../constants/app_colors.dart';
import '../../constants/app_strings.dart';
import '../../models/contact_model.dart';
import '../../models/sos_dispatch_result.dart';
import '../../providers/alert_provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/contact_provider.dart';

/// SOS alert sending screen with real-time progress and granular channel-level results
class SosAlertScreen extends StatefulWidget {
  const SosAlertScreen({super.key});

  @override
  State<SosAlertScreen> createState() => _SosAlertScreenState();
}

class _SosAlertScreenState extends State<SosAlertScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _pulseController;
  String _userId = '';
  String _userName = '';
  List<ContactModel> _contacts = [];

  // Guard so we only trigger SOS exactly once per screen open
  bool _triggered = false;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    )..repeat(reverse: true);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_triggered) return;

    final args =
        ModalRoute.of(context)?.settings.arguments as Map<String, dynamic>?;
    _userId = (args?['userId'] as String?) ?? '';
    _userName = (args?['userName'] as String?) ?? 'User';

    // Type-safe contacts extraction to prevent List<dynamic> casting exceptions
    final rawContacts = args?['contacts'];
    if (rawContacts is List<ContactModel>) {
      _contacts = List<ContactModel>.from(rawContacts);
    } else if (rawContacts is List) {
      _contacts = rawContacts.whereType<ContactModel>().toList();
    } else {
      _contacts = [];
    }

    // Fallback if launched from Home Screen widget or deep link
    if (_userId.isEmpty) {
      final auth = context.read<AppAuthProvider>();
      _userId = auth.user?.uid ?? '';
      if (_userName == 'User' || _userName.isEmpty) {
        _userName = auth.user?.name ?? 'User';
      }
    }
    if (_contacts.isEmpty) {
      _contacts =
          List<ContactModel>.from(context.read<ContactProvider>().contacts);
    }

    _triggered = true;
    WidgetsBinding.instance.addPostFrameCallback((_) => _triggerSOS());
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  Future<void> _triggerSOS() async {
    HapticFeedback.heavyImpact();
    // If contacts list is still empty, load immediately from local offline cache
    if (_contacts.isEmpty) {
      final contactProvider = context.read<ContactProvider>();
      await contactProvider.loadCachedContacts();
      _contacts = List<ContactModel>.from(contactProvider.contacts);
      if (mounted) setState(() {});
    }

    if (!mounted) return;

    if (_userId.isEmpty) {
      final auth = context.read<AppAuthProvider>();
      _userId = auth.user?.uid ?? '';
      if (_userName == 'User' || _userName.isEmpty) {
        _userName = auth.user?.name ?? 'User';
      }
    }

    if (!mounted) return;
    final alertProvider = context.read<AlertProvider>();
    await alertProvider.triggerSOS(
      userId: _userId,
      userName: _userName,
      contacts: _contacts,
    );
  }

  String _getStatusText(SosState state, AlertProvider provider) {
    switch (state) {
      case SosState.acquiringLocation:
        return 'Acquiring GPS location...';
      case SosState.savingLocally:
        return 'Persisting alert locally...';
      case SosState.dispatchingChannels:
        return 'Dispatching multi-channel alerts...';
      case SosState.callingEmergency:
        return 'Initiating emergency call...';
      case SosState.sending:
        return AppStrings.sosSending;
      case SosState.success:
        return 'Emergency Alert Fully Dispatched!';
      case SosState.partialSuccess:
        return 'Alert Partially Delivered';
      case SosState.failed:
        return provider.error?.isNotEmpty == true
            ? provider.error!
            : AppStrings.sosFailed;
      default:
        return AppStrings.sendEmergencyAlert;
    }
  }

  Color _getCircleColor(SosState state) {
    if (state == SosState.success) return AppColors.success;
    if (state == SosState.partialSuccess) return Colors.amber.shade700;
    if (state == SosState.failed) return AppColors.error;
    return AppColors.primary;
  }

  @override
  Widget build(BuildContext context) {
    final alertProvider = context.watch<AlertProvider>();
    final state = alertProvider.sosState;
    final dispatch = alertProvider.activeDispatchResult;
    final isDone = state == SosState.success ||
        state == SosState.partialSuccess ||
        state == SosState.failed;

    if (isDone && _pulseController.isAnimating) {
      _pulseController.stop();
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text(AppStrings.sendEmergencyAlert),
        automaticallyImplyLeading: !alertProvider.isSending,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          child: Column(
            children: [
              const SizedBox(height: 12),

              // ── Animated SOS Circle ─────────────────────────
              AnimatedBuilder(
                animation: _pulseController,
                builder: (_, child) => Transform.scale(
                  scale: alertProvider.isSending
                      ? 1.0 + _pulseController.value * 0.08
                      : 1.0,
                  child: child,
                ),
                child: Container(
                  width: 130,
                  height: 130,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: _getCircleColor(state),
                    boxShadow: [
                      BoxShadow(
                        color: _getCircleColor(state).withAlpha(80),
                        blurRadius: 26,
                        spreadRadius: 4,
                      ),
                    ],
                  ),
                  child: Center(
                    child: alertProvider.isSending
                        ? const CircularProgressIndicator(
                            color: Colors.white, strokeWidth: 3)
                        : Icon(
                            state == SosState.success
                                ? Icons.check_circle_outline_rounded
                                : state == SosState.partialSuccess
                                    ? Icons.warning_amber_rounded
                                    : state == SosState.failed
                                        ? Icons.error_outline_rounded
                                        : Icons.sos_rounded,
                            color: Colors.white,
                            size: 52,
                          ),
                  ),
                ),
              ),

              const SizedBox(height: 18),

              // ── Status Headline ──────────────────────────────
              Text(
                _getStatusText(state, alertProvider),
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: state == SosState.success
                      ? AppColors.success
                      : state == SosState.partialSuccess
                          ? Colors.amber.shade700
                          : state == SosState.failed
                              ? AppColors.error
                              : Theme.of(context).colorScheme.onSurface,
                ),
              ),

              const SizedBox(height: 20),

              // ── Granular Channel Status Card ─────────────────
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: state == SosState.partialSuccess
                        ? Colors.amber.shade700.withAlpha(80)
                        : Colors.transparent,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          '${AppStrings.alertWillBeSentTo} ${_contacts.length} Contacts',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                          ),
                        ),
                        if (dispatch?.batteryLevel != null &&
                            dispatch!.batteryLevel! >= 0)
                          Row(
                            children: [
                              Icon(
                                dispatch.isCharging
                                    ? Icons.battery_charging_full_rounded
                                    : Icons.battery_std_rounded,
                                size: 16,
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurface
                                    .withAlpha(160),
                              ),
                              const SizedBox(width: 4),
                              Text(
                                '${dispatch.batteryLevel}%',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: Theme.of(context)
                                      .colorScheme
                                      .onSurface
                                      .withAlpha(160),
                                ),
                              ),
                            ],
                          ),
                      ],
                    ),
                    const SizedBox(height: 14),

                    // 1. Location Fix
                    _ChannelCardRow(
                      icon: Icons.location_on_rounded,
                      title: 'Location Fix',
                      subtitle: dispatch != null
                          ? dispatch.locationFix.displayDescription
                          : (state == SosState.acquiringLocation
                              ? 'Acquiring GPS...'
                              : 'Pending acquisition'),
                      state: dispatch == null
                          ? _ChannelState.pending
                          : (dispatch.locationFix.hasCoordinates
                              ? _ChannelState.success
                              : _ChannelState.warning),
                    ),
                    const Divider(height: 18),

                    // 2. Emergency SMS
                    _ChannelCardRow(
                      icon: Icons.sms_rounded,
                      title: 'Emergency SMS',
                      subtitle: dispatch != null
                          ? '${dispatch.totalContactsNotified}/${_contacts.length} Notified (${dispatch.directSmsCount} Direct Sent)'
                          : (state == SosState.dispatchingChannels
                              ? 'Sending direct SMS...'
                              : 'Pending dispatch'),
                      state: dispatch == null
                          ? _ChannelState.pending
                          : (dispatch.totalContactsNotified > 0
                              ? _ChannelState.success
                              : _ChannelState.failed),
                    ),
                    const Divider(height: 18),

                    // 3. Emergency Call
                    _ChannelCardRow(
                      icon: Icons.phone_in_talk_rounded,
                      title: 'Emergency Call',
                      subtitle: dispatch != null
                          ? dispatch.callStatus.stateLabel
                          : (state == SosState.callingEmergency
                              ? 'Initiating call...'
                              : 'Pending'),
                      state: dispatch == null
                          ? _ChannelState.pending
                          : (dispatch.callStatus.isSuccessful
                              ? _ChannelState.success
                              : _ChannelState.failed),
                    ),
                    const Divider(height: 18),

                    // 4. Cloud Sync / Offline Queue
                    _ChannelCardRow(
                      icon: Icons.cloud_sync_rounded,
                      title: 'Cloud Sync',
                      subtitle: dispatch != null
                          ? dispatch.cloudSyncStatus.stateLabel
                          : 'Pending sync',
                      state: dispatch == null
                          ? _ChannelState.pending
                          : (dispatch.cloudSyncStatus.state == CloudSyncState.synced
                              ? _ChannelState.success
                              : _ChannelState.warning),
                    ),
                    const Divider(height: 18),

                    // 5. WhatsApp (Favorite Contact)
                    _ChannelCardRow(
                      icon: Icons.chat_rounded,
                      title: 'WhatsApp Alert',
                      subtitle: dispatch != null
                          ? dispatch.whatsAppStatus.stateLabel
                          : 'Pending',
                      state: dispatch == null
                          ? _ChannelState.pending
                          : (dispatch.whatsAppStatus.state ==
                                  WhatsAppDeliveryState.launched
                              ? _ChannelState.success
                              : _ChannelState.neutral),
                    ),
                  ],
                ),
              ).animate().fadeIn(delay: 200.ms),

              // Zero-Internet Info Banner
              if (alertProvider.isOfflineMode && isDone)
                Container(
                  margin: const EdgeInsets.only(top: 14),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: Colors.amber.shade900.withAlpha(35),
                    borderRadius: BorderRadius.circular(12),
                    border:
                        Border.all(color: Colors.amber.shade700.withAlpha(80)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.cloud_off_rounded,
                          color: Colors.amber, size: 20),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Zero-Internet SOS: Direct SMS dispatched via satellite GPS. Alert cached locally and will auto-sync when online.',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                            color: Theme.of(context).colorScheme.onSurface,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

              const SizedBox(height: 24),

              // ── Action Buttons ───────────────────────────────
              if (isDone)
                Column(
                  children: [
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: () {
                          context.read<AlertProvider>().resetSosState();
                          Navigator.of(context).pop();
                        },
                        child: const Text('Back to Home'),
                      ),
                    ),
                    if (state == SosState.failed ||
                        state == SosState.partialSuccess) ...[
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton(
                          onPressed: () {
                            context.read<AlertProvider>().resetSosState();
                            _triggerSOS();
                          },
                          child: const Text('Retry Dispatch'),
                        ),
                      ),
                    ],
                  ],
                )
              else
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    onPressed: () {
                      HapticFeedback.mediumImpact();
                      context.read<AlertProvider>().cancelSOS();
                      Navigator.of(context).pop();
                    },
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: AppColors.error),
                      foregroundColor: AppColors.error,
                    ),
                    child: const Text(AppStrings.cancelAlert),
                  ),
                ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }
}

enum _ChannelState { pending, success, warning, failed, neutral }

class _ChannelCardRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final _ChannelState state;

  const _ChannelCardRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.state,
  });

  Widget _buildTrailing() {
    switch (state) {
      case _ChannelState.pending:
        return const SizedBox(
          width: 16,
          height: 16,
          child: CircularProgressIndicator(
            strokeWidth: 2,
            color: AppColors.primary,
          ),
        );
      case _ChannelState.success:
        return const Icon(Icons.check_circle_rounded,
            color: AppColors.success, size: 18);
      case _ChannelState.warning:
        return const Icon(Icons.info_rounded, color: Colors.amber, size: 18);
      case _ChannelState.failed:
        return const Icon(Icons.cancel_rounded,
            color: AppColors.error, size: 18);
      case _ChannelState.neutral:
        return const Icon(Icons.remove_circle_outline_rounded,
            color: Colors.grey, size: 18);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(
          icon,
          color: Theme.of(context).colorScheme.onSurface.withAlpha(160),
          size: 20,
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: TextStyle(
                  fontSize: 11,
                  color: Theme.of(context).colorScheme.onSurface.withAlpha(140),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        _buildTrailing(),
      ],
    );
  }
}
