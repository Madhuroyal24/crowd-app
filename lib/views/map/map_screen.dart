import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import '../../providers/location_provider.dart';
import '../../models/location_model.dart';
import '../../config/theme.dart';

class MapScreen extends StatefulWidget {
  const MapScreen({super.key});

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  static const String _cartoApiKey = 'cb1_5ojr_1_7860e3ca252ef3eaad316947';
  final MapController _mapController = MapController();
  LocationModel? _selectedLocation;
  Map<String, dynamic>? _tappedAreaRadar;
  bool _isCalibratingTap = false;
  bool _useDarkTiles = true;
  bool _hasCenteredOnUser = false;

  Color _getCrowdColor(CrowdLevel level) {
    switch (level) {
      case CrowdLevel.low:
        return AppTheme.crowdLow;
      case CrowdLevel.moderate:
        return AppTheme.crowdModerate;
      case CrowdLevel.high:
        return AppTheme.crowdHigh;
      case CrowdLevel.veryHigh:
        return AppTheme.crowdVeryHigh;
    }
  }

  double _getHeatRadiusMeters(CrowdLevel level) {
    switch (level) {
      case CrowdLevel.low:
        return 350;
      case CrowdLevel.moderate:
        return 520;
      case CrowdLevel.high:
        return 720;
      case CrowdLevel.veryHigh:
        return 900;
    }
  }

  Future<void> _handleMapTap(TapPosition tapPosition, LatLng point) async {
    setState(() {
      _selectedLocation = null;
      _isCalibratingTap = true;
    });

    final locationProvider =
        Provider.of<LocationProvider>(context, listen: false);
    final result = await locationProvider.calibrateToLocation(
      name:
          'Area (${point.latitude.toStringAsFixed(3)}, ${point.longitude.toStringAsFixed(3)})',
      lat: point.latitude,
      lng: point.longitude,
    );

    if (!mounted) return;
    setState(() {
      _isCalibratingTap = false;
      _tappedAreaRadar = result;
    });
  }

  Future<void> _centerOnLiveGps(LocationProvider locationProvider) async {
    final ok = await locationProvider.detectLiveLocation(
      requestPermission: true,
    );
    if (!mounted) return;
    if (ok) {
      _mapController.move(
        LatLng(locationProvider.activeLat, locationProvider.activeLng),
        13.0,
      );
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '📍 Centered on ${locationProvider.userAreaLabel ?? "your live GPS location"}',
          ),
          backgroundColor: AppTheme.crowdLow,
          duration: const Duration(seconds: 2),
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            locationProvider.locationError ??
                'Unable to get GPS fix. Showing active map center.',
          ),
          backgroundColor: AppTheme.crowdHigh,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final locationProvider = Provider.of<LocationProvider>(context);
    final locations = locationProvider.locations;

    final userCenter = LatLng(
      locationProvider.activeLat,
      locationProvider.activeLng,
    );

    if (!_hasCenteredOnUser && locationProvider.hasLiveCoordinates) {
      _hasCenteredOnUser = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _mapController.move(userCenter, 12.5);
        }
      });
    }

    final tileUrl = _useDarkTiles
        ? 'https://basemaps.cartocdn.com/dark_all/{z}/{x}/{y}@2x.png?key=$_cartoApiKey'
        : 'https://basemaps.cartocdn.com/rastertiles/voyager/{z}/{x}/{y}@2x.png?key=$_cartoApiKey';

    return Scaffold(
      appBar: AppBar(
        title: const Text('Live Crowd Heatmap'),
        actions: [
          IconButton(
            tooltip: _useDarkTiles ? 'Switch to Street Map' : 'Switch to Dark Map',
            icon: Icon(
              _useDarkTiles ? Icons.layers_outlined : Icons.dark_mode_outlined,
              color: Colors.white70,
            ),
            onPressed: () => setState(() => _useDarkTiles = !_useDarkTiles),
          ),
          IconButton(
            tooltip: 'Center on Live GPS',
            icon: locationProvider.isDetectingLocation
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: AppTheme.primaryBlue,
                    ),
                  )
                : const Icon(Icons.my_location_rounded,
                    color: AppTheme.primaryBlue),
            onPressed: () => _centerOnLiveGps(locationProvider),
          ),
        ],
      ),
      body: Stack(
        children: [
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: userCenter,
              initialZoom: 12.0,
              minZoom: 3,
              maxZoom: 18,
              onTap: _handleMapTap,
            ),
            children: [
              TileLayer(
                urlTemplate: tileUrl,
                userAgentPackageName: 'com.crowdpulse.app',
              ),

              // Heat halos + 4 km GPS detection radar circle
              CircleLayer(
                circles: [
                  if (locationProvider.hasLiveCoordinates)
                    CircleMarker(
                      point: userCenter,
                      radius: 2500,
                      useRadiusInMeter: true,
                      color: AppTheme.primaryBlue.withAlpha(24),
                      borderColor: AppTheme.primaryBlue.withAlpha(140),
                      borderStrokeWidth: 1.5,
                    ),
                  ...locations.map((loc) {
                    final col = _getCrowdColor(loc.currentCrowdLevel);
                    return CircleMarker(
                      point: LatLng(loc.latitude, loc.longitude),
                      radius: _getHeatRadiusMeters(loc.currentCrowdLevel),
                      useRadiusInMeter: true,
                      color: col.withAlpha(48),
                      borderColor: col.withAlpha(110),
                      borderStrokeWidth: 1,
                    );
                  }),
                ],
              ),

              // Venue pins + pulsing user pin
              MarkerLayer(
                markers: [
                  ...locations.map((loc) {
                    final col = _getCrowdColor(loc.currentCrowdLevel);
                    final isSelected = _selectedLocation?.id == loc.id;
                    return Marker(
                      point: LatLng(loc.latitude, loc.longitude),
                      width: isSelected ? 44 : 34,
                      height: isSelected ? 44 : 34,
                      child: GestureDetector(
                        onTap: () {
                          setState(() {
                            _tappedAreaRadar = null;
                            _selectedLocation = loc;
                          });
                        },
                        child: Container(
                          decoration: BoxDecoration(
                            color: col,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: Colors.white,
                              width: isSelected ? 3 : 2,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: col.withAlpha(160),
                                blurRadius: isSelected ? 12 : 6,
                              ),
                            ],
                          ),
                          child: Icon(
                            Icons.location_on_rounded,
                            color: Colors.white,
                            size: isSelected ? 22 : 17,
                          ),
                        ),
                      ),
                    );
                  }),
                  if (locationProvider.hasLiveCoordinates)
                    Marker(
                      point: userCenter,
                      width: 24,
                      height: 24,
                      child: Container(
                        decoration: BoxDecoration(
                          color: AppTheme.primaryBlue,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 3),
                          boxShadow: [
                            BoxShadow(
                              color: AppTheme.primaryBlue.withAlpha(180),
                              blurRadius: 12,
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),

          // Top Legend & Live Area Strip
          Positioned(
            top: 12,
            left: 12,
            right: 12,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: AppTheme.cardDark.withAlpha(235),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppTheme.cardBorder),
                    boxShadow: const [
                      BoxShadow(color: Colors.black38, blurRadius: 8)
                    ],
                  ),
                  child: Wrap(
                    spacing: 12,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      _buildLegendItem(AppTheme.crowdLow, 'Low'),
                      _buildLegendItem(AppTheme.crowdModerate, 'Moderate'),
                      _buildLegendItem(AppTheme.crowdHigh, 'High'),
                      _buildLegendItem(AppTheme.primaryBlue, 'You'),
                    ],
                  ),
                ),
                if (locationProvider.userAreaLabel != null) ...[
                  const SizedBox(height: 6),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: AppTheme.cardDark.withAlpha(225),
                      borderRadius: BorderRadius.circular(10),
                      border:
                          Border.all(color: AppTheme.primaryBlue.withAlpha(80)),
                    ),
                    child: Text(
                      '📍 ${locationProvider.userAreaLabel} • Tap any pin or area',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ],
            ),
          ),

          // Zoom Controls on Right
          Positioned(
            right: 12,
            bottom: (_selectedLocation != null || _tappedAreaRadar != null)
                ? 170
                : 20,
            child: Column(
              children: [
                _ZoomBtn(
                  icon: Icons.add,
                  onTap: () => _mapController.move(
                    _mapController.camera.center,
                    (_mapController.camera.zoom + 1).clamp(3.0, 18.0),
                  ),
                ),
                const SizedBox(height: 6),
                _ZoomBtn(
                  icon: Icons.remove,
                  onTap: () => _mapController.move(
                    _mapController.camera.center,
                    (_mapController.camera.zoom - 1).clamp(3.0, 18.0),
                  ),
                ),
              ],
            ),
          ),

          if (_isCalibratingTap)
            const Positioned(
              bottom: 24,
              left: 0,
              right: 0,
              child: Center(
                child: Card(
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: AppTheme.primaryBlue),
                        ),
                        SizedBox(width: 10),
                        Text('Scanning area crowd density...',
                            style: TextStyle(fontSize: 12)),
                      ],
                    ),
                  ),
                ),
              ),
            ),

          // Selected Venue Preview Card
          if (_selectedLocation != null)
            Positioned(
              bottom: 16,
              left: 16,
              right: 16,
              child: _buildLocationSheet(_selectedLocation!, locationProvider),
            ),

          // Tapped Area Crowd Radar Card
          if (_selectedLocation == null && _tappedAreaRadar != null)
            Positioned(
              bottom: 16,
              left: 16,
              right: 16,
              child: _buildTappedAreaSheet(_tappedAreaRadar!),
            ),
        ],
      ),
    );
  }

  Widget _buildLegendItem(Color color, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 9,
          height: 9,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(label,
            style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600)),
      ],
    );
  }

  Widget _buildLocationSheet(
      LocationModel loc, LocationProvider locationProvider) {
    final badgeColor = _getCrowdColor(loc.currentCrowdLevel);
    final dist = locationProvider.calculateDistanceInKm(
      loc.latitude,
      loc.longitude,
    );

    return Card(
      color: AppTheme.cardDark,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AppTheme.cardBorder),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        loc.name,
                        style: const TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 15),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        '${loc.category} • $dist km away',
                        style: const TextStyle(
                            color: AppTheme.textMuted, fontSize: 11.5),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close, size: 18),
                  onPressed: () => setState(() => _selectedLocation = null),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: badgeColor.withAlpha(35),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: badgeColor.withAlpha(120)),
                  ),
                  child: Text(
                    '${loc.currentCrowdLevel.label} Crowd',
                    style: TextStyle(
                        color: badgeColor,
                        fontWeight: FontWeight.bold,
                        fontSize: 12),
                  ),
                ),
                const SizedBox(width: 10),
                Text('~${loc.estimatedWaitTime}m wait',
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w600)),
                const Spacer(),
                ElevatedButton(
                  onPressed: () => context.push('/location/${loc.id}'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.primaryBlue,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 8),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8)),
                  ),
                  child: const Text('View Details',
                      style:
                          TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTappedAreaSheet(Map<String, dynamic> radar) {
    final density = radar['density'] as Map<String, dynamic>?;
    final crowd = density?['areaCrowdLevel']?.toString() ??
        density?['crowdLevel']?.toString() ??
        'Moderate';
    final wait = density?['waitTimeMinutes'] ?? 10;
    final bestWindow =
        density?['bestTimeWindow']?.toString() ?? '2:00 PM – 4:00 PM';
    final color = AppTheme.getCrowdColor(crowd);

    return Card(
      color: AppTheme.cardDark,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: AppTheme.primaryBlue.withAlpha(110)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.radar_rounded,
                    color: AppTheme.primaryBlue, size: 18),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    radar['name']?.toString() ?? 'Area Crowd Radar',
                    style: const TextStyle(
                        fontWeight: FontWeight.bold, fontSize: 14),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close, size: 18),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                  onPressed: () => setState(() => _tappedAreaRadar = null),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: color.withAlpha(35),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    '$crowd Area Crowd',
                    style: TextStyle(
                        color: color,
                        fontWeight: FontWeight.bold,
                        fontSize: 12),
                  ),
                ),
                const SizedBox(width: 10),
                Text('~$wait min est. wait',
                    style: const TextStyle(fontSize: 12)),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'Best Window: $bestWindow',
              style: const TextStyle(color: AppTheme.crowdLow, fontSize: 11.5),
            ),
          ],
        ),
      ),
    );
  }
}

class _ZoomBtn extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;

  const _ZoomBtn({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppTheme.cardDark.withAlpha(235),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: const BorderSide(color: AppTheme.cardBorder),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: SizedBox(
          width: 38,
          height: 38,
          child: Icon(icon, color: Colors.white, size: 20),
        ),
      ),
    );
  }
}
