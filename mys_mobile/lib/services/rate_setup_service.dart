import 'package:dio/dio.dart';
import '../core/api_client.dart';
import '../models/product.dart';
import '../models/rate_setup.dart';

class RateSetupServiceException implements Exception {
  final String message;
  RateSetupServiceException(this.message);
}

class RateSetupService {
  Future<List<RateSetup>> search(String query) async {
    final response = await ApiClient.instance.dio.get('/api/rate-setup', queryParameters: {'search': query});
    return (response.data as List).map((e) => RateSetup.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<RateSetup> create({
    required Product product,
    required double rate,
    double? discountPercentage,
    required DateTime startDate,
    DateTime? endDate,
  }) async {
    try {
      final response = await ApiClient.instance.dio.post('/api/rate-setup', data: {
        'productId': product.productId,
        'rate': rate,
        'discountPercentage': discountPercentage,
        'startDate': startDate.toIso8601String(),
        'endDate': endDate?.toIso8601String(),
      });
      return RateSetup.fromJson(response.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw RateSetupServiceException(_messageFrom(e, 'Could not save the rate setup.'));
    }
  }

  Future<RateSetup> update({
    required int rateSetupId,
    required Product product,
    required double rate,
    double? discountPercentage,
    required DateTime startDate,
    DateTime? endDate,
  }) async {
    try {
      final response = await ApiClient.instance.dio.put('/api/rate-setup/$rateSetupId', data: {
        'productId': product.productId,
        'rate': rate,
        'discountPercentage': discountPercentage,
        'startDate': startDate.toIso8601String(),
        'endDate': endDate?.toIso8601String(),
      });
      return RateSetup.fromJson(response.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw RateSetupServiceException(_messageFrom(e, 'Could not update the rate setup.'));
    }
  }

  Future<void> delete(int rateSetupId) async {
    try {
      await ApiClient.instance.dio.delete('/api/rate-setup/$rateSetupId');
    } on DioException catch (e) {
      throw RateSetupServiceException(_messageFrom(e, 'Could not delete the rate setup.'));
    }
  }

  String _messageFrom(DioException e, String fallback) {
    final data = e.response?.data;
    if (data is Map && data['message'] is String) return data['message'] as String;
    return fallback;
  }
}
