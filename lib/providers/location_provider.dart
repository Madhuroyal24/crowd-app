import 'dart:async';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import '../models/location_model.dart';
import '../services/api_service.dart';
import '../data/seed_data.dart';

class LocationProvider extends ChangeNotifier {
  final ApiService _apiService = ApiService();

  List<LocationModel> _allVenues = List.from(initialSeedLocations);
  bool _isLoading = false;
  bool _isDetectingLocation = false;
  String? _errorMessage;
  String? _locationError;
  String _selectedCategory = 'All';
  String _searchQuery = '';

  Position? _userPosition;
  double? _activeLat;
  double? _activeLng;
  String? _userAreaLabel;
  String? _userFullAddress;
  Map<String, dynamic>? _areaDensity;

  StreamSubscription<Map<String, dynamic>>? _sseSub;

  /// Home/Map feed filtered by category & sorted nearest-first when GPS is active
  List<LocationModel> get locations => _filteredByCategory();

  /// Full synced catalog sorted nearest-first when GPS/active radar is available
  List<LocationModel> get allVenues => List.unmodifiable(_sortedByDistance(_allVenues));

  bool get isLoading => _isLoading;
  bool get isDetectingLocation => _isDetectingLocation;
  String? get errorMessage => _errorMessage;
  String? get locationError => _locationError;
  String get selectedCategory => _selectedCategory;
  String get searchQuery => _searchQuery;

  Position? get userPosition => _userPosition;
  double get activeLat => _activeLat ?? _userPosition?.latitude ?? 12.9716;
  double get activeLng => _activeLng ?? _userPosition?.longitude ?? 77.5946;
  bool get hasLiveCoordinates => _activeLat != null || _userPosition != null;
  String? get userAreaLabel => _userAreaLabel;
  String? get userFullAddress => _userFullAddress;
  Map<String, dynamic>? get areaDensity => _areaDensity;

  final List<String> categories = [
    'All',
    'Bank / ATM',
    'Hospital',
    'Supermarket',
    'Shopping Mall',
    'Airport',
    'Government Office',
    'Post Office',
  ];

  LocationProvider() {
    _init();
  }

  Future<void> _init() async {
    _listenToLiveStream();
    // Kick off catalog load immediately, and detect GPS in parallel so distances calibrate quickly
    await Future.wait([
      refresh(),
      detectLiveLocation(requestPermission: true),
    ]);
  }

  void _listenToLiveStream() {
    _sseSub?.cancel();
    _sseSub = _apiService.liveEvents.listen((event) {
      final type = event['type'];
      final data = event['data'];
      if (data is! Map<String, dynamic>) return;

      if (type == 'observation_recorded' ||
          type == 'observation_added' ||
          type == 'venue_updated') {
        final venueData = data['updatedVenueStatus'] ?? data['venue'];
        if (venueData is Map<String, dynamic>) {
          final updatedVenue =
              LocationModel.fromMap(venueData, venueData['id']?.toString() ?? '');
          final idx = _allVenues.indexWhere((l) => l.id == updatedVenue.id);
          if (idx != -1) {
            _allVenues[idx] = updatedVenue;
          } else {
            _allVenues.insert(0, updatedVenue);
          }
          notifyListeners();
        }
      } else if (type == 'venue_added') {
        final venueData = data['venue'] ?? data;
        if (venueData is Map<String, dynamic> && venueData['name'] != null) {
          final newVenue =
              LocationModel.fromMap(venueData, venueData['id']?.toString() ?? '');
          if (!_allVenues.any((l) => l.id == newVenue.id)) {
            _allVenues.insert(0, newVenue);
            notifyListeners();
          }
        }
      }
    });
  }

  Future<void> refresh() async {
    _isLoading = true;
    notifyListeners();

    try {
      final data = await _apiService.getVenues(
        lat: hasLiveCoordinates ? activeLat : null,
        lng: hasLiveCoordinates ? activeLng : null,
        sort: hasLiveCoordinates ? 'distance' : 'name',
      );
      if (data.isNotEmpty) {
        _allVenues = data;
      }
    } catch (_) {}

    _isLoading = false;
    notifyListeners();
  }

  /// Detect device GPS, reverse-geocode human-readable area, send beacon & calibrate live radar
  Future<bool> detectLiveLocation({bool requestPermission = true}) async {
    _isDetectingLocation = true;
    _locationError = null;
    notifyListeners();

    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        _locationError = 'Device GPS is turned off. Please enable Location Services.';
        _isDetectingLocation = false;
        notifyListeners();
        return false;
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied && requestPermission) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied) {
        _locationError = 'Location permission denied.';
        _isDetectingLocation = false;
        notifyListeners();
        return false;
      }
      if (permission == LocationPermission.deniedForever) {
        _locationError =
            'Location permission permanently denied. Enable it in App Settings.';
        _isDetectingLocation = false;
        notifyListeners();
        return false;
      }

      // Fast cached fix first so UI responds immediately
      final lastPos = await Geolocator.getLastKnownPosition();
      if (lastPos != null) {
        _userPosition = lastPos;
        _activeLat = lastPos.latitude;
        _activeLng = lastPos.longitude;
        notifyListeners();
      }

      // Accurate fresh GPS fix
      final pos = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
        timeLimit: const Duration(seconds: 10),
      );
      _userPosition = pos;
      _activeLat = pos.latitude;
      _activeLng = pos.longitude;
      _locationError = null;
      notifyListeners();

      // Update backend beacon, reverse geocode, area crowd radar, and nearest venues
      await Future.wait([
        _apiService.sendBeacon(
          lat: pos.latitude,
          lng: pos.longitude,
          deviceId: 'android_${pos.latitude.toStringAsFixed(2)}_${pos.longitude.toStringAsFixed(2)}',
        ),
        _hydrateAreaFromCoordinates(pos.latitude, pos.longitude),
        refresh(),
      ]);

      _isDetectingLocation = false;
      notifyListeners();
      return true;
    } catch (e) {
      if (_userPosition != null) {
        await _hydrateAreaFromCoordinates(
          _userPosition!.latitude,
          _userPosition!.longitude,
        );
        await refresh();
        _isDetectingLocation = false;
        notifyListeners();
        return true;
      }
      _locationError = 'Unable to get current GPS location. Try again outdoors.';
      _isDetectingLocation = false;
      notifyListeners();
      return false;
    }
  }

  Future<void> _hydrateAreaFromCoordinates(double lat, double lng) async {
    final results = await Future.wait([
      _apiService.reverseGeocode(lat: lat, lng: lng),
      _apiService.getAreaCrowdDensity(lat: lat, lng: lng, radius: 4.0),
    ]);

    final rev = results[0];
    if (rev != null && rev['location'] is Map<String, dynamic>) {
      final loc = rev['location'] as Map<String, dynamic>;
      _userAreaLabel = loc['name']?.toString() ??
          '${loc['area'] ?? ''}, ${loc['city'] ?? ''}'.trim();
      _userFullAddress = loc['address']?.toString();
    }

    final density = results[1];
    if (density != null) {
      _areaDensity = density;
    }
  }

  /// Calibrate active radar to any searched place/area (like web selectSearchedLocation)
  Future<Map<String, dynamic>?> calibrateToLocation({
    required String name,
    String? address,
    String? placeId,
    double? lat,
    double? lng,
  }) async {
    double? resolvedLat = lat;
    double? resolvedLng = lng;
    String resolvedName = name;
    String? resolvedAddress = address;

    if (resolvedLat == null || resolvedLng == null) {
      final details = await _apiService.getLocationDetails(
        placeId: placeId,
        q: name,
        lat: activeLat,
        lng: activeLng,
      );
      if (details != null) {
        resolvedLat = (details['lat'] as num?)?.toDouble();
        resolvedLng = (details['lng'] as num?)?.toDouble();
        resolvedName = details['name']?.toString() ?? name;
        resolvedAddress = details['address']?.toString() ?? address;
      }
    }

    if (resolvedLat == null || resolvedLng == null) {
      return null;
    }

    _activeLat = resolvedLat;
    _activeLng = resolvedLng;
    _userAreaLabel = resolvedName;
    _userFullAddress = resolvedAddress ?? resolvedName;
    notifyListeners();

    final densityFuture = _apiService.getAreaCrowdDensity(
      lat: resolvedLat,
      lng: resolvedLng,
      radius: 4.0,
    );
    await Future.wait([
      densityFuture.then((d) => _areaDensity = d),
      refresh(),
    ]);
    notifyListeners();
    return {
      'name': resolvedName,
      'address': resolvedAddress ?? resolvedName,
      'lat': resolvedLat,
      'lng': resolvedLng,
      'density': _areaDensity,
    };
  }

  /// Real-time location & venue suggestions (/api/locations/suggest)
  Future<Map<String, dynamic>> suggestLocations(String query) {
    return _apiService.suggestLocations(
      q: query,
      lat: activeLat,
      lng: activeLng,
    );
  }

  /// Fetch nearby mapped venues around coordinates
  Future<List<LocationModel>> getNearbyVenues({
    double? lat,
    double? lng,
    double radius = 6.0,
  }) {
    return _apiService.getNearbyVenues(
      lat: lat ?? activeLat,
      lng: lng ?? activeLng,
      radius: radius,
    );
  }

  /// Promote a Google/OSM searched place into a trackable CrowdPulse venue
  Future<LocationModel?> addAndTrackVenue({
    required String name,
    required String category,
    required String address,
    required String city,
    required double lat,
    required double lng,
  }) async {
    // Avoid duplicates if a venue with the same name & close coordinates already exists
    for (final existing in _allVenues) {
      if (existing.name.toLowerCase() == name.toLowerCase()) {
        return existing;
      }
    }

    final created = await _apiService.addVenue(
      name: name,
      category: category,
      address: address,
      city: city,
      lat: lat,
      lng: lng,
    );
    if (created != null) {
      _allVenues.insert(0, created);
      notifyListeners();
    }
    return created;
  }

  void setCategory(String category) {
    if (_selectedCategory == category) return;
    _selectedCategory = category;
    notifyListeners();
  }

  void setSearchQuery(String query) {
    _searchQuery = query;
    notifyListeners();
  }

  LocationModel? getLocationById(String id) {
    try {
      return _allVenues.firstWhere((loc) => loc.id == id);
    } catch (_) {
      try {
        return initialSeedLocations.firstWhere((loc) => loc.id == id);
      } catch (_) {
        return null;
      }
    }
  }

  Future<bool> submitObservation({
    required String venueId,
    required CrowdLevel crowdLevel,
    required int waitTime,
    String comment = '',
    String userName = 'CrowdPulse Mobile User',
  }) async {
    final res = await _apiService.submitObservation(
      venueId: venueId,
      crowdLevel: crowdLevel.label,
      waitTime: waitTime,
      comment: comment,
      userName: userName,
    );

    if (res != null && res['status'] == 'success') {
      _errorMessage = null;
      final updatedVenueData = res['updatedVenueStatus'];
      if (updatedVenueData is Map<String, dynamic>) {
        final updated = LocationModel.fromMap(updatedVenueData, venueId);
        final idx = _allVenues.indexWhere((l) => l.id == venueId);
        if (idx != -1) {
          _allVenues[idx] = updated;
        } else {
          _allVenues.insert(0, updated);
        }
        notifyListeners();
      }
      return true;
    }
    _errorMessage =
        res?['error']?.toString() ?? 'Network error submitting report';
    notifyListeners();
    return false;
  }

  double calculateDistanceInKm(double destLat, double destLng) {
    final d = Geolocator.distanceBetween(activeLat, activeLng, destLat, destLng);
    return double.parse((d / 1000.0).toStringAsFixed(1));
  }

  List<LocationModel> _sortedByDistance(List<LocationModel> input) {
    final list = List<LocationModel>.from(input);
    if (hasLiveCoordinates) {
      list.sort((a, b) =>
          calculateDistanceInKm(a.latitude, a.longitude)
              .compareTo(calculateDistanceInKm(b.latitude, b.longitude)));
    }
    return list;
  }

  List<LocationModel> _filteredByCategory() {
    var list = _sortedByDistance(_allVenues);
    if (_selectedCategory != 'All' && _selectedCategory.isNotEmpty) {
      list = list
          .where((loc) =>
              loc.category.toLowerCase() == _selectedCategory.toLowerCase())
          .toList();
    }
    return list;
  }

  @override
  void dispose() {
    _sseSub?.cancel();
    super.dispose();
  }
}
