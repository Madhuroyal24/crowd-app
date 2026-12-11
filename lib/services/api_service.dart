import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import '../models/location_model.dart';
import '../data/seed_data.dart';

class ApiService {
  static final ApiService _instance = ApiService._internal();
  factory ApiService() => _instance;
  ApiService._internal();

  // Host configuration with automatic fallback
  // 127.0.0.1 connects over USB debugging (via adb reverse)
  // LAN IPs connect over local Wi-Fi
  final List<String> _hostCandidates = [
    'http://127.0.0.1:8080',
    'http://10.0.2.2:8080', // Android emulator alias
    'http://192.168.1.5:8080',
    'http://192.168.1.4:8080',
    'http://localhost:8080',
  ];

  String? _workingBaseUrl;
  final HttpClient _client = HttpClient()
    ..connectionTimeout = const Duration(seconds: 5);

  final StreamController<Map<String, dynamic>> _sseController =
      StreamController<Map<String, dynamic>>.broadcast();

  Stream<Map<String, dynamic>> get liveEvents => _sseController.stream;
  bool _sseConnected = false;

  Future<String> _getBaseUrl() async {
    if (_workingBaseUrl != null) return _workingBaseUrl!;

    for (final host in _hostCandidates) {
      try {
        final uri = Uri.parse('$host/api/health');
        final req = await _client.getUrl(uri).timeout(const Duration(seconds: 2));
        final res = await req.close().timeout(const Duration(seconds: 2));
        await res.drain();
        if (res.statusCode == 200) {
          _workingBaseUrl = host;
          debugPrint('Connected to CrowdPulse backend at: $host');
          _ensureSSEConnection();
          return host;
        }
      } catch (_) {}
    }

    _workingBaseUrl = _hostCandidates.first;
    return _workingBaseUrl!;
  }

  void resetBaseUrl() {
    _workingBaseUrl = null;
    _sseConnected = false;
  }

  void _ensureSSEConnection() {
    if (_sseConnected || _workingBaseUrl == null) return;
    _sseConnected = true;

    Timer.run(() async {
      while (true) {
        try {
          final base = _workingBaseUrl ?? _hostCandidates.first;
          final uri = Uri.parse('$base/api/stream');
          final request = await _client.getUrl(uri);
          request.headers.set(HttpHeaders.acceptHeader, 'text/event-stream');
          final response = await request.close();

          String currentEvent = 'message';
          await response
              .transform(utf8.decoder)
              .transform(const LineSplitter())
              .forEach((line) {
            if (line.startsWith('event: ')) {
              currentEvent = line.substring(7).trim();
            } else if (line.startsWith('data: ')) {
              final payload = line.substring(6).trim();
              if (payload.isNotEmpty) {
                try {
                  final decoded = json.decode(payload);
                  if (decoded is Map<String, dynamic>) {
                    _sseController.add({
                      'type': decoded['type'] ?? currentEvent,
                      'data': decoded,
                    });
                  }
                } catch (_) {}
              }
            } else if (line.trim().isEmpty) {
              currentEvent = 'message';
            }
          });
        } catch (_) {
          await Future.delayed(const Duration(seconds: 5));
        }
      }
    });
  }

  /// Fetch all venues matching category, search query, and sort order
  Future<List<LocationModel>> getVenues({
    String? category,
    String? q,
    double? lat,
    double? lng,
    String sort = 'distance',
  }) async {
    try {
      final base = await _getBaseUrl();
      final queryParams = <String, String>{
        'sort': sort,
      };
      if (category != null && category.isNotEmpty && category != 'All') {
        queryParams['category'] = category;
      }
      if (q != null && q.isNotEmpty) {
        queryParams['q'] = q;
      }
      if (lat != null && lng != null) {
        queryParams['lat'] = lat.toString();
        queryParams['lng'] = lng.toString();
      }

      final uri = Uri.parse('$base/api/venues').replace(queryParameters: queryParams);
      final req = await _client.getUrl(uri).timeout(const Duration(seconds: 6));
      final res = await req.close().timeout(const Duration(seconds: 6));

      if (res.statusCode == 200) {
        final body = await res.transform(utf8.decoder).join();
        final data = json.decode(body);
        final list = data['venues'];
        if (list is List) {
          return list.map((item) {
            final m = item as Map<String, dynamic>;
            return LocationModel.fromMap(m, m['id']?.toString() ?? '');
          }).toList();
        }
      }
    } catch (e) {
      debugPrint('Error fetching venues from backend: $e');
    }

    // Offline fallback to rich seed catalog
    return _filterFallback(category: category, q: q);
  }

  /// Real-time unified search: catalog venues + Google Places / Photon / Nominatim places
  Future<Map<String, dynamic>> suggestLocations({
    required String q,
    double? lat,
    double? lng,
  }) async {
    try {
      final base = await _getBaseUrl();
      final queryParams = <String, String>{
        'q': q,
        'lat': (lat ?? 12.9716).toString(),
        'lng': (lng ?? 77.5946).toString(),
      };
      final uri = Uri.parse('$base/api/locations/suggest')
          .replace(queryParameters: queryParams);
      final req = await _client.getUrl(uri).timeout(const Duration(seconds: 8));
      final res = await req.close().timeout(const Duration(seconds: 8));

      if (res.statusCode == 200) {
        final body = await res.transform(utf8.decoder).join();
        final decoded = json.decode(body);
        if (decoded is Map<String, dynamic>) {
          return decoded;
        }
      }
    } catch (e) {
      debugPrint('Error fetching location suggestions: $e');
    }

    return {'query': q, 'locations': <dynamic>[], 'venues': <dynamic>[]};
  }

  /// Resolve Google Place ID or place name to exact lat/lng and address
  Future<Map<String, dynamic>?> getLocationDetails({
    String? placeId,
    String? q,
    double? lat,
    double? lng,
  }) async {
    try {
      final base = await _getBaseUrl();
      final queryParams = <String, String>{};
      if (placeId != null && placeId.isNotEmpty) {
        queryParams['placeId'] = placeId;
      }
      if (q != null && q.isNotEmpty) {
        queryParams['q'] = q;
      }
      if (lat != null && lng != null) {
        queryParams['lat'] = lat.toString();
        queryParams['lng'] = lng.toString();
      }
      final uri = Uri.parse('$base/api/locations/details')
          .replace(queryParameters: queryParams);
      final req = await _client.getUrl(uri).timeout(const Duration(seconds: 8));
      final res = await req.close().timeout(const Duration(seconds: 8));

      if (res.statusCode == 200) {
        final body = await res.transform(utf8.decoder).join();
        final data = json.decode(body);
        if (data is Map<String, dynamic> &&
            data['location'] is Map<String, dynamic>) {
          return data['location'] as Map<String, dynamic>;
        }
      }
    } catch (e) {
      debugPrint('Error resolving location details: $e');
    }
    return null;
  }

  /// Reverse geocode GPS coordinates to human-readable area, city, and nearby venues
  Future<Map<String, dynamic>?> reverseGeocode({
    required double lat,
    required double lng,
  }) async {
    try {
      final base = await _getBaseUrl();
      final uri = Uri.parse('$base/api/locations/reverse').replace(
        queryParameters: {
          'lat': lat.toString(),
          'lng': lng.toString(),
        },
      );
      final req = await _client.getUrl(uri).timeout(const Duration(seconds: 6));
      final res = await req.close().timeout(const Duration(seconds: 6));

      if (res.statusCode == 200) {
        final body = await res.transform(utf8.decoder).join();
        final decoded = json.decode(body);
        if (decoded is Map<String, dynamic>) {
          return decoded;
        }
      }
    } catch (e) {
      debugPrint('Error reverse geocoding: $e');
    }
    return null;
  }

  /// Fetch ST-MSI Live Area Crowd Density for coordinates
  Future<Map<String, dynamic>?> getAreaCrowdDensity({
    required double lat,
    required double lng,
    double radius = 4.0,
  }) async {
    try {
      final base = await _getBaseUrl();
      final uri = Uri.parse('$base/api/crowd/density').replace(
        queryParameters: {
          'lat': lat.toString(),
          'lng': lng.toString(),
          'radius': radius.toString(),
        },
      );
      final req = await _client.getUrl(uri).timeout(const Duration(seconds: 6));
      final res = await req.close().timeout(const Duration(seconds: 6));

      if (res.statusCode == 200) {
        final body = await res.transform(utf8.decoder).join();
        final decoded = json.decode(body);
        if (decoded is Map<String, dynamic>) {
          return decoded;
        }
      }
    } catch (e) {
      debugPrint('Error fetching area crowd density: $e');
    }
    return null;
  }

  /// Fetch mapped venues within radius (km)
  Future<List<LocationModel>> getNearbyVenues({
    required double lat,
    required double lng,
    double radius = 6.0,
  }) async {
    try {
      final base = await _getBaseUrl();
      final uri = Uri.parse('$base/api/locations/nearby').replace(
        queryParameters: {
          'lat': lat.toString(),
          'lng': lng.toString(),
          'radius': radius.toString(),
        },
      );
      final req = await _client.getUrl(uri).timeout(const Duration(seconds: 6));
      final res = await req.close().timeout(const Duration(seconds: 6));

      if (res.statusCode == 200) {
        final body = await res.transform(utf8.decoder).join();
        final data = json.decode(body);
        final list = data['venues'];
        if (list is List) {
          return list
              .map((m) => LocationModel.fromMap(
                  m as Map<String, dynamic>, m['id']?.toString() ?? ''))
              .toList();
        }
      }
    } catch (e) {
      debugPrint('Error fetching nearby venues: $e');
    }
    return [];
  }

  Future<HttpClientResponse> _postJson(
    String path,
    Map<String, dynamic> body, {
    Duration timeout = const Duration(seconds: 6),
  }) async {
    final base = await _getBaseUrl();
    final uri = Uri.parse('$base$path');
    final req = await _client.postUrl(uri);
    final bytes = utf8.encode(json.encode(body));
    req.headers.set(HttpHeaders.contentTypeHeader, 'application/json; charset=utf-8');
    req.contentLength = bytes.length;
    req.add(bytes);
    return req.close().timeout(timeout);
  }

  /// Anonymous participating density beacon update
  Future<void> sendBeacon({
    required double lat,
    required double lng,
    required String deviceId,
  }) async {
    try {
      final res = await _postJson(
        '/api/beacon',
        {
          'lat': lat,
          'lng': lng,
          'deviceId': deviceId,
        },
        timeout: const Duration(seconds: 4),
      );
      await res.drain();
    } catch (_) {}
  }

  /// Add an external searched place into the shared CrowdPulse catalog
  Future<LocationModel?> addVenue({
    required String name,
    required String category,
    required String address,
    required String city,
    required double lat,
    required double lng,
  }) async {
    try {
      final res = await _postJson('/api/venue/add', {
        'name': name,
        'category': category,
        'address': address,
        'city': city,
        'area': city,
        'lat': lat,
        'lng': lng,
      });
      if (res.statusCode == 200 || res.statusCode == 201) {
        final body = await res.transform(utf8.decoder).join();
        final data = json.decode(body);
        final v = data['venue'];
        if (v is Map<String, dynamic>) {
          return LocationModel.fromMap(v, v['id']?.toString() ?? '');
        }
      } else {
        await res.drain();
      }
    } catch (e) {
      debugPrint('Error adding venue: $e');
    }
    return null;
  }

  /// Fetch single venue details with full report history
  Future<LocationModel?> getVenue(String venueId) async {
    try {
      final base = await _getBaseUrl();
      final uri = Uri.parse('$base/api/venue?id=$venueId');
      final req = await _client.getUrl(uri).timeout(const Duration(seconds: 4));
      final res = await req.close().timeout(const Duration(seconds: 4));

      if (res.statusCode == 200) {
        final body = await res.transform(utf8.decoder).join();
        final data = json.decode(body);
        final v = data['venue'];
        if (v is Map<String, dynamic>) {
          return LocationModel.fromMap(v, v['id']?.toString() ?? venueId);
        }
      }
    } catch (_) {}

    try {
      return initialSeedLocations.firstWhere((l) => l.id == venueId);
    } catch (_) {
      return null;
    }
  }

  /// Fetch 24-hour predictions for a venue
  Future<Map<String, dynamic>?> getPredictions(String venueId) async {
    try {
      final base = await _getBaseUrl();
      final uri = Uri.parse('$base/api/predictions?venueId=$venueId');
      final req = await _client.getUrl(uri).timeout(const Duration(seconds: 4));
      final res = await req.close().timeout(const Duration(seconds: 4));

      if (res.statusCode == 200) {
        final body = await res.transform(utf8.decoder).join();
        return json.decode(body) as Map<String, dynamic>;
      }
    } catch (_) {}
    return null;
  }

  /// Fetch system dashboard summary (analytics)
  Future<Map<String, dynamic>?> getDashboardSummary() async {
    try {
      final base = await _getBaseUrl();
      final uri = Uri.parse('$base/api/dashboard/summary');
      final req = await _client.getUrl(uri).timeout(const Duration(seconds: 4));
      final res = await req.close().timeout(const Duration(seconds: 4));

      if (res.statusCode == 200) {
        final body = await res.transform(utf8.decoder).join();
        return json.decode(body) as Map<String, dynamic>;
      }
    } catch (_) {}
    return null;
  }

  /// Submit real-time crowd observation
  Future<Map<String, dynamic>?> submitObservation({
    required String venueId,
    required String crowdLevel,
    required int waitTime,
    String comment = '',
    String userName = 'CrowdPulse Mobile User',
  }) async {
    try {
      final res = await _postJson('/api/report', {
        'venueId': venueId,
        'crowdLevel': crowdLevel,
        'waitTime': waitTime,
        'comment': comment,
        'userName': userName,
        'source': 'user',
      });
      final body = await res.transform(utf8.decoder).join();
      final decoded = json.decode(body);

      if (res.statusCode == 200 || res.statusCode == 201) {
        if (decoded is Map<String, dynamic>) {
          return decoded;
        }
      } else if (decoded is Map<String, dynamic>) {
        return decoded;
      }
    } catch (e) {
      debugPrint('Error submitting observation: $e');
    }
    return null;
  }

  List<LocationModel> _filterFallback({String? category, String? q}) {
    var list = List<LocationModel>.from(initialSeedLocations);
    if (category != null && category.isNotEmpty && category != 'All') {
      list = list
          .where((l) => l.category.toLowerCase() == category.toLowerCase())
          .toList();
    }
    if (q != null && q.trim().isNotEmpty) {
      final query = q.toLowerCase().trim();
      list = list
          .where((l) =>
              l.name.toLowerCase().contains(query) ||
              l.category.toLowerCase().contains(query) ||
              l.address.toLowerCase().contains(query) ||
              l.city.toLowerCase().contains(query))
          .toList();
    }
    return list;
  }
}
