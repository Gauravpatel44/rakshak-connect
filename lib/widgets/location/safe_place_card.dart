import 'package:flutter/material.dart';
import '../../constants/app_colors.dart';
import '../../models/safe_place_model.dart';

/// Reusable Google Maps-style Place Card for nearby emergency POIs
class SafePlaceCard extends StatelessWidget {
  final SafePlaceModel place;
  final String distanceStr;
  final bool isDark;
  final bool isSelected;
  final bool isNavigatingToThis;
  final bool isLoadingRoute;
  final VoidCallback onSelect;
  final VoidCallback onToggleNavigation;
  final VoidCallback onCall;

  const SafePlaceCard({
    super.key,
    required this.place,
    required this.distanceStr,
    required this.isDark,
    required this.isSelected,
    required this.isNavigatingToThis,
    required this.isLoadingRoute,
    required this.onSelect,
    required this.onToggleNavigation,
    required this.onCall,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: isDark
            ? (isSelected
                ? const Color(0xFF1E293B)
                : const Color(0xFF1E293B).withAlpha(180))
            : (isSelected ? const Color(0xFFEFF6FF) : const Color(0xFFF8FAFC)),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isSelected
              ? AppColors.primary
              : (isDark ? Colors.white12 : Colors.black.withAlpha(20)),
          width: isSelected ? 1.5 : 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(isDark ? 25 : 8),
            blurRadius: 4,
            offset: const Offset(0, 1.5),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onSelect,
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: place.color.withAlpha(25),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(place.icon, color: place.color, size: 19),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            place.name,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 2),
                          Row(
                            children: [
                              Text(
                                distanceStr,
                                style: const TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF0097A7),
                                ),
                              ),
                              const SizedBox(width: 5),
                              Text(
                                '•',
                                style: TextStyle(
                                  fontSize: 10,
                                  color: isDark ? Colors.white38 : Colors.black38,
                                ),
                              ),
                              const SizedBox(width: 5),
                              Expanded(
                                child: Text(
                                  place.statusText,
                                  style: const TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w600,
                                    color: Color(0xFF388E3C),
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            place.address,
                            style: TextStyle(
                              fontSize: 10,
                              color: isDark ? Colors.white60 : Colors.black54,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                // Action Buttons Row (Directions + Call + Pin)
                Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: SizedBox(
                        height: 32,
                        child: ElevatedButton.icon(
                          onPressed: onToggleNavigation,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: isNavigatingToThis
                                ? const Color(0xFFD32F2F)
                                : const Color(0xFF0097A7),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                            elevation: 0,
                          ),
                          icon: isLoadingRoute && isNavigatingToThis
                              ? const SizedBox(
                                  width: 13,
                                  height: 13,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : Icon(
                                  isNavigatingToThis
                                      ? Icons.close_rounded
                                      : Icons.directions_rounded,
                                  size: 15,
                                ),
                          label: Text(
                            isLoadingRoute && isNavigatingToThis
                                ? 'ROUTING...'
                                : isNavigatingToThis
                                    ? 'CANCEL'
                                    : 'DIRECTIONS',
                            style: const TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 0.2,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      flex: 2,
                      child: SizedBox(
                        height: 32,
                        child: OutlinedButton.icon(
                          onPressed: onCall,
                          style: OutlinedButton.styleFrom(
                            foregroundColor: const Color(0xFF388E3C),
                            side: const BorderSide(
                              color: Color(0xFF388E3C),
                              width: 1.1,
                            ),
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                          icon: const Icon(Icons.phone_rounded, size: 13),
                          label: const Text(
                            'CALL',
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    SizedBox(
                      width: 32,
                      height: 32,
                      child: IconButton(
                        onPressed: onSelect,
                        tooltip: 'Show on Map',
                        style: IconButton.styleFrom(
                          backgroundColor: isDark
                              ? Colors.white.withAlpha(15)
                              : Colors.black.withAlpha(10),
                          padding: EdgeInsets.zero,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        icon: const Icon(
                          Icons.place_rounded,
                          size: 16,
                          color: AppColors.primary,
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
    );
  }
}
