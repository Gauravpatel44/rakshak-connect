import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../../constants/app_colors.dart';
import '../../constants/app_strings.dart';

/// Emergency tips screen — first aid, fire safety, and disaster guidance
class EmergencyTipsScreen extends StatelessWidget {
  const EmergencyTipsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text(AppStrings.emergencyTips)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _TipCategory(
            icon: Icons.medical_services_rounded,
            title: AppStrings.firstAid,
            color: AppColors.success,
            tips: const [
              _TipItem(Icons.phone_in_talk_rounded, 'Call 108 immediately for any medical emergency.'),
              _TipItem(Icons.air_rounded, 'For unconscious person — check breathing, place in recovery position.'),
              _TipItem(Icons.healing_rounded, 'Apply firm pressure on wounds to stop bleeding.'),
              _TipItem(Icons.water_drop_rounded, 'For burns — cool with running water for 10 minutes.'),
              _TipItem(Icons.medication_rounded, 'Do NOT give food or water to unconscious person.'),
              _TipItem(Icons.psychology_rounded, 'For head injuries — keep still, avoid movement.'),
              _TipItem(Icons.favorite_rounded, 'Learn CPR — 30 chest compressions + 2 rescue breaths.'),
            ],
          ).animate().fadeIn(delay: 100.ms).slideY(begin: 0.1),

          const SizedBox(height: 12),

          _TipCategory(
            icon: Icons.local_fire_department_rounded,
            title: AppStrings.fireSafety,
            color: AppColors.primary,
            tips: const [
              _TipItem(Icons.stairs_rounded, 'Never use lifts during a fire — always use stairs.'),
              _TipItem(Icons.accessible_forward_rounded, 'Stay low to avoid smoke — crawl if necessary.'),
              _TipItem(Icons.meeting_room_rounded, 'Never open a hot door — feel it first with the back of your hand.'),
              _TipItem(Icons.phone_in_talk_rounded, 'Call 101 immediately on discovering fire.'),
              _TipItem(Icons.fire_extinguisher_rounded, 'Use fire extinguisher: PASS — Pull, Aim, Squeeze, Sweep.'),
              _TipItem(Icons.door_back_door_rounded, 'Close doors behind you to slow fire spread.'),
              _TipItem(Icons.directions_run_rounded, 'Escape first, then call for help — never go back for belongings.'),
            ],
          ).animate().fadeIn(delay: 200.ms).slideY(begin: 0.1),

          const SizedBox(height: 12),

          _TipCategory(
            icon: Icons.crisis_alert_rounded,
            title: AppStrings.disasterGuidance,
            color: const Color(0xFF9C27B0),
            tips: const [
              _TipItem(Icons.vibration_rounded, 'Earthquake: DROP, COVER, HOLD ON. Stay away from windows.'),
              _TipItem(Icons.flood_rounded, 'Flood: Move to higher ground immediately. Avoid floodwater.'),
              _TipItem(Icons.storm_rounded, 'Cyclone: Stay indoors, away from windows. Follow evacuation orders.'),
              _TipItem(Icons.terrain_rounded, 'Landslide: Move away from the path. Call 1078.'),
              _TipItem(Icons.medical_information_rounded, 'Keep emergency kit: water, food, torch, first aid for 3 days.'),
              _TipItem(Icons.contact_phone_rounded, 'Save emergency numbers: Police 112, Ambulance 108, NDRF 1078.'),
              _TipItem(Icons.home_work_rounded, 'Know your nearest evacuation shelter location.'),
            ],
          ).animate().fadeIn(delay: 300.ms).slideY(begin: 0.1),

          const SizedBox(height: 24),

          // ── Important Numbers Card ──────────────────────
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [AppColors.primary, AppColors.primaryDark],
              ),
              borderRadius: BorderRadius.circular(18),
              boxShadow: [
                BoxShadow(
                  color: AppColors.primary.withAlpha(70),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.phone_in_talk_rounded,
                        color: Colors.white, size: 24),
                    SizedBox(width: 10),
                    Text(
                      'Emergency Numbers',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 17,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                ...const [
                  ['Police', '112'],
                  ['Ambulance', '108'],
                  ['Fire Brigade', '101'],
                  ['Women Helpline', '1091'],
                  ['NDRF Disaster Helpline', '1078'],
                  ['Child Helpline', '1098'],
                ].map(
                  (item) => Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          item[0],
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withAlpha(40),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            item[1],
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ).animate().fadeIn(delay: 400.ms).slideY(begin: 0.1),
        ],
      ),
    );
  }
}

class _TipItem {
  final IconData icon;
  final String text;

  const _TipItem(this.icon, this.text);
}

class _TipCategory extends StatefulWidget {
  final IconData icon;
  final String title;
  final Color color;
  final List<_TipItem> tips;

  const _TipCategory({
    required this.icon,
    required this.title,
    required this.color,
    required this.tips,
  });

  @override
  State<_TipCategory> createState() => _TipCategoryState();
}

class _TipCategoryState extends State<_TipCategory> {
  bool _expanded = true;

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
      child: Column(
        children: [
          // ── Header ────────────────────────────────────────
          InkWell(
            onTap: () => setState(() => _expanded = !_expanded),
            borderRadius: BorderRadius.circular(18),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: widget.color.withAlpha(25),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child:
                        Icon(widget.icon, color: widget.color, size: 22),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      widget.title,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 16,
                      ),
                    ),
                  ),
                  Icon(
                    _expanded
                        ? Icons.keyboard_arrow_up_rounded
                        : Icons.keyboard_arrow_down_rounded,
                    color: AppColors.textSecondary,
                  ),
                ],
              ),
            ),
          ),

          // ── Tips List ─────────────────────────────────────
          if (_expanded) ...[
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: widget.tips
                    .map(
                      (tip) => Padding(
                        padding: const EdgeInsets.symmetric(vertical: 5),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              tip.icon,
                              size: 16,
                              color: widget.color,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                tip.text,
                                style: TextStyle(
                                  fontSize: 13.5,
                                  color: Theme.of(context).colorScheme.onSurface,
                                  height: 1.45,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                    .toList(),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
