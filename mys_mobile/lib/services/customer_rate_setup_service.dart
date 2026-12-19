import 'package:dio/dio.dart';
import '../core/api_client.dart';
import '../models/customer.dart';
import '../models/customer_rate_setup.dart';
import '../models/product.dart';

class CustomerRateSetupServiceException implements Exception {
  final String message;
  CustomerRateSetupServiceException(this.message);
}

class CustomerRateSetupService {
  Future<List<CustomerRateSetup>> search(int customerId, String query) async {
    final response = await ApiClient.instance.dio
        .get('/api/customer-rate-setup', queryParameters: {'customerId': customerId, 'search': query});
    return (response.data as List).map((e) => CustomerRateSetup.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<CustomerRateSetup> create({
    required Customer customer,
    required Product product,
    required double rate,
    double? discountPercentage,
    required DateTime startDate,
    DateTime? endDate,
  }) async {
    try {
      final response = await ApiClient.instance.dio.post('/api/customer-rate-setup', data: {
        'customerId': customer.customerId,
        'productId': product.productId,
        'rate': rate,
        'discountPercentage': discountPercentage,
        'startDate': startDate.toIso8601String(),
        'endDate': endDate?.toIso8601String(),
      });
      return CustomerRateSetup.fromJson(response.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw CustomerRateSetupServiceException(_messageFrom(e, 'Could not save the customer rate setup.'));
    }
  }

  Future<CustomerRateSetup> update({
    required int customerRateSetupId,
    required Customer customer,
    required Product product,
    required double rate,
    double? discountPercentage,
    required DateTime startDate,
    DateTime? endDate,
  }) async {
    try {
      final response = await ApiClient.instance.dio.put('/api/customer-rate-setup/$customerRateSetupId', data: {
        'customerId': customer.customerId,
        'productId': product.productId,
        'rate': rate,
        'discountPercentage': discountPercentage,
        'startDate': startDate.toIso8601String(),
        'endDate': endDate?.toIso8601String(),
      });
      return CustomerRateSetup.fromJson(response.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw CustomerRateSetupServiceException(_messageFrom(e, 'Could not update the customer rate setup.'));
    }
  }

  Future<void> delete(int customerRateSetupId) async {
    try {
      await ApiClient.instance.dio.delete('/api/customer-rate-setup/$customerRateSetupId');
    } on DioException catch (e) {
      throw CustomerRateSetupServiceException(_messageFrom(e, 'Could not delete the customer rate setup.'));
    }
  }

  String _messageFrom(DioException e, String fallback) {
    final data = e.response?.data;
    if (data is Map && data['message'] is String) return data['message'] as String;
    return fallback;
  }
}
