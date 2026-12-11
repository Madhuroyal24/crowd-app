import 'package:cloud_firestore/cloud_firestore.dart';
import 'location_model.dart';

class CrowdReportModel {
  final String id;
  final String locationId;
  final String userId;
  final CrowdLevel crowdLevel;
  final int waitingTime; // minutes
  final DateTime timestamp;
  final String comment;
  final String userName;
  final String source;

  CrowdReportModel({
    required this.id,
    required this.locationId,
    required this.userId,
    required this.crowdLevel,
    required this.waitingTime,
    required this.timestamp,
    this.comment = '',
    this.userName = 'Community Member',
    this.source = 'user',
  });

  factory CrowdReportModel.fromMap(Map<String, dynamic> map, String docId) {
    DateTime ts = DateTime.now();
    if (map['timestamp'] is Timestamp) {
      ts = (map['timestamp'] as Timestamp).toDate();
    } else if (map['ts'] is num) {
      ts = DateTime.fromMillisecondsSinceEpoch((map['ts'] as num).toInt());
    } else if (map['timestamp'] is num) {
      ts = DateTime.fromMillisecondsSinceEpoch((map['timestamp'] as num).toInt());
    }

    final rawCrowd = map['crowdLevel'] ?? map['crowd'] ?? 'Moderate';
    final wait = (map['waitingTime'] ?? map['wait'] as num?)?.toInt() ?? 5;
    final user = map['userName'] ?? map['user'] ?? 'Community Member';

    return CrowdReportModel(
      id: docId.isNotEmpty ? docId : (map['id']?.toString() ?? ''),
      locationId: map['locationId'] ?? map['venueId'] ?? '',
      userId: map['userId'] ?? 'user',
      crowdLevel: CrowdLevelExtension.fromString(rawCrowd.toString()),
      waitingTime: wait,
      timestamp: ts,
      comment: map['comment']?.toString() ?? '',
      userName: user.toString(),
      source: map['source']?.toString() ?? 'user',
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'locationId': locationId,
      'venueId': locationId,
      'userId': userId,
      'crowdLevel': crowdLevel.label,
      'crowd': crowdLevel.label,
      'waitingTime': waitingTime,
      'wait': waitingTime,
      'timestamp': Timestamp.fromDate(timestamp),
      'ts': timestamp.millisecondsSinceEpoch,
      'comment': comment,
      'userName': userName,
      'user': userName,
      'source': source,
    };
  }
}
