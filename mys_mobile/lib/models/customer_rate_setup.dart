class CustomerRateSetup {
  final int customerRateSetupId;
  final int customerId;
  final String customerName;
  final int productId;
  final String productName;
  final double mrp;
  final double rate;
  final double? discountPercentage;
  final DateTime startDate;
  final DateTime? endDate;

  CustomerRateSetup({
    required this.customerRateSetupId,
    required this.customerId,
    required this.customerName,
    required this.productId,
    required this.productName,
    required this.mrp,
    required this.rate,
    required this.discountPercentage,
    required this.startDate,
    required this.endDate,
  });

  factory CustomerRateSetup.fromJson(Map<String, dynamic> json) => CustomerRateSetup(
        customerRateSetupId: json['customerRateSetupId'] as int,
        customerId: json['customerId'] as int,
        customerName: json['customerName'] as String? ?? '',
        productId: json['productId'] as int,
        productName: json['productName'] as String? ?? '',
        mrp: (json['mrp'] as num).toDouble(),
        rate: (json['rate'] as num).toDouble(),
        discountPercentage: json['discountPercentage'] == null ? null : (json['discountPercentage'] as num).toDouble(),
        startDate: DateTime.parse(json['startDate'] as String),
        endDate: json['endDate'] == null ? null : DateTime.parse(json['endDate'] as String),
      );
}
