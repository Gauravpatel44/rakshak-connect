import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../constants/app_colors.dart';
import '../../constants/app_routes.dart';
import '../../constants/app_strings.dart';
import '../../localization/app_localizations.dart';
import '../../providers/locale_provider.dart';
import '../../providers/theme_provider.dart';
import '../../providers/performance_provider.dart';
import '../../services/adaptive_performance_service.dart';
import '../../widgets/terms_and_conditions_dialog.dart';

/// Settings screen with dark mode, notifications, language selection, and info links
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final themeProvider = context.watch<ThemeProvider>();
    final localeProvider = context.watch<LocaleProvider>();
    final perfProvider = context.watch<PerformanceProvider>();
    final activeLang = AppLocalizations.supportedLanguages.firstWhere(
      (l) => l.code == localeProvider.locale.languageCode,
      orElse: () => AppLocalizations.supportedLanguages.first,
    );

    return Scaffold(
      appBar: AppBar(title: const Text(AppStrings.settings)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // ── Preferences Section ───────────────────────────
          _SettingSection(
            title: 'Preferences',
            children: [
              // Dark Mode Toggle
              _ToggleTile(
                icon: Icons.dark_mode_rounded,
                label: AppStrings.darkMode,
                value: themeProvider.isDark,
                onChanged: (_) => themeProvider.toggleTheme(),
              ),
              // Notifications Toggle
              _ToggleTile(
                icon: Icons.notifications_rounded,
                label: AppStrings.notifications,
                value: themeProvider.notificationsEnabled,
                onChanged: (_) => themeProvider.toggleNotifications(),
              ),
              // Language Selector
              _NavTile(
                icon: Icons.language_rounded,
                label: AppStrings.language,
                trailing: '${activeLang.nativeName} (${activeLang.code.toUpperCase()})',
                onTap: () =>
                    Navigator.of(context).pushNamed(AppRoutes.language),
              ),
            ],
          ),

          const SizedBox(height: 16),

          // ── Performance & Battery Section ─────────────────
          _SettingSection(
            title: 'Performance & Battery',
            children: [
              _NavTile(
                icon: Icons.speed_rounded,
                label: 'Performance Mode',
                trailing: perfProvider.setting.label,
                onTap: () => _showPerformanceModeDialog(context, perfProvider),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 2, 16, 12),
                child: Row(
                  children: [
                    Icon(
                      Icons.memory_rounded,
                      size: 14,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Active: ${perfProvider.profile.displayName} • ${perfProvider.hardware.totalRamMb ~/ 1024}GB RAM (${perfProvider.hardware.cpuCores} Cores)',
                        style: TextStyle(
                          fontSize: 12,
                          color: Theme.of(context).colorScheme.onSurface.withAlpha(160),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 16),

          // ── Privacy & Data Section ────────────────────────
          _SettingSection(
            title: 'Privacy & Data',
            children: [
              _NavTile(
                icon: Icons.shield_rounded,
                label: 'Privacy & Data Controls',
                trailing: 'Manage',
                onTap: () =>
                    Navigator.of(context).pushNamed(AppRoutes.privacySettings),
              ),
            ],
          ),

          const SizedBox(height: 16),

          // ── About Section ─────────────────────────────────
          _SettingSection(
            title: 'About',
            children: [
              _NavTile(
                icon: Icons.policy_rounded,
                label: AppStrings.privacyPolicy,
                onTap: () => TermsAndConditionsDialog.show(
                  context,
                  initialTab: 1,
                  showAcceptButton: false,
                ),
              ),
              _NavTile(
                icon: Icons.description_rounded,
                label: AppStrings.termsConditions,
                onTap: () => TermsAndConditionsDialog.show(
                  context,
                  initialTab: 0,
                  showAcceptButton: false,
                ),
              ),
              _NavTile(
                icon: Icons.info_outline_rounded,
                label: AppStrings.aboutApp,
                trailing: AppStrings.version,
                onTap: () => _showAbout(context),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _showAbout(BuildContext context) {
    showAboutDialog(
      context: context,
      applicationName: AppStrings.appName,
      applicationVersion: '1.0.0',
      applicationLegalese:
          '© 2024 Rakshak Connect. All rights reserved.\nBuilt with Flutter & Firebase.',
    );
  }
}

// ── Section Container ──────────────────────────────────────

class _SettingSection extends StatelessWidget {
  final String title;
  final List<Widget> children;

  const _SettingSection({required this.title, required this.children});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
          child: Text(
            title.toUpperCase(),
            style: const TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 12,
              color: AppColors.textSecondary,
              letterSpacing: 1,
            ),
          ),
        ),
        Container(
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: AppColors.shadow,
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          // BUG-07 fix: use asMap().entries instead of indexOf to avoid O(n²)
          // and incorrect divider placement when two tiles are structurally equal.
          child: Column(
            children: children.asMap().entries.map((entry) {
              final idx = entry.key;
              final child = entry.value;
              return Column(
                children: [
                  child,
                  if (idx < children.length - 1)
                    const Divider(height: 1, indent: 56),
                ],
              );
            }).toList(),
          ),
        ),
      ],
    );
  }
}

// ── Toggle Tile ────────────────────────────────────────────

class _ToggleTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  const _ToggleTile({
    required this.icon,
    required this.label,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: _SettingIcon(icon: icon),
      title: Text(label, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
      trailing: Switch(
        value: value,
        onChanged: onChanged,
        activeThumbColor: AppColors.primary,
      ),
    );
  }
}

// ── Navigation Tile ────────────────────────────────────────

class _NavTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final String? trailing;
  final VoidCallback onTap;

  const _NavTile({
    required this.icon,
    required this.label,
    this.trailing,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: _SettingIcon(icon: icon),
      title: Text(label, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (trailing != null)
            Text(trailing!,
                style: const TextStyle(
                    color: AppColors.textSecondary, fontSize: 12)),
          const SizedBox(width: 4),
          const Icon(Icons.arrow_forward_ios_rounded,
              size: 12, color: AppColors.textHint),
        ],
      ),
      onTap: onTap,
    );
  }
}

class _SettingIcon extends StatelessWidget {
  final IconData icon;
  const _SettingIcon({required this.icon});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 36,
      height: 36,
      decoration: BoxDecoration(
        // BUG-08 fix: use theme-aware color so icon container looks correct in dark mode
        color: Theme.of(context).colorScheme.primaryContainer,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Icon(icon, color: AppColors.primary, size: 20),
    );
  }
}

void _showPerformanceModeDialog(
  BuildContext context,
  PerformanceProvider provider,
) {
  showDialog(
    context: context,
    builder: (ctx) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      title: const Row(
        children: [
          Icon(Icons.speed_rounded, color: AppColors.primary),
          SizedBox(width: 8),
          Text('Performance Mode', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: PerformanceModeSetting.values.map((setting) {
          final isSelected = provider.setting == setting;
          // ignore: deprecated_member_use
          return RadioListTile<PerformanceModeSetting>(
            value: setting,
            // ignore: deprecated_member_use
            groupValue: provider.setting,
            activeColor: AppColors.primary,
            title: Text(
              setting.label,
              style: TextStyle(
                fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                fontSize: 14,
              ),
            ),
            subtitle: Text(
              setting == PerformanceModeSetting.auto
                  ? 'Automatically adapts rendering & effects to device RAM and processor capability.'
                  : setting == PerformanceModeSetting.low
                      ? 'Single pulse ripple, zero blur, minimal battery drain. Best for older phones.'
                      : setting == PerformanceModeSetting.balanced
                          ? 'Moderate shadows and fluid animations for steady 60 FPS.'
                          : 'Full 3-ring ripples and rich ambient depth.',
              style: const TextStyle(fontSize: 11),
            ),
            // ignore: deprecated_member_use
            onChanged: (val) {
              if (val != null) {
                provider.setMode(val);
                Navigator.of(ctx).pop();
              }
            },
          );
        }).toList(),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(),
          child: const Text('Close'),
        ),
      ],
    ),
  );
}

