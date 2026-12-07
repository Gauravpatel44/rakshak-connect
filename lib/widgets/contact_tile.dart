import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../constants/app_colors.dart';
import '../models/contact_model.dart';

import '../services/direct_call_service.dart';

import 'package:provider/provider.dart';
import '../providers/performance_provider.dart';

/// List tile for a single emergency contact with call, SMS, and favorite buttons
class ContactTile extends StatelessWidget {
  final ContactModel contact;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback onToggleFavorite;

  const ContactTile({
    super.key,
    required this.contact,
    required this.onEdit,
    required this.onDelete,
    required this.onToggleFavorite,
  });

  Future<void> _call() async {
    await DirectCallService.makeCall(contact.phone);
  }

  Future<void> _sms() async {
    final uri = Uri.parse('sms:${contact.phone}');
    if (await canLaunchUrl(uri)) await launchUrl(uri);
  }

  @override
  Widget build(BuildContext context) {
    final elevation = context.select<PerformanceProvider?, double>(
      (p) => p?.cardElevation ?? 2.0,
    );

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
      child: PhysicalModel(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(16),
        elevation: elevation,
        shadowColor: AppColors.shadow,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onEdit,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                // Avatar with Primary star indicator
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    CircleAvatar(
                      radius: 22,
                      backgroundColor: contact.isFavorite
                          ? const Color(0xFFE65100)
                          : AppColors.primary,
                      child: Text(
                        contact.initials,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
                    ),
                    if (contact.isFavorite)
                      Positioned(
                        right: -2,
                        bottom: -2,
                        child: Container(
                          padding: const EdgeInsets.all(2),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFB300),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: Theme.of(context).cardColor,
                              width: 1.5,
                            ),
                          ),
                          child: const Icon(
                            Icons.star_rounded,
                            size: 11,
                            color: Colors.white,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(width: 12),

                // Contact Details: Name, Phone, and Badges
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Contact Name: Full width, bold, high-contrast
                      Text(
                        contact.name,
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15.5,
                          color: Theme.of(context).colorScheme.onSurface,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 3),
                      // Fully visible phone number
                      Text(
                        contact.phone,
                        style: TextStyle(
                          fontSize: 13,
                          color: Theme.of(context).colorScheme.onSurface.withAlpha(160),
                          fontWeight: FontWeight.w500,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 5),
                      // Badges row: Priority Responder status + Relationship tag
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          // Priority Badge (PRIMARY / SECONDARY)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                            decoration: BoxDecoration(
                              color: contact.isFavorite
                                  ? const Color(0xFFFFB300).withAlpha(35)
                                  : Colors.grey.withAlpha(25),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                color: contact.isFavorite
                                    ? const Color(0xFFFFB300).withAlpha(120)
                                    : Colors.grey.withAlpha(50),
                                width: 1,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  contact.isFavorite ? Icons.star_rounded : Icons.shield_outlined,
                                  size: 10.5,
                                  color: contact.isFavorite ? const Color(0xFFFFB300) : Colors.grey,
                                ),
                                const SizedBox(width: 3),
                                Text(
                                  contact.isFavorite ? 'PRIMARY' : 'SECONDARY',
                                  style: TextStyle(
                                    fontSize: 8.5,
                                    fontWeight: FontWeight.bold,
                                    letterSpacing: 0.2,
                                    color: contact.isFavorite ? const Color(0xFFFFB300) : Colors.grey,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          // Relationship tag
                          if (contact.relationship.isNotEmpty)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                              decoration: BoxDecoration(
                                color: Theme.of(context).colorScheme.surfaceContainerHighest,
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(
                                  color: Theme.of(context).colorScheme.onSurface.withAlpha(25),
                                  width: 0.5,
                                ),
                              ),
                              child: Text(
                                contact.relationship,
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w500,
                                  color: Theme.of(context).colorScheme.onSurface.withAlpha(180),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),

                const SizedBox(width: 8),

                // Trailing Action Buttons
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Quick 1-tap Primary toggle button
                    IconButton(
                      icon: Icon(
                        contact.isFavorite ? Icons.star_rounded : Icons.star_outline_rounded,
                        color: contact.isFavorite ? const Color(0xFFFFB300) : Colors.grey,
                        size: 22,
                      ),
                      tooltip: contact.isFavorite ? 'Primary Responder' : 'Set as Primary Responder',
                      onPressed: onToggleFavorite,
                      constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                      padding: EdgeInsets.zero,
                    ),
                    const SizedBox(width: 2),
                    // Direct Call button
                    _IconBtn(
                      icon: Icons.phone_rounded,
                      color: AppColors.success,
                      onTap: _call,
                    ),
                    // More options
                    PopupMenuButton<String>(
                      icon: const Icon(Icons.more_vert, color: AppColors.textSecondary),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                      onSelected: (value) {
                        if (value == 'sms') _sms();
                        if (value == 'edit') onEdit();
                        if (value == 'delete') onDelete();
                        if (value == 'favorite') onToggleFavorite();
                      },
                      itemBuilder: (_) => [
                const PopupMenuItem(
                  value: 'sms',
                  child: Row(
                    children: [
                      Icon(Icons.message_rounded, color: AppColors.accent, size: 20),
                      SizedBox(width: 8),
                      Text('Send SMS'),
                    ],
                  ),
                ),
                PopupMenuItem(
                  value: 'favorite',
                  child: Row(
                    children: [
                      Icon(
                        contact.isFavorite ? Icons.star : Icons.star_border,
                        color: AppColors.warning,
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      Text(contact.isFavorite ? 'Demote to Secondary' : 'Set as Primary Responder'),
                    ],
                  ),
                ),
                const PopupMenuItem(
                  value: 'edit',
                  child: Row(
                    children: [
                      Icon(Icons.edit_rounded, color: AppColors.accent, size: 20),
                      SizedBox(width: 8),
                      Text('Edit'),
                    ],
                  ),
                ),
                const PopupMenuItem(
                  value: 'delete',
                  child: Row(
                    children: [
                      Icon(Icons.delete_rounded, color: AppColors.error, size: 20),
                      SizedBox(width: 8),
                      Text('Delete', style: TextStyle(color: AppColors.error)),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ],
    ),
  ),
),
),
);
  }
}

class _IconBtn extends StatelessWidget {
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const _IconBtn({
    required this.icon,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: color.withAlpha(25),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Icon(icon, color: color, size: 20),
      ),
    );
  }
}
