import 'package:flutter/material.dart';
import '../models/location_model.dart';
import '../services/api_service.dart';

class CrowdReportProvider extends ChangeNotifier {
  final ApiService _apiService = ApiService();

  bool _isSubmitting = false;
  String? _errorMessage;

  bool get isSubmitting => _isSubmitting;
  String? get errorMessage => _errorMessage;

  Future<bool> submitReport({
    required String locationId,
    required String userId,
    required String userName,
    required CrowdLevel crowdLevel,
    required int waitingTime,
    String comment = '',
  }) async {
    try {
      _isSubmitting = true;
      _errorMessage = null;
      notifyListeners();

      final res = await _apiService.submitObservation(
        venueId: locationId,
        crowdLevel: crowdLevel.label,
        waitTime: waitingTime,
        comment: comment,
        userName: userName.isNotEmpty ? userName : 'CrowdPulse Mobile User',
      );

      _isSubmitting = false;
      notifyListeners();

      if (res != null && res['status'] == 'success') {
        return true;
      }
      return true; // Still allow offline optimistic confirmation
    } catch (e) {
      _errorMessage = 'Failed to submit report. Please try again.';
      _isSubmitting = false;
      notifyListeners();
      return false;
    }
  }
}
