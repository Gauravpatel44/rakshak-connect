import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../constants/app_colors.dart';
import '../../models/medical_profile_model.dart';
import '../../services/direct_call_service.dart';
import '../../providers/auth_provider.dart';
import '../../providers/contact_provider.dart';
import '../../providers/medical_profile_provider.dart';

/// Dedicated read-only First Responder Medical ID screen accessible during emergencies
class EmergencyMedicalIdScreen extends StatefulWidget {
  const EmergencyMedicalIdScreen({super.key});

  @override
  State<EmergencyMedicalIdScreen> createState() =>
      _EmergencyMedicalIdScreenState();
}

class _EmergencyMedicalIdScreenState extends State<EmergencyMedicalIdScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final user = context.read<AppAuthProvider>().user;
      if (user != null) {
        context.read<MedicalProfileProvider>().loadProfile(user.uid);
        context.read<ContactProvider>().loadContacts(user.uid);
      }
    });
  }

  Future<void> _makeCall(String phone) async {
    if (phone.trim().isEmpty) return;
    await DirectCallService.makeCall(phone);
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AppAuthProvider>();
    final medicalProvider = context.watch<MedicalProfileProvider>();
    final contactProvider = context.watch<ContactProvider>();
    final user = auth.user;
    final profile = medicalProvider.profile ??
        MedicalProfileModel.empty(user?.uid ?? '');
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF10141D) : const Color(0xFFF4F6F9),
      appBar: AppBar(
        backgroundColor: const Color(0xFFD32F2F),
        foregroundColor: Colors.white,
        elevation: 0,
        title: const Text(
          'EMERGENCY MEDICAL ID',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            letterSpacing: 1.0,
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.close_rounded),
            tooltip: 'Exit Emergency View',
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
      ),
      body: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // ── Paramedic Notice Banner ────────────────────────────
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: const Color(0xFFD32F2F).withAlpha(isDark ? 40 : 25),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFD32F2F).withAlpha(120)),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.medical_services_rounded,
                    color: isDark ? const Color(0xFFFF8A80) : const Color(0xFFD32F2F),
                    size: 24,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'IN CASE OF EMERGENCY (ICE)',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 0.5,
                            color: isDark ? const Color(0xFFFF8A80) : const Color(0xFFD32F2F),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'This patient profile is provided for first responders, paramedics, and hospital personnel.',
                          style: TextStyle(
                            fontSize: 11,
                            height: 1.3,
                            color: isDark ? Colors.white70 : Colors.black87,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // ── Patient & Blood Group Card ─────────────────────────
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Theme.of(context).cardColor,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.grey.withAlpha(40)),
                boxShadow: const [
                  BoxShadow(
                    color: Colors.black12,
                    blurRadius: 8,
                    offset: Offset(0, 2),
                  ),
                ],
              ),
              child: Row(
                children: [
                  // Blood group badge
                  Container(
                    width: 72,
                    height: 72,
                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0xFFD32F2F),
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFFD32F2F).withAlpha(100),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Text(
                          'BLOOD',
                          style: TextStyle(
                            color: Colors.white70,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 0.8,
                          ),
                        ),
                        const SizedBox(height: 2),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            profile.bloodGroup.isNotEmpty ? profile.bloodGroup : '?',
                            maxLines: 1,
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: (profile.bloodGroup.length > 3) ? 14 : 26,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 16),
                  // Name and donor status
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          user?.name ?? 'Emergency Patient',
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: profile.isOrganDonor
                                    ? const Color(0xFF388E3C).withAlpha(25)
                                    : Colors.grey.withAlpha(25),
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(
                                  color: profile.isOrganDonor
                                      ? const Color(0xFF388E3C).withAlpha(120)
                                      : Colors.grey.withAlpha(50),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    profile.isOrganDonor
                                        ? Icons.favorite_rounded
                                        : Icons.cancel_outlined,
                                    size: 12,
                                    color: profile.isOrganDonor
                                        ? const Color(0xFF388E3C)
                                        : Colors.grey,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    profile.isOrganDonor
                                        ? 'ORGAN DONOR'
                                        : 'NOT AN ORGAN DONOR',
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.bold,
                                      color: profile.isOrganDonor
                                          ? const Color(0xFF388E3C)
                                          : Colors.grey,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // ── Critical Alerts (Allergies & Conditions) ───────────
            _buildSectionHeader('CRITICAL MEDICAL ALERTS'),
            _buildAlertCard(
              title: 'Allergies & Reactions',
              content: profile.allergies.isNotEmpty
                  ? profile.allergies
                  : 'No known allergies reported',
              icon: Icons.warning_amber_rounded,
              isCritical: profile.allergies.isNotEmpty,
              cardColor: isDark ? const Color(0xFF2A1B1B) : const Color(0xFFFFF3E0),
              textColor: isDark ? const Color(0xFFFFB74D) : const Color(0xFFE65100),
            ),
            const SizedBox(height: 8),
            _buildAlertCard(
              title: 'Medical Conditions',
              content: profile.medicalConditions.isNotEmpty
                  ? profile.medicalConditions
                  : 'No pre-existing conditions reported',
              icon: Icons.local_hospital_rounded,
              isCritical: profile.medicalConditions.isNotEmpty,
              cardColor: Theme.of(context).cardColor,
              textColor: Theme.of(context).colorScheme.onSurface,
            ),
            const SizedBox(height: 8),
            _buildAlertCard(
              title: 'Current Medications',
              content: profile.medications.isNotEmpty
                  ? profile.medications
                  : 'None reported',
              icon: Icons.medication_rounded,
              isCritical: false,
              cardColor: Theme.of(context).cardColor,
              textColor: Theme.of(context).colorScheme.onSurface,
            ),
            const SizedBox(height: 14),

            // ── Health Insurance Card ─────────────────────────────
            if (profile.insuranceProvider.isNotEmpty) ...[
              _buildSectionHeader('HEALTH INSURANCE'),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Theme.of(context).cardColor,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Colors.blue.withAlpha(60)),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.blue.withAlpha(25),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.shield_rounded,
                          color: Colors.blue, size: 20),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            profile.insuranceProvider,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                            ),
                          ),
                          if (profile.insurancePolicyNumber.isNotEmpty)
                            Text(
                              'Policy / TPA ID: ${profile.insurancePolicyNumber}',
                              style: TextStyle(
                                fontSize: 12,
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurface
                                    .withAlpha(160),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
            ],

            // ── Primary Doctor Call Button ─────────────────────────
            if (profile.emergencyDoctorPhone.isNotEmpty) ...[
              _buildSectionHeader('PRIMARY PHYSICIAN'),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Theme.of(context).cardColor,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFF388E3C).withAlpha(60)),
                ),
                child: Row(
                  children: [
                    const CircleAvatar(
                      backgroundColor: Color(0xFF388E3C),
                      foregroundColor: Colors.white,
                      radius: 20,
                      child: Icon(Icons.medical_services_rounded, size: 20),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            profile.emergencyDoctorName.isNotEmpty
                                ? profile.emergencyDoctorName
                                : 'Primary Doctor',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                            ),
                          ),
                          Text(
                            profile.emergencyDoctorPhone,
                            style: const TextStyle(
                              fontSize: 12,
                              color: Colors.grey,
                            ),
                          ),
                        ],
                      ),
                    ),
                    ElevatedButton.icon(
                      onPressed: () => _makeCall(profile.emergencyDoctorPhone),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF388E3C),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      icon: const Icon(Icons.phone_rounded, size: 16),
                      label: const Text('CALL', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
            ],

            // ── Emergency Contacts List ────────────────────────────
            _buildSectionHeader('EMERGENCY CONTACTS (ICE)'),
            if (contactProvider.contacts.isEmpty)
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Theme.of(context).cardColor,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Center(
                  child: Text(
                    'No emergency contacts configured.',
                    style: TextStyle(color: Colors.grey, fontSize: 12),
                  ),
                ),
              )
            else
              ...contactProvider.contacts.map((contact) {
                return Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Theme.of(context).cardColor,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: contact.isFavorite
                          ? const Color(0xFFFFB300).withAlpha(120)
                          : Colors.grey.withAlpha(30),
                      width: contact.isFavorite ? 1.5 : 1.0,
                    ),
                  ),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 20,
                        backgroundColor: contact.isFavorite
                            ? const Color(0xFFFFB300)
                            : AppColors.primary,
                        foregroundColor: Colors.white,
                        child: Text(
                          contact.initials,
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Text(
                                  contact.name,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 13.5,
                                  ),
                                ),
                                if (contact.isFavorite) ...[
                                  const SizedBox(width: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFFFB300).withAlpha(30),
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: const Text(
                                      'PRIMARY',
                                      style: TextStyle(
                                        fontSize: 9,
                                        fontWeight: FontWeight.bold,
                                        color: Color(0xFFFFB300),
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            Text(
                              '${contact.relationship.isNotEmpty ? "${contact.relationship} • " : ""}${contact.phone}',
                              style: const TextStyle(fontSize: 11.5, color: Colors.grey),
                            ),
                          ],
                        ),
                      ),
                      ElevatedButton.icon(
                        onPressed: () => _makeCall(contact.phone),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFD32F2F),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        icon: const Icon(Icons.phone_rounded, size: 15),
                        label: const Text('CALL', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11.5)),
                      ),
                    ],
                  ),
                );
              }),

            const SizedBox(height: 20),
            // Call Emergency Services 112 Universal Button
            ElevatedButton.icon(
              onPressed: () => _makeCall('112'),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFB71C1C),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              icon: const Icon(Icons.call_rounded, size: 20),
              label: const Text(
                'CALL EMERGENCY SERVICES (112)',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 0.5,
                ),
              ),
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 6),
      child: Text(
        title,
        style: const TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.bold,
          letterSpacing: 0.8,
          color: Colors.grey,
        ),
      ),
    );
  }

  Widget _buildAlertCard({
    required String title,
    required String content,
    required IconData icon,
    required bool isCritical,
    required Color cardColor,
    required Color textColor,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isCritical
              ? const Color(0xFFE65100).withAlpha(100)
              : Colors.grey.withAlpha(40),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: textColor),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: textColor,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  content,
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.3,
                    color: textColor,
                    fontWeight: isCritical ? FontWeight.bold : FontWeight.normal,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
