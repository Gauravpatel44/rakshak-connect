import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import '../../models/safe_place_model.dart';
import '../../providers/location_provider.dart';
import '../../services/safe_places_service.dart';

/// Detailed or collapsed card displayed inside the bottom drawer when a [SafePlaceModel] is selected.
class SelectedPlaceCard extends StatelessWidget {
  final SafePlaceModel place;
  final LocationProvider location;
  final bool isDark;
  final bool isDrawerExpanded;
  final bool isNavigatingToThis;
  final bool isLoadingRoute;
  final VoidCallback onToggleExpanded;
  final VoidCallback onClose;
  final VoidCallback onToggleNavigation;
  final ValueChanged<String?> onCall;

  const SelectedPlaceCard({
    super.key,
    required this.place,
    required this.location,
    required this.isDark,
    required this.isDrawerExpanded,
    required this.isNavigatingToThis,
    required this.isLoadingRoute,
    required this.onToggleExpanded,
    required this.onClose,
    required this.onToggleNavigation,
    required this.onCall,
  });

  @override
  Widget build(BuildContext context) {
    final distanceMeters = location.hasLocation
        ? Geolocator.distanceBetween(
            location.latitude!,
            location.longitude!,
            place.latitude,
            place.longitude,
          )
        : 0.0;
    final distanceStr = SafePlacesService.formatDistance(distanceMeters);

    // Collapsed state when drawer is moved down while a place is selected
    if (!isDrawerExpanded) {
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onToggleExpanded,
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Grab handle
              Container(
                width: 38,
                height: 4,
                margin: const EdgeInsets.only(bottom: 6),
                decoration: BoxDecoration(
                  color: Colors.grey.withAlpha(100),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Row(
                children: [
                  Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: place.color.withAlpha(25),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(place.icon, color: place.color, size: 15),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      place.name,
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    distanceStr,
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF0097A7),
                    ),
                  ),
                  const SizedBox(width: 6),
                  IconButton(
                    icon: const Icon(Icons.keyboard_arrow_up_rounded, size: 22, color: Colors.grey),
                    tooltip: 'Expand Details',
                    onPressed: onToggleExpanded,
                    constraints: const BoxConstraints(),
                    padding: EdgeInsets.zero,
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Drag handle
          Center(
            child: Container(
              width: 38,
              height: 4,
              margin: const EdgeInsets.only(bottom: 10),
              decoration: BoxDecoration(
                color: Colors.grey.withAlpha(100),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),

          // Category Badge, Distance & Actions (Move Down + Close)
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: place.color.withAlpha(25),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(place.icon, size: 13, color: place.color),
                    const SizedBox(width: 4),
                    Text(
                      place.typeLabel,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: place.color,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: Colors.grey.withAlpha(25),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.near_me_rounded,
                        size: 12, color: Colors.grey),
                    const SizedBox(width: 3),
                    Text(
                      '$distanceStr away',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: Colors.grey,
                      ),
                    ),
                  ],
                ),
              ),
              const Spacer(),
              // Move Down button
              IconButton(
                icon: const Icon(Icons.keyboard_arrow_down_rounded,
                    size: 22, color: Colors.grey),
                tooltip: 'Move Down / Show Map',
                onPressed: onToggleExpanded,
                constraints: const BoxConstraints(),
                padding: const EdgeInsets.all(4),
              ),
              const SizedBox(width: 4),
              // Close / Deselect button
              IconButton(
                icon: const Icon(Icons.close_rounded,
                    size: 20, color: Colors.grey),
                tooltip: 'Back to Safe Places',
                onPressed: onClose,
                constraints: const BoxConstraints(),
                padding: const EdgeInsets.all(4),
              ),
            ],
          ),
          const SizedBox(height: 8),

          // Place Name
          Text(
            place.name,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.2,
            ),
          ),
          const SizedBox(height: 3),

          // Address & Status
          Text(
            '${place.address} • ${place.statusText}',
            style: TextStyle(
              fontSize: 11.5,
              color: isDark ? Colors.white70 : Colors.black54,
            ),
          ),
          const SizedBox(height: 14),

          // Action Buttons: In-App Directions & Call
          Row(
            children: [
              Expanded(
                flex: 2,
                child: ElevatedButton.icon(
                  onPressed: onToggleNavigation,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: isNavigatingToThis
                        ? const Color(0xFFD32F2F)
                        : const Color(0xFF0097A7),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  icon: isLoadingRoute && isNavigatingToThis
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : Icon(
                          isNavigatingToThis
                              ? Icons.close_rounded
                              : Icons.alt_route_rounded,
                          color: Colors.white,
                          size: 18,
                        ),
                  label: Text(
                    isLoadingRoute && isNavigatingToThis
                        ? 'CALCULATING ROAD...'
                        : isNavigatingToThis
                            ? 'CANCEL ROUTE'
                            : 'IN-APP DIRECTIONS',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                      fontSize: 12,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 1,
                child: OutlinedButton.icon(
                  onPressed: () => onCall(place.phoneNumber),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    side: const BorderSide(
                        color: Color(0xFF388E3C), width: 1.5),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  icon: const Icon(Icons.phone_rounded,
                      color: Color(0xFF388E3C), size: 16),
                  label: const Text(
                    'CALL',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF388E3C),
                      fontSize: 12,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
