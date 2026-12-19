/// One row in the general Rate Setup grid — every product gets a row,
/// whether or not it has a saved rate setup yet (see RateSetupService.searchAll).
class RateSetupRow {
  final int productId;
  final String productName;
  final double mrp;
  final double? discountPercentage;
  final double rate;
  final DateTime startDate;
  final DateTime? endDate;
  final bool active;

  RateSetupRow({
    required this.productId,
    required this.productName,
    required this.mrp,
    required this.discountPercentage,
    required this.rate,
    required this.startDate,
    required this.endDate,
    required this.active,
  });

  factory RateSetupRow.fromJson(Map<String, dynamic> json) => RateSetupRow(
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
