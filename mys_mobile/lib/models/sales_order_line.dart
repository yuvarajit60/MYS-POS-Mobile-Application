import 'product.dart';

/// A row in the sales-order line-items grid. MRP and Rate are both resolved
/// from Rate Setup (customer override, else general setup, else
/// PRODUCT.MRP — see ProductService.SearchAsync) and shown read-only in the
/// UI; [updateFromMrp]/[updateFromRate] still exist only so the screen can
/// re-resolve a line's price when the selected customer changes after the
/// line was added. MRP is tax-inclusive, Rate is tax-exclusive
/// (MRP / (1 + GST%)) — updating either recomputes the other from the
/// product's own GST%. Both default from [Product.rate].
///
/// [discountEnabled]/[discountAmount] are vestigial — the manual per-line
/// Discount control was removed once Rate Setup could carry its own
/// discount, but the fields stay on the model (always false/0 going
/// forward) since the save DTO/backend still accept them unchanged.
///
/// TotalAmount is tax-inclusive (taxable value x qty, plus CGST/SGST on
/// that amount) and comes back out to MRP x qty.
class SalesOrderLine {
  final Product product;
  double qty;
  double mrp;
  double rate;
  bool discountEnabled;
  double discountAmount;

  SalesOrderLine({required this.product, this.qty = 1})
      : mrp = product.rate,
        rate = _taxExclusiveRate(product.rate, _gstPercent(product)),
        discountEnabled = false,
        discountAmount = 0;

  double get _gstPercentValue => _gstPercent(product);

  /// Rep edited MRP (tax-inclusive) — back out the new tax-exclusive Rate.
  void updateFromMrp(double newMrp) {
    mrp = newMrp;
    rate = _taxExclusiveRate(newMrp, _gstPercentValue);
  }

  /// Rep edited Rate (tax-exclusive) — gross it back up to the new MRP.
  void updateFromRate(double newRate) {
    rate = newRate;
    mrp = newRate * (1 + _gstPercentValue / 100);
  }

  void setDiscountEnabled(bool enabled) {
    discountEnabled = enabled;
    if (!enabled) discountAmount = 0;
  }

  void updateFromDiscount(double newDiscount) {
    discountAmount = newDiscount < 0 ? 0 : newDiscount;
  }

  static double _gstPercent(Product product) => product.salesCgstPercentage + product.salesSgstPercentage;

  static double _taxExclusiveRate(double mrp, double gstPercent) => mrp / (1 + gstPercent / 100);

  double get grossAmount => rate * qty;

  double get taxableValue {
    if (!discountEnabled) return grossAmount;
    final net = grossAmount - discountAmount;
    return net < 0 ? 0 : net;
  }

  double get cgstAmount => taxableValue * product.salesCgstPercentage / 100;

  double get sgstAmount => taxableValue * product.salesSgstPercentage / 100;

  double get totalAmount => taxableValue + cgstAmount + sgstAmount;
}
