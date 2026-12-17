import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../theme/app_theme.dart';

/// Map colours, chosen so the pet, its safe zone and the owner never blend together.
class MapColors {
  static const Color safeZone = Color(0xFF16A34A); // green area
  static const Color pet = Color(0xFFF97316); // orange pin
  static const Color petOutside = AppColors.alertRed; // red pin when outside the zone
  static const Color you = Color(0xFF2563EB); // blue dot
}

/// The safe zone as a green circle sized in metres.
CircleMarker safeZoneCircle(LatLng center, double radiusMetres) => CircleMarker(
      point: center,
      radius: radiusMetres,
      useRadiusInMeter: true,
      color: MapColors.safeZone.withValues(alpha: 0.14),
      borderColor: MapColors.safeZone,
      borderStrokeWidth: 2.5,
    );

/// A solid pin with a white ring and shadow, so it stands out on top of the green zone.
class PetMapMarker extends StatelessWidget {
  final bool outside;
  final double size;

  const PetMapMarker({super.key, this.outside = false, this.size = 34});

  @override
  Widget build(BuildContext context) {
    final color = outside ? MapColors.petOutside : MapColors.pet;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: 3),
        boxShadow: const [BoxShadow(color: Colors.black38, blurRadius: 6, offset: Offset(0, 2))],
      ),
      child: Icon(Icons.pets_rounded, color: Colors.white, size: size * 0.5),
    );
  }
}

/// The owner's position: a blue dot with a soft halo.
class YouMapMarker extends StatelessWidget {
  final double size;

  const YouMapMarker({super.key, this.size = 30});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: MapColors.you.withValues(alpha: 0.2), shape: BoxShape.circle),
      child: Container(
        width: size * 0.5,
        height: size * 0.5,
        decoration: BoxDecoration(
          color: MapColors.you,
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 2.5),
        ),
      ),
    );
  }
}

/// Small key under a map: what each colour means.
class MapLegend extends StatelessWidget {
  final bool showYou;
  final bool showZone;

  const MapLegend({super.key, this.showYou = true, this.showZone = true});

  @override
  Widget build(BuildContext context) {
    Widget item(Widget swatch, String label) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            swatch,
            const SizedBox(width: 6),
            Text(label, style: const TextStyle(fontSize: 11.5, color: AppColors.slateDark)),
          ],
        );
    Widget dot(Color c) => Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(
            color: c,
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white, width: 1.5),
            boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 2)],
          ),
        );
    return Wrap(
      spacing: 14,
      runSpacing: 6,
      children: [
        item(dot(MapColors.pet), 'map_legend_pet'.tr()),
        if (showZone)
          item(
            Container(
              width: 14,
              height: 14,
              decoration: BoxDecoration(
                color: MapColors.safeZone.withValues(alpha: 0.14),
                shape: BoxShape.circle,
                border: Border.all(color: MapColors.safeZone, width: 2),
              ),
            ),
            'safe_zone'.tr(),
          ),
        if (showYou) item(dot(MapColors.you), 'map_legend_you'.tr()),
      ],
    );
  }
}
