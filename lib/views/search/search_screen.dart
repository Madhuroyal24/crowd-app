import 'dart:async';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../providers/location_provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/favorites_provider.dart';
import '../../models/location_model.dart';
import '../../config/theme.dart';
import '../home/home_screen.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final _searchController = TextEditingController();
  Timer? _debounce;
  bool _isSearchingRemote = false;
  bool _isCalibratingPlace = false;
  bool _isAddingVenue = false;

  List<Map<String, dynamic>> _remotePlaces = [];
  Map<String, dynamic>? _selectedRadarPlace;
  List<LocationModel> _nearbyForSelected = [];
  String _localCategory = 'All';

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final providerQuery =
        Provider.of<LocationProvider>(context, listen: false).searchQuery;
    if (providerQuery.isNotEmpty && _searchController.text != providerQuery) {
      _searchController.text = providerQuery;
      _searchController.selection = TextSelection.fromPosition(
        TextPosition(offset: providerQuery.length),
      );
      _triggerRemoteSuggest(providerQuery);
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged(String val) {
    final locationProvider =
        Provider.of<LocationProvider>(context, listen: false);
    locationProvider.setSearchQuery(val);

    _debounce?.cancel();
    final q = val.trim();
    if (q.length < 2) {
      setState(() {
        _remotePlaces = [];
        _isSearchingRemote = false;
      });
      return;
    }

    _debounce = Timer(const Duration(milliseconds: 220), () {
      _triggerRemoteSuggest(q);
    });
  }

  Future<void> _triggerRemoteSuggest(String q) async {
    if (q.trim().length < 2) return;
    setState(() => _isSearchingRemote = true);
    final locationProvider =
        Provider.of<LocationProvider>(context, listen: false);
    final res = await locationProvider.suggestLocations(q.trim());
    if (!mounted) return;
    final rawLocations = res['locations'];
    setState(() {
      _isSearchingRemote = false;
      _remotePlaces = rawLocations is List
          ? rawLocations
              .whereType<Map>()
              .map((m) => Map<String, dynamic>.from(m))
              .toList()
          : [];
    });
  }

  Future<void> _selectRemotePlace(Map<String, dynamic> place) async {
    FocusScope.of(context).unfocus();
    setState(() => _isCalibratingPlace = true);
    final locationProvider =
        Provider.of<LocationProvider>(context, listen: false);

    final calibrated = await locationProvider.calibrateToLocation(
      name: place['name']?.toString() ?? 'Selected Location',
      address: place['address']?.toString() ?? place['city']?.toString(),
      placeId: place['placeId']?.toString(),
      lat: (place['lat'] as num?)?.toDouble(),
      lng: (place['lng'] as num?)?.toDouble(),
    );

    if (!mounted) return;

    if (calibrated == null) {
      setState(() => _isCalibratingPlace = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not resolve coordinates for this place.'),
          backgroundColor: AppTheme.crowdHigh,
        ),
      );
      return;
    }

    final nearby = await locationProvider.getNearbyVenues(
      lat: calibrated['lat'] as double,
      lng: calibrated['lng'] as double,
      radius: 10.0,
    );

    if (!mounted) return;
    setState(() {
      _isCalibratingPlace = false;
      _selectedRadarPlace = {
        ...place,
        'name': calibrated['name'],
        'address': calibrated['address'],
        'lat': calibrated['lat'],
        'lng': calibrated['lng'],
        'density': calibrated['density'],
      };
      _nearbyForSelected = nearby;
    });
  }

  Future<void> _trackAndReportSelectedPlace() async {
    final place = _selectedRadarPlace;
    if (place == null || _isAddingVenue) return;

    setState(() => _isAddingVenue = true);
    final locationProvider =
        Provider.of<LocationProvider>(context, listen: false);

    final lat = (place['lat'] as num?)?.toDouble() ?? locationProvider.activeLat;
    final lng = (place['lng'] as num?)?.toDouble() ?? locationProvider.activeLng;

    final created = await locationProvider.addAndTrackVenue(
      name: place['name']?.toString() ?? 'Tracked Venue',
      category: place['category']?.toString() ?? 'Place',
      address: place['address']?.toString() ?? place['city']?.toString() ?? '',
      city: place['city']?.toString() ?? 'India',
      lat: lat,
      lng: lng,
    );

    if (!mounted) return;
    setState(() => _isAddingVenue = false);

    if (created != null) {
      context.push('/location/${created.id}');
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Unable to add place to live tracker right now.'),
          backgroundColor: AppTheme.crowdHigh,
        ),
      );
    }
  }

  Future<void> _detectCurrentGps() async {
    FocusScope.of(context).unfocus();
    final locationProvider =
        Provider.of<LocationProvider>(context, listen: false);
    final ok = await locationProvider.detectLiveLocation(requestPermission: true);
    if (!mounted) return;
    if (ok) {
      final area = locationProvider.userAreaLabel ??
          '${locationProvider.activeLat.toStringAsFixed(4)}, ${locationProvider.activeLng.toStringAsFixed(4)}';
      setState(() {
        _selectedRadarPlace = {
          'name': area,
          'address': locationProvider.userFullAddress ?? area,
          'city': area,
          'category': 'Current GPS Location',
          'lat': locationProvider.activeLat,
          'lng': locationProvider.activeLng,
          'density': locationProvider.areaDensity,
        };
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('📍 Calibrated to $area'),
          backgroundColor: AppTheme.crowdLow,
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            locationProvider.locationError ?? 'Could not detect GPS location.',
          ),
          backgroundColor: AppTheme.crowdHigh,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final locationProvider = Provider.of<LocationProvider>(context);
    final authProvider = Provider.of<AuthProvider>(context);
    final favoritesProvider = Provider.of<FavoritesProvider>(context);

    final query = _searchController.text.trim().toLowerCase();
    final catalogMatches = locationProvider.allVenues.where((loc) {
      final catOk = _localCategory == 'All' ||
          loc.category.toLowerCase() == _localCategory.toLowerCase();
      if (!catOk) return false;
      if (query.isEmpty) return true;
      final tokens =
          query.replaceAll(',', ' ').split(RegExp(r'\s+')).where((t) => t.isNotEmpty);
      final target =
          '${loc.name} ${loc.category} ${loc.address} ${loc.city} ${loc.area}'
              .toLowerCase();
      return tokens.every((t) => target.contains(t));
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Search Venues & Queues',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            tooltip: 'Detect Live GPS',
            onPressed: locationProvider.isDetectingLocation
                ? null
                : _detectCurrentGps,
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
          ),
        ],
      ),
      body: Column(
        children: [
          // Search Input Bar
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: TextField(
              controller: _searchController,
              onChanged: _onSearchChanged,
              onSubmitted: _triggerRemoteSuggest,
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                hintText: 'Search any place, college, hospital, mall, bank...',
                hintStyle:
                    const TextStyle(color: AppTheme.textMuted, fontSize: 13),
                prefixIcon:
                    const Icon(Icons.search, color: AppTheme.primaryBlue),
                suffixIcon: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_isSearchingRemote)
                      const Padding(
                        padding: EdgeInsets.only(right: 8),
                        child: SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: AppTheme.primaryBlue,
                          ),
                        ),
                      ),
                    if (_searchController.text.isNotEmpty)
                      IconButton(
                        icon:
                            const Icon(Icons.clear, color: AppTheme.textMuted),
                        onPressed: () {
                          _searchController.clear();
                          locationProvider.setSearchQuery('');
                          setState(() {
                            _remotePlaces = [];
                            _isSearchingRemote = false;
                          });
                        },
                      ),
                  ],
                ),
              ),
            ),
          ),

          // Use Current Location Quick Bar
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
            child: InkWell(
              onTap: locationProvider.isDetectingLocation
                  ? null
                  : _detectCurrentGps,
              borderRadius: BorderRadius.circular(12),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: AppTheme.primaryBlue.withAlpha(22),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppTheme.primaryBlue.withAlpha(75)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.near_me_rounded,
                        color: Color(0xFF38BDF8), size: 17),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        locationProvider.userAreaLabel != null
                            ? 'Active Area: ${locationProvider.userAreaLabel}'
                            : 'Use Current Location (GPS) to find nearest queues',
                        style: const TextStyle(
                          color: Color(0xFFE0F2FE),
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const Text(
                      'Detect',
                      style: TextStyle(
                        color: AppTheme.primaryBlue,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          const SizedBox(height: 6),

          // Categories Filter Row
          SizedBox(
            height: 44,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: locationProvider.categories.length,
              itemBuilder: (context, index) {
                final category = locationProvider.categories[index];
                final isSelected = _localCategory == category;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: FilterChip(
                    label: Text(category),
                    selected: isSelected,
                    selectedColor: AppTheme.primaryBlue.withAlpha(50),
                    backgroundColor: AppTheme.cardDark,
                    side: BorderSide(
                      color: isSelected
                          ? AppTheme.primaryBlue
                          : AppTheme.cardBorder,
                    ),
                    checkmarkColor: AppTheme.primaryBlue,
                    labelStyle: TextStyle(
                      color: isSelected ? Colors.white : AppTheme.textMuted,
                      fontSize: 11,
                      fontWeight:
                          isSelected ? FontWeight.bold : FontWeight.normal,
                    ),
                    onSelected: (_) =>
                        setState(() => _localCategory = category),
                  ),
                );
              },
            ),
          ),

          const SizedBox(height: 8),

          // Combined Results List (Area Radar + Google/OSM Places + Catalog Venues)
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
              children: [
                if (_isCalibratingPlace)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 16),
                    child: Center(
                      child: CircularProgressIndicator(
                          color: AppTheme.primaryBlue),
                    ),
                  ),

                // Selected External Place / GPS Live Area Radar Card
                if (_selectedRadarPlace != null) ...[
                  _buildRadarCard(_selectedRadarPlace!),
                  const SizedBox(height: 14),
                ],

                // Live Places & Landmarks from /api/locations/suggest
                if (_remotePlaces.isNotEmpty) ...[
                  const Padding(
                    padding: EdgeInsets.only(bottom: 8),
                    child: Text(
                      '📍 Live Places & Landmarks (Tap for Crowd Radar)',
                      style: TextStyle(
                        color: Color(0xFF93C5FD),
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  ..._remotePlaces.map((place) {
                    final dist = (place['distKm'] as num?)?.toDouble();
                    final lat = (place['lat'] as num?)?.toDouble();
                    final lng = (place['lng'] as num?)?.toDouble();
                    final computedDist = dist ??
                        (lat != null && lng != null
                            ? locationProvider.calculateDistanceInKm(lat, lng)
                            : null);
                    return Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      decoration: BoxDecoration(
                        color: AppTheme.cardDark,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AppTheme.cardBorder),
                      ),
                      child: ListTile(
                        onTap: () => _selectRemotePlace(place),
                        leading: Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: AppTheme.primaryBlue.withAlpha(30),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(
                            Icons.location_on_rounded,
                            color: AppTheme.primaryBlue,
                          ),
                        ),
                        title: Text(
                          place['name']?.toString() ?? '',
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                            fontSize: 14,
                          ),
                        ),
                        subtitle: Text(
                          '${place['category'] ?? 'Location'} • ${place['address'] ?? place['city'] ?? ''}',
                          style: const TextStyle(
                              color: AppTheme.textMuted, fontSize: 11.5),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        trailing: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            if (computedDist != null)
                              Text(
                                '${computedDist.toStringAsFixed(1)} km',
                                style: const TextStyle(
                                  color: Color(0xFF38BDF8),
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            const Icon(Icons.radar_rounded,
                                color: AppTheme.textMuted, size: 16),
                          ],
                        ),
                      ),
                    );
                  }),
                  const SizedBox(height: 12),
                ],

                // Catalog Venues Section
                if (catalogMatches.isNotEmpty) ...[
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(
                      query.isEmpty
                          ? '🏢 Nearest Monitored Venues (${catalogMatches.length})'
                          : '🏢 Matching Monitored Venues (${catalogMatches.length})',
                      style: const TextStyle(
                        color: AppTheme.textMuted,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  ...catalogMatches.map((location) {
                    final distance = locationProvider.calculateDistanceInKm(
                      location.latitude,
                      location.longitude,
                    );
                    final isFav = favoritesProvider.isFavorite(location.id);
                    return LocationCard(
                      location: location,
                      distanceInKm: distance,
                      isFavorite: isFav,
                      onFavoriteToggle: () {
                        final uid = authProvider.isAuthenticated
                            ? authProvider.firebaseUser!.uid
                            : 'guest';
                        favoritesProvider.toggleFavorite(uid, location.id);
                      },
                      onTap: () => context.push('/location/${location.id}'),
                    );
                  }),
                ] else if (_remotePlaces.isEmpty && !_isSearchingRemote) ...[
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 48),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: const [
                        Icon(Icons.search_off_rounded,
                            size: 56, color: AppTheme.textMuted),
                        SizedBox(height: 14),
                        Text(
                          'No matching venues or places found.',
                          style: TextStyle(color: Colors.white70, fontSize: 15),
                        ),
                        SizedBox(height: 6),
                        Text(
                          'Try typing a landmark, college, mall, hospital, or bank name.',
                          style: TextStyle(
                              color: AppTheme.textMuted, fontSize: 12),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRadarCard(Map<String, dynamic> place) {
    final density = place['density'] as Map<String, dynamic>?;
    final crowdLevel = density?['areaCrowdLevel']?.toString() ??
        density?['crowdLevel']?.toString() ??
        'Moderate';
    final waitTime = density?['waitTimeMinutes'] ?? 10;
    final occupancy = density?['occupancyPct'];
    final confidence = ((density?['confidence'] as num?)?.toDouble() ?? 0.78) * 100;
    final bestWindow =
        density?['bestTimeWindow']?.toString() ?? '2:00 PM – 4:00 PM';
    final lat = (place['lat'] as num?)?.toDouble();
    final lng = (place['lng'] as num?)?.toDouble();
    final crowdColor = AppTheme.getCrowdColor(crowdLevel);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            AppTheme.cardDark,
            AppTheme.primaryBlue.withAlpha(24),
          ],
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.primaryBlue.withAlpha(110)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: AppTheme.primaryBlue.withAlpha(45),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: const Text(
                  'LIVE AREA CROWD RADAR',
                  style: TextStyle(
                    color: Color(0xFF93C5FD),
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
              const Spacer(),
              IconButton(
                icon: const Icon(Icons.close, size: 18, color: AppTheme.textMuted),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
                onPressed: () => setState(() => _selectedRadarPlace = null),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            place['name']?.toString() ?? 'Selected Location',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 17,
              fontWeight: FontWeight.bold,
            ),
          ),
          if (place['address'] != null) ...[
            const SizedBox(height: 4),
            Text(
              place['address'].toString(),
              style: const TextStyle(color: AppTheme.textMuted, fontSize: 12),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ],
          if (lat != null && lng != null) ...[
            const SizedBox(height: 4),
            Text(
              '📍 ${lat.toStringAsFixed(4)}° N, ${lng.toStringAsFixed(4)}° E',
              style: const TextStyle(color: Color(0xFF38BDF8), fontSize: 11),
            ),
          ],
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: crowdColor.withAlpha(35),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: crowdColor.withAlpha(130)),
                ),
                child: Text(
                  '$crowdLevel Crowd',
                  style: TextStyle(
                    color: crowdColor,
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                  ),
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: AppTheme.bgDark,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: AppTheme.cardBorder),
                ),
                child: Text(
                  '~$waitTime min wait',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                    fontSize: 12,
                  ),
                ),
              ),
              if (occupancy != null)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: AppTheme.bgDark,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: AppTheme.cardBorder),
                  ),
                  child: Text(
                    '$occupancy% Occupancy',
                    style: const TextStyle(
                      color: AppTheme.textMuted,
                      fontSize: 12,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'Best Window: $bestWindow • ${confidence.round()}% AI Confidence',
            style: const TextStyle(color: AppTheme.crowdLow, fontSize: 11.5),
          ),
          if (_nearbyForSelected.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              '${_nearbyForSelected.length} monitored CrowdPulse venues nearby',
              style: const TextStyle(color: AppTheme.textMuted, fontSize: 11),
            ),
          ],
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: _isAddingVenue ? null : _trackAndReportSelectedPlace,
              icon: _isAddingVenue
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.add_location_alt_rounded, size: 17),
              label: Text(
                _isAddingVenue
                    ? 'Adding to Live Tracker...'
                    : 'Track & Report Live Crowd Here',
                style: const TextStyle(
                    fontWeight: FontWeight.bold, fontSize: 12.5),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primaryBlue,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 11),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
