class RateSetup {
  final int rateSetupId;
  final int productId;
  final String productName;
  final double mrp;
  final double rate;
  final double? discountPercentage;
  final DateTime startDate;
  final DateTime? endDate;

  RateSetup({
    required this.rateSetupId,
    required this.productId,
    required this.productName,
    required this.mrp,
    required this.rate,
    required this.discountPercentage,
    required this.startDate,
    required this.endDate,
  });

  factory RateSetup.fromJson(Map<String, dynamic> json) => RateSetup(
        rateSetupId: json['rateSetupId'] as int,
        productId: json['productId'] as int,
        productName: json['productName'] as String? ?? '',
        mrp: (json['mrp'] as num).toDouble(),
        rate: (json['rate'] as num).toDouble(),
        discountPercentage: json['discountPercentage'] == null ? null : (json['discountPercentage'] as num).toDouble(),
        startDate: DateTime.parse(json['startDate'] as String),
        endDate: json['endDate'] == null ? null : DateTime.parse(json['endDate'] as String),
      );
}
