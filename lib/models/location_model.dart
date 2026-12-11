import 'package:cloud_firestore/cloud_firestore.dart';
import 'crowd_report_model.dart';

enum CrowdLevel { low, moderate, high, veryHigh }

extension CrowdLevelExtension on CrowdLevel {
  String get label {
    switch (this) {
      case CrowdLevel.low:
        return 'Low';
      case CrowdLevel.moderate:
        return 'Moderate';
      case CrowdLevel.high:
        return 'High';
      case CrowdLevel.veryHigh:
        return 'Very High';
    }
  }

  static CrowdLevel fromString(String value) {
    switch (value.toLowerCase().trim()) {
      case 'low':
        return CrowdLevel.low;
      case 'moderate':
      case 'medium':
        return CrowdLevel.moderate;
      case 'high':
        return CrowdLevel.high;
      case 'very high':
      case 'veryhigh':
      case 'critical':
        return CrowdLevel.veryHigh;
      default:
        return CrowdLevel.moderate;
    }
  }
}

class LocationModel {
  final String id;
  final String name;
  final String category;
  final double latitude;
  final double longitude;
  final String address;
  final String city;
  final String area;
  final String openHours;
  final CrowdLevel currentCrowdLevel;
  final CrowdLevel predictedCrowdLevel;
  final int estimatedWaitTime; // in minutes
  final double confidence; // 0.0 - 1.0
  final int averageVisitors;
  final Map<String, dynamic> peakHours;
  final String bestTimeToVisit;
  final int bestTimeWaitTime;
  final DateTime updatedAt;
  final String imageUrl;
  final String dataState;
  final String note;
  final int? currentOccupancyPct;
  final int? currentOccupancyCount;
  final int freshObservationCount;
  final int totalObservationCount;
  final double? distKm;
  final List<CrowdReportModel> reports;

  LocationModel({
    required this.id,
    required this.name,
    required this.category,
    required this.latitude,
    required this.longitude,
    required this.address,
    this.city = '',
    this.area = '',
    this.openHours = '9:00 AM – 9:00 PM',
    required this.currentCrowdLevel,
    required this.predictedCrowdLevel,
    required this.estimatedWaitTime,
    required this.confidence,
    this.averageVisitors = 150,
    this.peakHours = const {},
    this.bestTimeToVisit = '2:00 PM – 4:00 PM',
    this.bestTimeWaitTime = 3,
    required this.updatedAt,
    this.imageUrl = '',
    this.dataState = 'LIVE_OBSERVATIONS',
    this.note = '',
    this.currentOccupancyPct,
    this.currentOccupancyCount,
    this.freshObservationCount = 0,
    this.totalObservationCount = 0,
    this.distKm,
    this.reports = const [],
  });

  factory LocationModel.fromMap(Map<String, dynamic> map, [String? docId]) {
    final rawReports = map['reports'];
    List<CrowdReportModel> parsedReports = [];
    if (rawReports is List) {
      parsedReports = rawReports.map((r) {
        if (r is Map<String, dynamic>) {
          return CrowdReportModel.fromMap(r, r['id']?.toString() ?? '');
        }
        return null;
      }).whereType<CrowdReportModel>().toList();
    }

    final id = docId ?? map['id']?.toString() ?? '';
    final lat = (map['latitude'] ?? map['lat'] as num?)?.toDouble() ?? 12.9716;
    final lng = (map['longitude'] ?? map['lng'] as num?)?.toDouble() ?? 77.5946;

    final rawCrowd = map['currentCrowdLevel'] ?? map['currentCrowd'] ?? 'Moderate';
    final rawPred = map['predictedCrowdLevel'] ?? map['predictedCrowd'] ?? rawCrowd;

    final wait = (map['estimatedWaitTime'] ?? map['waitTime'] as num?)?.toInt() ?? 10;
    final conf = (map['confidence'] as num?)?.toDouble() ?? 0.88;

    DateTime updated = DateTime.now();
    if (map['updatedAt'] is Timestamp) {
      updated = (map['updatedAt'] as Timestamp).toDate();
    } else if (map['lastCalculatedAt'] is num) {
      updated = DateTime.fromMillisecondsSinceEpoch((map['lastCalculatedAt'] as num).toInt());
    }

    return LocationModel(
      id: id,
      name: map['name'] ?? '',
      category: map['category'] ?? 'General',
      latitude: lat,
      longitude: lng,
      address: map['address'] ?? '',
      city: map['city'] ?? '',
      area: map['area'] ?? '',
      openHours: map['openHours'] ?? '9:00 AM – 9:00 PM',
      currentCrowdLevel: CrowdLevelExtension.fromString(rawCrowd.toString()),
      predictedCrowdLevel: CrowdLevelExtension.fromString(rawPred.toString()),
      estimatedWaitTime: wait,
      confidence: conf,
      averageVisitors: (map['averageVisitors'] as num?)?.toInt() ?? 150,
      peakHours: map['peakHours'] is Map ? Map<String, dynamic>.from(map['peakHours']) : const {},
      bestTimeToVisit: map['bestTimeToVisit']?.toString() ?? '2:00 PM – 4:00 PM',
      bestTimeWaitTime: (map['bestTimeWaitTime'] ?? map['bestTimeWait'] as num?)?.toInt() ?? 3,
      updatedAt: updated,
      imageUrl: map['imageUrl']?.toString() ?? '',
      dataState: map['dataState']?.toString() ?? 'LIVE_OBSERVATIONS',
      note: map['note']?.toString() ?? '',
      currentOccupancyPct: (map['currentOccupancyPct'] as num?)?.toInt(),
      currentOccupancyCount: (map['currentOccupancyCount'] as num?)?.toInt(),
      freshObservationCount: (map['freshObservationCount'] as num?)?.toInt() ?? 0,
      totalObservationCount: (map['totalObservationCount'] as num?)?.toInt() ?? parsedReports.length,
      distKm: (map['distKm'] as num?)?.toDouble(),
      reports: parsedReports,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'category': category,
      'latitude': latitude,
      'longitude': longitude,
      'lat': latitude,
      'lng': longitude,
      'address': address,
      'city': city,
      'area': area,
      'openHours': openHours,
      'currentCrowdLevel': currentCrowdLevel.label,
      'currentCrowd': currentCrowdLevel.label,
      'predictedCrowdLevel': predictedCrowdLevel.label,
      'predictedCrowd': predictedCrowdLevel.label,
      'estimatedWaitTime': estimatedWaitTime,
      'waitTime': estimatedWaitTime,
      'confidence': confidence,
      'averageVisitors': averageVisitors,
      'peakHours': peakHours,
      'bestTimeToVisit': bestTimeToVisit,
      'bestTimeWaitTime': bestTimeWaitTime,
      'bestTimeWait': bestTimeWaitTime,
      'updatedAt': Timestamp.fromDate(updatedAt),
      'imageUrl': imageUrl,
      'dataState': dataState,
      'note': note,
      'reports': reports.map((r) => r.toMap()).toList(),
    };
  }
}
