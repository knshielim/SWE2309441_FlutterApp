import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:geolocator/geolocator.dart';
import 'dart:convert';
import '../widgets/getting_started_card.dart';
import '../widgets/map_markers.dart';
import '../widgets/pet_state_card.dart';
import '../widgets/shortcut_widgets.dart';
import '../widgets/bottom_nav.dart';
import '../widgets/collar_status_bar.dart';
import '../theme/app_theme.dart';
import '../services/pet_service.dart';
import '../services/selected_pet_service.dart';
import '../services/collar_data_service.dart';
import '../services/health_intelligence_service.dart';
import '../services/geofence_service.dart';
import '../services/pet_location_service.dart';
import '../services/sound_service.dart';
import '../services/walk_state_service.dart';
import '../models/pet.dart';
import '../models/collar_data.dart';
import '../models/geofence.dart';
import '../utils/map_defaults.dart';
import 'health_screen.dart';
import 'map_screen.dart';
import 'profile_screen.dart';
import 'settings_screen.dart';
import 'collar_connection_screen.dart';
import 'ai_insights_screen.dart';
import 'health_trends_screen.dart';
import 'health_journal_screen.dart';
import 'alert_history_screen.dart';
import '../services/notification_service.dart';
import '../services/alert_history_service.dart';
import 'vet_report_preview_screen.dart';
import 'app_tour_screen.dart';

// Main screen with the bottom tabs
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  // Lets any page switch tabs (0 Home, 1 Health, 2 Map, 3 Profile)
  static final ValueNotifier<int?> tabRequest = ValueNotifier(null);

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

// Switches between the tabs
class _HomeScreenState extends State<HomeScreen> {
  int _currentIndex = 0;

  final List<Widget> _screens = const [
    _HomeTab(),
    HealthScreen(),
    MapScreen(),
    ProfileScreen(),
  ];

  // Start the background music
  @override
  void initState() {
    super.initState();
    if (SoundService.isMusicEnabled) {
      SoundService.playBackgroundMusic();
    }
    // Open an alert the user tapped in a notification
    NotificationService.pendingAlert.addListener(_openTappedAlert);
    HomeScreen.tabRequest.addListener(_switchTab);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _openTappedAlert();
      // Show the app tour the first time
      if (NotificationService.pendingAlert.value == null) AppTourScreen.showIfFirstTime(context);
    });
  }

  // Open the tapped alert on the right tab
  void _openTappedAlert() {
    if (!mounted || NotificationService.pendingAlert.value == null) return;
    final data = NotificationService.takePendingAlert()!;
    final type = data['type'] ?? '';
    final category = AlertCategory.forType(type);
    setState(() => _currentIndex = category == AlertCategory.location ? 2 : (category == AlertCategory.health ? 1 : 0));
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => AlertHistoryScreen(
        initialType: type,
        highlightAlertId: (data['alertId'] ?? '').isEmpty ? null : data['alertId'],
      ),
    ));
  }

  // Switch to the tab another page asked for
  void _switchTab() {
    final i = HomeScreen.tabRequest.value;
    if (i == null || !mounted) return;
    HomeScreen.tabRequest.value = null;
    setState(() => _currentIndex = i);
  }

  // Stop the background music
  @override
  void dispose() {
    HomeScreen.tabRequest.removeListener(_switchTab);
    NotificationService.pendingAlert.removeListener(_openTappedAlert);
    SoundService.stopBackgroundMusic();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _currentIndex,
        children: _screens,
      ),
      bottomNavigationBar: BottomNav(
        currentIndex: _currentIndex,
        onTap: (index) => setState(() => _currentIndex = index),
      ),
    );
  }
}

// Home tab
class _HomeTab extends StatefulWidget {
  const _HomeTab();

  @override
  State<_HomeTab> createState() => _HomeTabState();
}

// Shows the home tab
class _HomeTabState extends State<_HomeTab> {
  final _user = FirebaseAuth.instance.currentUser;
  final MapController _mapController = MapController();
  // Home map starts close up and keeps the user's zoom
  static const double _homeMapZoom = 17;
  double _homeZoom = _homeMapZoom;
  LatLng? _lastPetCenter;

  // Zoom the home map in or out
  void _zoomHomeMap(double delta) {
    try {
      final cam = _mapController.camera;
      _homeZoom = (cam.zoom + delta).clamp(4.0, 19.0);
      _mapController.move(cam.center, _homeZoom);
    } catch (e) {
      debugPrint('Home map: $e');
    }
  }

  // Move the home map to a spot
  void _centreHomeMap(LatLng point) {
    _homeZoom = _homeMapZoom;
    try {
      _mapController.move(point, _homeZoom);
    } catch (e) {
      debugPrint('Home map: $e');
    }
  }
  Position? _currentPosition;

  @override
  void initState() {
    super.initState();
    _getCurrentLocation();
  }

  // Setup checklist for new users
  Widget _gettingStarted(Pet? pet) => GettingStartedCard(
        pet: pet,
        onAddPet: () => HomeScreen.tabRequest.value = 3,
        onConnectCollar: () =>
            Navigator.push(context, MaterialPageRoute(builder: (_) => const CollarConnectionScreen())),
        onSetSafeZone: () => HomeScreen.tabRequest.value = 2,
      );

  // Get the phone's location for the map
  Future<void> _getCurrentLocation() async {
    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) return;

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) return;
      }

      if (permission == LocationPermission.deniedForever) return;

      Position position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );
      if (mounted) {
        setState(() => _currentPosition = position);
      }
    } catch (e) {
      // Ignore errors, it is only a preview
    }
  }

  @override
  Widget build(BuildContext context) {
    final fullName = (_user?.displayName ?? '').trim();
    final firstName = fullName.isEmpty ? '' : fullName.split(' ')[0];
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Top bar
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        firstName.isEmpty ? '🐾 ${'hi_there'.tr()}' : '🐾 ${'hi_name'.tr(namedArgs: {'name': firstName})}',
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          color: AppColors.slateDark,
                        ),
                      ),
                      Text(
                        'welcome_back'.tr(),
                        style: const TextStyle(fontSize: 14, color: AppColors.textGrey),
                      ),
                    ],
                  ),
                ),
                GestureDetector(
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const SettingsScreen()),
                  ),
                  child: CircleAvatar(
                    backgroundColor: AppColors.lightTeal,
                    radius: 22,
                    child: Text(
                      firstName.isNotEmpty ? firstName[0].toUpperCase() : 'U',
                      style: const TextStyle(
                        color: AppColors.primaryTeal,
                        fontWeight: FontWeight.w800,
                        fontSize: 18,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),

            // Pet card
            ValueListenableBuilder<int>(
              valueListenable: SelectedPetService.notifier,
              builder: (context, _, child) {
                return StreamBuilder<QuerySnapshot>(
              stream: PetService.getPetsStream(),
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Center(child: Text('error_loading_pets'.tr()));
                }
                if (!snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator(color: AppColors.primaryTeal));
                }
                if (snapshot.data!.docs.isEmpty) {
                  return Column(children: [_gettingStarted(null), _EmptyPetCard()]);
                }
                final pets = snapshot.data!.docs
                    .map((doc) => Pet.fromMap(doc.data() as Map<String, dynamic>, doc.id))
                    .toList();
                final petIds = pets.map((pet) => pet.id!).toList();
                SelectedPetService.ensureValidSelection(petIds);
                final activePetIndex = SelectedPetService.activeIndex(petIds);
                final pet = pets[activePetIndex];
                return Column(
                  children: [
                    // Setup checklist (hides when done)
                    _gettingStarted(pet),
                    GestureDetector(
                      onHorizontalDragEnd: (details) {
                        if (details.primaryVelocity != null) {
                          if (details.primaryVelocity! > 0) {
                            SelectedPetService.selectPrevious(petIds);
                          } else {
                            SelectedPetService.selectNext(petIds);
                          }
                        }
                      },
                      child: _PetCard(
                        pet: pet,
                        totalPets: pets.length,
                        currentIndex: activePetIndex,
                        onPrev: () => SelectedPetService.selectPrevious(petIds),
                        onNext: () => SelectedPetService.selectNext(petIds),
                      ),
                    ),
                    const SizedBox(height: 12),

                    // What the pet is doing now
                    if (pet.id != null && pet.collarId.isNotEmpty) ...[
                      StreamBuilder<CollarData?>(
                        stream: CollarDataService.getLatestCollarDataForPet(pet.id!),
                        builder: (context, snap) => PetStateCard(reading: snap.data, pet: pet),
                      ),
                      const SizedBox(height: 16),
                    ] else
                      const SizedBox(height: 4),

                    // Shortcuts
                    _QuickActions(pet: pet),
                    const SizedBox(height: 16),

                    // Map preview
                    _SectionCard(
                      child: StreamBuilder<List<Geofence>>(
                        stream: pet.id != null ? GeofenceService.getGeofencesForPet(pet.id!) : Stream.value([]),
                        builder: (context, geofenceSnapshot) {
                          final geofences = geofenceSnapshot.data ?? [];
                          
                          // Pet's location
                          return StreamBuilder<(LatLng, DateTime?)?>(
                            stream: pet.id != null ? PetLocationService.lastFix(pet.id!) : Stream.value(null),
                            builder: (context, petLocationSnapshot) {
                              final petLocation = petLocationSnapshot.data?.$1;
                              final fixTime = petLocationSnapshot.data?.$2;
                              // An old position is only where the pet was, not where it is now
                              final oldFix = fixTime != null && DateTime.now().difference(fixTime) > PetGpsNote.oldAfter;
                              final hasUserLocation = _currentPosition != null &&
                                  _currentPosition!.latitude.isFinite &&
                                  _currentPosition!.longitude.isFinite;
                              final hasPetLocation = petLocation != null &&
                                  petLocation.latitude.isFinite &&
                                  petLocation.longitude.isFinite;

                              // Is the pet outside the safe zone?
                              bool isOutside = false;
                              if (geofences.isNotEmpty && hasPetLocation && !oldFix) {
                                isOutside = !GeofenceService.isPetWithinGeofence(petLocation, geofences.first);
                              }

                              LatLng mapCenter = kDefaultMapCenter;
                              double mapZoom = kDefaultMapZoom;
                              if (hasPetLocation) {
                                mapCenter = petLocation;
                                mapZoom = _homeZoom;
                                // Follow the pet when it moves
                                if (petLocation != _lastPetCenter) {
                                  _lastPetCenter = petLocation;
                                  WidgetsBinding.instance.addPostFrameCallback((_) {
                                    if (!mounted) return;
                                    try {
                                      _mapController.move(petLocation, _homeZoom);
                                    } catch (_) {}
                                  });
                                }
                              } else if (hasUserLocation) {
                                mapCenter = LatLng(_currentPosition!.latitude, _currentPosition!.longitude);
                                mapZoom = 16;
                              } else if (geofences.isNotEmpty) {
                                final geofence = geofences.first;
                                if (geofence.latitude.isFinite && geofence.longitude.isFinite) {
                                  mapCenter = LatLng(geofence.latitude, geofence.longitude);
                                  mapZoom = 16;
                                }
                              }
                              final focus = hasPetLocation
                                  ? petLocation
                                  : (hasUserLocation ? mapCenter : null);

                              return ValueListenableBuilder<bool>(
                                valueListenable: WalkStateService.notifier,
                                builder: (context, isOnWalk, child) {
                                  return Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        crossAxisAlignment: CrossAxisAlignment.center,
                                        children: [
                                          Icon(Icons.location_on_rounded, color: (isOutside && !isOnWalk) ? AppColors.alertRed : AppColors.primaryTeal, size: 18),
                                          const SizedBox(width: 6),
                                          Expanded(
                                            child: Text('current_location'.tr(),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14, color: AppColors.slateDark)),
                                          ),
                                          const SizedBox(width: 8),
                                          // Safe zone status
                                          if (geofences.isEmpty)
                                            _ZoneChip(icon: Icons.add_location_alt_rounded, label: 'no_safe_zone'.tr(), color: AppColors.textGrey)
                                          else if (!hasPetLocation)
                                            _ZoneChip(icon: Icons.location_disabled_rounded, label: 'no_gps_short'.tr(), color: AppColors.textGrey)
                                          else if (oldFix)
                                            _ZoneChip(
                                              icon: Icons.history_rounded,
                                              label: 'gps_last_seen'.tr(namedArgs: {'time': CollarStatusBar.timeAgo(fixTime)}),
                                              color: AppColors.textGrey,
                                            )
                                          else if (isOutside && !isOnWalk)
                                            _ZoneChip(
                                              icon: Icons.warning_rounded,
                                              label: 'pet_outside_zone'.tr(),
                                              color: AppColors.alertRed,
                                              outlined: true,
                                              onTap: () => WalkStateService.toggleWalkState(),
                                            )
                                          else if (isOnWalk)
                                            _ZoneChip(
                                              icon: Icons.directions_walk_rounded,
                                              label: 'on_walk'.tr(),
                                              color: const Color(0xFFB7791F),
                                              outlined: true,
                                              onTap: () => WalkStateService.toggleWalkState(),
                                            )
                                          else
                                            _ZoneChip(
                                              icon: Icons.verified_user_rounded,
                                              label: geofences.first.name.trim().isEmpty ? 'safe_zone'.tr() : geofences.first.name.trim(),
                                              color: AppColors.primaryTeal,
                                            ),
                                        ],
                                      ),
                                  const SizedBox(height: 12),
                                  SizedBox(
                                    height: 190,
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(12),
                                      child: Stack(
                                        children: [
                                      FlutterMap(
                                        mapController: _mapController,
                                        options: MapOptions(
                                          initialCenter: mapCenter,
                                          initialZoom: mapZoom,
                                          minZoom: 4,
                                          maxZoom: 19,
                                          // Pinch or double-tap to zoom
                                          interactionOptions: const InteractionOptions(
                                            flags: InteractiveFlag.pinchZoom | InteractiveFlag.doubleTapZoom,
                                          ),
                                          onPositionChanged: (camera, hasGesture) {
                                            if (hasGesture) _homeZoom = camera.zoom;
                                          },
                                        ),
                                        children: [
                                          TileLayer(
                                            urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                                            userAgentPackageName: 'com.havapaw.app',
                                          ),
                                          // Safe zone circles
                                          if (geofences.isNotEmpty)
                                            CircleLayer(
                                              circles: geofences.map((g) {
                                                final lat = g.latitude;
                                                final lng = g.longitude;
                                                if (!lat.isFinite || !lng.isFinite) return null;
                                                return safeZoneCircle(LatLng(lat, lng), g.radius);
                                              }).whereType<CircleMarker>().toList(),
                                            ),
                                          // Your location
                                          if (hasUserLocation)
                                            MarkerLayer(
                                              markers: [
                                                Marker(
                                                  point: LatLng(_currentPosition!.latitude, _currentPosition!.longitude),
                                                  width: 30,
                                                  height: 30,
                                                  child: const YouMapMarker(),
                                                ),
                                              ],
                                            ),
                                          // Pet's location
                                          if (hasPetLocation)
                                            MarkerLayer(
                                              markers: [
                                                Marker(
                                                  point: petLocation,
                                                width: 34,
                                                height: 34,
                                                // Faded when the position is old
                                                child: Opacity(
                                                  opacity: oldFix ? 0.5 : 1,
                                                  child: PetMapMarker(outside: isOutside && !isOnWalk),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                      Positioned(
                                        right: 8,
                                        top: 8,
                                        child: Column(
                                          children: [
                                            _MapButton(
                                              icon: Icons.add_rounded,
                                              tooltip: 'map_zoom_in'.tr(),
                                              onTap: () => _zoomHomeMap(1),
                                            ),
                                            const SizedBox(height: 6),
                                            _MapButton(
                                              icon: Icons.remove_rounded,
                                              tooltip: 'map_zoom_out'.tr(),
                                              onTap: () => _zoomHomeMap(-1),
                                            ),
                                            if (focus != null) ...[
                                              const SizedBox(height: 6),
                                              _MapButton(
                                                icon: Icons.my_location_rounded,
                                                tooltip: 'map_centre_pet'.tr(),
                                                onTap: () => _centreHomeMap(focus),
                                              ),
                                            ],
                                          ],
                                        ),
                                      ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  if (hasUserLocation || hasPetLocation) ...[
                                    const SizedBox(height: 10),
                                    MapLegend(showYou: hasUserLocation, showZone: geofences.isNotEmpty, showPet: hasPetLocation),
                                  ],
                                  // Say why the pet pin is missing, or how old it is
                                  PetGpsNote(hasLocation: hasPetLocation, fixTime: fixTime),
                                  if (!hasUserLocation && !hasPetLocation) ...[
                                    const SizedBox(height: 10),
                                    Text(
                                      'map_location_hint'.tr(),
                                      style: const TextStyle(fontSize: 12, color: AppColors.textGrey, height: 1.4),
                                    ),
                                  ],
                                ],
                              );
                                },
                              );
                            },
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Health score and readings
                    StreamBuilder<CollarData?>(
                      stream: pet.id != null ? CollarDataService.getLatestCollarDataForPet(pet.id!) : Stream.value(null),
                      builder: (context, snapshot) {
                        if (snapshot.hasError) {
                          debugPrint('CollarData stream error: ${snapshot.error}');
                          return _SectionCard(
                            child: Padding(
                              padding: const EdgeInsets.all(20),
                              child: Center(
                                child: Column(
                                  children: [
                                    Icon(Icons.error_outline_rounded, size: 40, color: AppColors.alertRed.withValues(alpha: 0.5)),
                                    const SizedBox(height: 8),
                                    Text(
                                      'error_loading_data'.tr(),
                                      style: TextStyle(fontSize: 13, color: AppColors.textGrey),
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      '${snapshot.error}',
                                      style: const TextStyle(fontSize: 11, color: AppColors.alertRed),
                                      textAlign: TextAlign.center,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        }

                        final collarData = snapshot.data;
                        
                        // Work out the health score
                        int healthScore = 100;
                        if (collarData != null) {
                          healthScore = HealthIntelligenceService.calculateHealthScore(collarData, pet);
                        }
                        
                        return Column(
                          children: [
                            // Collar status and battery
                            if (collarData != null) ...[
                              _SectionCard(child: CollarStatusBar(reading: collarData)),
                              const SizedBox(height: 16),
                            ],
                            // Health score (unknown when the collar is offline)
                            RefreshEvery(builder: (_) {
                              final offline = collarData != null && CollarStatusBar.isStale(collarData);
                              return _SectionCard(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      const Icon(Icons.favorite_rounded, color: AppColors.primaryTeal, size: 18),
                                      const SizedBox(width: 6),
                                      Text('health_score'.tr(), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14, color: AppColors.slateDark)),
                                    ],
                                  ),
                                  const SizedBox(height: 10),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: ClipRRect(
                                          borderRadius: BorderRadius.circular(8),
                                          child: LinearProgressIndicator(
                                            value: offline ? 0 : healthScore / 100,
                                            backgroundColor: AppColors.divider,
                                            valueColor: AlwaysStoppedAnimation<Color>(healthScore >= 80 ? AppColors.primaryTeal : healthScore >= 50 ? AppColors.amber : AppColors.alertRed),
                                            minHeight: 10,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Text(offline ? '--/100' : '$healthScore/100',
                                          style: TextStyle(fontWeight: FontWeight.w700, color: offline ? AppColors.textGrey : AppColors.primaryTeal, fontSize: 16)),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  if (offline || collarData == null)
                                    Text(collarData == null ? 'score_no_data'.tr() : 'health_unknown_offline'.tr(),
                                        style: const TextStyle(fontSize: 12, color: AppColors.textGrey))
                                  else
                                    Text.rich(
                                      TextSpan(children: [
                                        TextSpan(
                                          text: '${(healthScore >= 80 ? 'score_good' : healthScore >= 50 ? 'score_fair' : 'score_low').tr()}. ',
                                          style: TextStyle(
                                            fontWeight: FontWeight.w700,
                                            color: healthScore >= 80 ? AppColors.primaryTeal : healthScore >= 50 ? AppColors.amber : AppColors.alertRed,
                                          ),
                                        ),
                                        TextSpan(text: 'score_explain'.tr()),
                                      ]),
                                      style: const TextStyle(fontSize: 12, color: AppColors.textGrey, height: 1.35),
                                    ),
                                ],
                              ),
                            );
                            }),
                            const SizedBox(height: 16),

                            // Activity (only with collar data)
                            if (collarData != null)
                              _SectionCard(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('latest_reading'.tr(), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: AppColors.slateDark)),
                                    const SizedBox(height: 12),
                                    Row(
                                      children: [
                                        _StatCard(icon: Icons.favorite_rounded, label: 'heart_rate'.tr(), value: collarData.heartRate?.toString() ?? '--', unit: 'bpm'.tr(), color: AppColors.alertRed),
                                        const SizedBox(width: 12),
                                        _StatCard(icon: Icons.thermostat_rounded, label: 'temperature'.tr(), value: collarData.temperature?.toStringAsFixed(1) ?? '--', unit: '°C', color: AppColors.amber),
                                        const SizedBox(width: 12),
                                        _StatCard(icon: Icons.directions_walk_rounded, label: 'steps'.tr(), value: collarData.steps?.toString() ?? '--', unit: 'last_5_min'.tr(), color: AppColors.primaryTeal),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            // Collar paired but no reading yet
                            if (collarData == null && pet.collarId.isNotEmpty)
                              _SectionCard(
                                child: Padding(
                                  padding: const EdgeInsets.all(20),
                                  child: Column(
                                    children: [
                                      Icon(Icons.hourglass_top_rounded, size: 40, color: AppColors.primaryTeal.withValues(alpha: 0.7)),
                                      const SizedBox(height: 8),
                                      Text('waiting_for_collar_data'.tr(),
                                          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.slateDark)),
                                      const SizedBox(height: 4),
                                      Text('waiting_for_collar_data_desc'.tr(namedArgs: {'petName': pet.name}),
                                          textAlign: TextAlign.center,
                                          style: const TextStyle(fontSize: 12, color: AppColors.textGrey)),
                                      const SizedBox(height: 6),
                                      Text(pet.collarId, style: const TextStyle(fontSize: 11, color: AppColors.textGrey)),
                                      const SizedBox(height: 12),
                                      OutlinedButton.icon(
                                        onPressed: () => Navigator.push(
                                            context, MaterialPageRoute(builder: (_) => const CollarConnectionScreen())),
                                        icon: const Icon(Icons.bluetooth_rounded, size: 18),
                                        label: Text('reconnect_collar'.tr()),
                                        style: OutlinedButton.styleFrom(
                                          foregroundColor: AppColors.primaryTeal,
                                          side: const BorderSide(color: AppColors.primaryTeal),
                                          minimumSize: const Size(double.infinity, 40),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            if (collarData == null && pet.collarId.isEmpty)
                              _SectionCard(
                                child: Padding(
                                  padding: const EdgeInsets.all(20),
                                  child: Column(
                                    children: [
                                      Icon(Icons.bluetooth_rounded, size: 40, color: AppColors.textGrey.withValues(alpha: 0.5)),
                                      const SizedBox(height: 8),
                                      Text('connect_smartwatch'.tr(), style: TextStyle(fontSize: 13, color: AppColors.textGrey)),
                                      const SizedBox(height: 12),
                                      ElevatedButton.icon(
                                        onPressed: () {
                                          Navigator.push(context, MaterialPageRoute(builder: (_) => const CollarConnectionScreen()));
                                        },
                                        icon: const Icon(Icons.bluetooth_rounded, size: 18),
                                        label: Text('connect_collar'.tr()),
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: AppColors.primaryTeal,
                                          foregroundColor: Colors.white,
                                          minimumSize: const Size(double.infinity, 40),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                          ],
                        );
                      },
                    ),
                  ],
                );
              },
            );
              },
            ),
          ],
        ),
      ),
    );
  }
}

// Shortcuts

// Shortcut buttons
class _QuickActions extends StatefulWidget {
  final Pet pet;
  const _QuickActions({required this.pet});

  @override
  State<_QuickActions> createState() => _QuickActionsState();
}

// Opens the shortcut pages
class _QuickActionsState extends State<_QuickActions> {

  // Open a page
  void _open(Widget screen) => Navigator.push(context, MaterialPageRoute(builder: (_) => screen));

  // Open the vet report preview
  Future<void> _vetReport() async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => VetReportPreviewScreen(pet: widget.pet)));
  }


  @override
  Widget build(BuildContext context) {
    final petId = widget.pet.id ?? '';
    VoidCallback? go(VoidCallback f) => petId.isEmpty ? null : f;
    return _SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('quick_actions'.tr(),
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.slateDark)),
          const SizedBox(height: 10),
          ShortcutStrip(items: [
            ShortcutItem(
                icon: Icons.chat_rounded,
                label: 'qa_virtual_vet'.tr(),
                color: ShortcutColors.indigo,
                onTap: go(() => _open(AIInsightsScreen(petId: petId, openVirtualVet: true)))),
            ShortcutItem(
                icon: Icons.show_chart_rounded,
                label: 'qa_trends'.tr(),
                color: ShortcutColors.teal,
                onTap: go(() => _open(HealthTrendsScreen(petId: petId)))),
            ShortcutItem(
                icon: Icons.edit_note_rounded,
                label: 'qa_journal'.tr(),
                color: ShortcutColors.amber,
                onTap: go(() => _open(HealthJournalScreen(petId: petId, petName: widget.pet.name)))),
            ShortcutItem(
                icon: Icons.picture_as_pdf_rounded,
                label: 'qa_vet_report'.tr(),
                color: ShortcutColors.rose,
                onTap: go(_vetReport)),
            ShortcutItem(
                icon: Icons.notifications_active_rounded,
                label: 'qa_alerts'.tr(),
                color: ShortcutColors.blue,
                onTap: () => _open(const AlertHistoryScreen())),
            ShortcutItem(
                icon: Icons.bluetooth_rounded,
                label: 'qa_collar'.tr(),
                color: ShortcutColors.slate,
                onTap: () => _open(const CollarConnectionScreen())),
          ]),
        ],
      ),
    );
  }
}

// Small helper widgets

// White card
class _SectionCard extends StatelessWidget {
  final Widget child;
  const _SectionCard({required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.cardWhite,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.divider),
      ),
      child: child,
    );
  }
}

// Pet card with name and photo
class _PetCard extends StatelessWidget {
  final Pet pet;
  final int totalPets;
  final int currentIndex;
  final VoidCallback onPrev;
  final VoidCallback onNext;

  const _PetCard({
    required this.pet,
    required this.totalPets,
    required this.currentIndex,
    required this.onPrev,
    required this.onNext,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.primaryTeal, AppColors.darkTeal],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          if (totalPets > 1)
            IconButton(
              onPressed: onPrev,
              icon: const Icon(Icons.chevron_left_rounded, color: Colors.white70),
            ),
          Expanded(
            child: Column(
              children: [
                Container(
                  width: 70,
                  height: 70,
                  decoration: BoxDecoration(
                    color: Colors.white24,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white54, width: 2),
                  ),
                  child: pet.imageBase64 != null && pet.imageBase64!.isNotEmpty
                      ? ClipOval(
                          child: Image.memory(
                            base64Decode(pet.imageBase64!),
                            fit: BoxFit.cover,
                            width: 70,
                            height: 70,
                            errorBuilder: (context, error, stackTrace) {
                              return ClipOval(
                                child: Image.asset(
                                  'assets/images/logo.png',
                                  fit: BoxFit.contain,
                                ),
                              );
                            },
                          ),
                        )
                      : ClipOval(
                          child: Image.asset(
                            'assets/images/logo.png',
                            fit: BoxFit.contain,
                          ),
                        ),
                ),
                const SizedBox(height: 8),
                Text(pet.name, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 18)),
                Text(pet.breed, style: const TextStyle(color: Colors.white70, fontSize: 13)),
                if (totalPets > 1) ...[
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(
                      totalPets,
                      (i) => Container(
                        width: i == currentIndex ? 16 : 6,
                        height: 6,
                        margin: const EdgeInsets.symmetric(horizontal: 2),
                        decoration: BoxDecoration(
                          color: i == currentIndex ? Colors.white : Colors.white38,
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (totalPets > 1)
            IconButton(
              onPressed: onNext,
              icon: const Icon(Icons.chevron_right_rounded, color: Colors.white70),
            ),
        ],
      ),
    );
  }
}

// Shown when there are no pets
class _EmptyPetCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 28),
      decoration: BoxDecoration(
        color: AppColors.lightTeal,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.primaryTeal.withValues(alpha: 0.3)),
      ),
      child: Column(
        children: [
          Container(
            width: 60,
            height: 60,
            decoration: BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: AppColors.darkTeal.withValues(alpha: 0.15),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: ClipOval(
              child: Image.asset(
                'assets/images/logo.png',
                fit: BoxFit.contain,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text('no_pets_yet'.tr(), style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.slateDark, fontSize: 16)),
          Text('add_first_pet'.tr(), style: const TextStyle(color: AppColors.textGrey, fontSize: 13)),
        ],
      ),
    );
  }
}

// One reading box
class _StatCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final String unit;
  final Color color;

  const _StatCard({required this.icon, required this.label, required this.value, required this.unit, required this.color});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.cardWhite,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.divider),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: color, size: 20),
            const SizedBox(height: 6),
            Text(value, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: color)),
            Text(unit, style: const TextStyle(fontSize: 10, color: AppColors.textGrey)),
            Text(label, style: const TextStyle(fontSize: 11, color: AppColors.textGrey, fontWeight: FontWeight.w500)),
          ],
        ),
      ),
    );
  }
}

// Round button on the home map
class _MapButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  const _MapButton({required this.icon, required this.tooltip, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.white,
        shape: const CircleBorder(),
        elevation: 2,
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(7),
            child: Icon(icon, size: 20, color: AppColors.slateDark),
          ),
        ),
      ),
    );
  }
}

// Safe zone status pill (long names end with "…")
class _ZoneChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final bool outlined;
  final VoidCallback? onTap;

  const _ZoneChip({required this.icon, required this.label, required this.color, this.outlined = false, this.onTap});

  @override
  Widget build(BuildContext context) {
    final chip = ConstrainedBox(
      constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.45),
      child: Container(
        height: 28,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(14),
          border: outlined ? Border.all(color: color) : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Icon(icon, color: color, size: 14),
            const SizedBox(width: 5),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w600, height: 1.0),
              ),
            ),
          ],
        ),
      ),
    );
    return Tooltip(
      message: label,
      child: onTap == null ? chip : InkWell(borderRadius: BorderRadius.circular(14), onTap: onTap, child: chip),
    );
  }
}
