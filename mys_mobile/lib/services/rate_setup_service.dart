import 'package:dio/dio.dart';
import '../core/api_client.dart';
import '../models/rate_setup.dart';

class RateSetupServiceException implements Exception {
  final String message;
  RateSetupServiceException(this.message);
}

class RateSetupService {
  Future<List<RateSetupRow>> searchAll(String query) async {
    final response = await ApiClient.instance.dio.get('/api/rate-setup', queryParameters: {'search': query});
    return (response.data as List).map((e) => RateSetupRow.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<RateSetupRow> upsert({
    required int productId,
    double? discountPercentage,
    required DateTime startDate,
    DateTime? endDate,
    required bool active,
  }) async {
    try {
      final response = await ApiClient.instance.dio.put('/api/rate-setup/$productId', data: {
        'discountPercentage': discountPercentage,
        'startDate': startDate.toIso8601String(),
        'endDate': endDate?.toIso8601String(),
        'active': active,
      });
      return RateSetupRow.fromJson(response.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw RateSetupServiceException(_messageFrom(e, 'Could not save the rate setup.'));
    }
  }

  String _messageFrom(DioException e, String fallback) {
    final data = e.response?.data;
    if (data is Map && data['message'] is String) return data['message'] as String;
    return fallback;
  }
}
