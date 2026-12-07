import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../constants/app_colors.dart';
import '../models/government_service_model.dart';
import '../providers/performance_provider.dart';
import '../services/direct_call_service.dart';

/// Card displaying a government emergency service with a call button
class GovernmentServiceCard extends StatelessWidget {
  final GovernmentServiceModel service;

  const GovernmentServiceCard({super.key, required this.service});

  Future<void> _dial() async {
    await DirectCallService.makeCall(service.phoneNumber);
  }

  @override
  Widget build(BuildContext context) {
    final elevation = context.select<PerformanceProvider?, double>(
      (p) => p?.cardElevation ?? 2.0,
    );

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: PhysicalModel(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(16),
        elevation: elevation,
        shadowColor: AppColors.shadow,
        child: Material(
          color: Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: _dial,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              children: [
                // ── Service Icon ─────────────────────────
                Container(
                  width: 50,
                  height: 50,
                  decoration: BoxDecoration(
                    color: service.iconColor.withAlpha(25),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(
                    service.icon,
                    color: service.iconColor,
                    size: 26,
                  ),
                ),
                const SizedBox(width: 14),

                // ── Name & Description ────────────────────
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        service.name,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        service.description,
                        style: const TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),

                // ── Phone Number + Call Button ────────────
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      service.phoneNumber,
                      style: TextStyle(
                        color: service.iconColor,
                        fontWeight: FontWeight.bold,
                        fontSize: 18,
                      ),
                    ),
                    const SizedBox(height: 4),
                    GestureDetector(
                      onTap: _dial,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 4),
                        decoration: BoxDecoration(
                          color: AppColors.primary,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: const [
                            Icon(Icons.call, color: Colors.white, size: 14),
                            SizedBox(width: 4),
                            Text(
                              'CALL',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
}
