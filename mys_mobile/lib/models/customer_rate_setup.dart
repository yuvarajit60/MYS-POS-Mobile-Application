/// One row in a customer's Rate Setup override grid — every product gets a
/// row, whether or not it has a saved override yet for this customer (see
/// CustomerRateSetupService.searchAll).
class CustomerRateSetupRow {
  final int productId;
  final String productName;
  final double mrp;
  final double? discountPercentage;
  final double rate;
  final DateTime startDate;
  final DateTime? endDate;
  final bool active;

  CustomerRateSetupRow({
    required this.productId,
    required this.productName,
    required this.mrp,
    required this.discountPercentage,
    required this.rate,
    required this.startDate,
    required this.endDate,
    required this.active,
  });

  factory CustomerRateSetupRow.fromJson(Map<String, dynamic> json) => CustomerRateSetupRow(
        productId: json['productId'] as int,
        productName: json['productName'] as String? ?? '',
        mrp: (json['mrp'] as num).toDouble(),
        discountPercentage: json['discountPercentage'] == null ? null : (json['discountPercentage'] as num).toDouble(),
        rate: (json['rate'] as num).toDouble(),
        startDate: DateTime.parse(json['startDate'] as String),
        endDate: json['endDate'] == null ? null : DateTime.parse(json['endDate'] as String),
        active: json['active'] as bool,
      );
}
