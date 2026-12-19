import 'package:dio/dio.dart';
import '../core/api_client.dart';
import '../models/customer_rate_setup.dart';

class CustomerRateSetupServiceException implements Exception {
  final String message;
  CustomerRateSetupServiceException(this.message);
}

class CustomerRateSetupService {
  Future<List<CustomerRateSetupRow>> searchAll(int customerId, String query) async {
    final response = await ApiClient.instance.dio
        .get('/api/customer-rate-setup', queryParameters: {'customerId': customerId, 'search': query});
    return (response.data as List).map((e) => CustomerRateSetupRow.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<CustomerRateSetupRow> upsert({
    required int customerId,
    required int productId,
    double? discountPercentage,
    required DateTime startDate,
    DateTime? endDate,
    required bool active,
  }) async {
    try {
      final response = await ApiClient.instance.dio.put('/api/customer-rate-setup/$customerId/$productId', data: {
        'discountPercentage': discountPercentage,
        'startDate': startDate.toIso8601String(),
        'endDate': endDate?.toIso8601String(),
        'active': active,
      });
      return CustomerRateSetupRow.fromJson(response.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw CustomerRateSetupServiceException(_messageFrom(e, 'Could not save the customer rate setup.'));
    }
  }

  String _messageFrom(DioException e, String fallback) {
    final data = e.response?.data;
    if (data is Map && data['message'] is String) return data['message'] as String;
    return fallback;
  }
}
