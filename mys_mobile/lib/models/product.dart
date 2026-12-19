/// [rate] is the resolved effective selling price (Rate Setup customer
/// override, else general Rate Setup, else [mrp] as a fallback — see
/// ProductService.SearchAsync server-side). [mrp] is always the product's
/// raw list price, shown read-only for reference.
class Product {
  final int productId;
  final String productName;
  final double mrp;
  final double rate;
  final double salesCgstPercentage;
  final double salesSgstPercentage;
  final bool isMachine;

  Product({
    required this.productId,
    required this.productName,
    required this.mrp,
    required this.rate,
    required this.salesCgstPercentage,
    required this.salesSgstPercentage,
    required this.isMachine,
  });

  factory Product.fromJson(Map<String, dynamic> json) => Product(
        productId: json['productId'] as int,
        productName: json['productName'] as String,
        mrp: (json['mrp'] as num).toDouble(),
        rate: (json['rate'] as num).toDouble(),
        salesCgstPercentage: (json['salesCgstPercentage'] as num).toDouble(),
        salesSgstPercentage: (json['salesSgstPercentage'] as num).toDouble(),
        isMachine: json['isMachine'] as bool,
      );
}
