import 'package:flutter/material.dart';
import '../../models/sales_order_line.dart';

/// Read/edit grid for the sales-order line items. State (the list itself)
/// lives in the parent screen so the running total can be computed alongside
/// it — this widget just renders rows and reports qty/delete changes back
/// up. MRP and Rate are both resolved from Rate Setup (see
/// ProductService.SearchAsync) and shown read-only — reps no longer type
/// them, and there's no manual per-line Discount control anymore either;
/// any discounting now happens entirely through Rate Setup. TotalAmount
/// shown is tax-inclusive (rate x qty, plus CGST + SGST).
class LineItemsGrid extends StatefulWidget {
  final List<SalesOrderLine> lines;
  final void Function(int index, double newQty) onQtyChanged;
  final void Function(int index) onDelete;

  const LineItemsGrid({
    super.key,
    required this.lines,
    required this.onQtyChanged,
    required this.onDelete,
  });

  @override
  State<LineItemsGrid> createState() => _LineItemsGridState();
}

class _LineItemsGridState extends State<LineItemsGrid> {
  String _formatMoney(double value) => value.toStringAsFixed(2);

  @override
  Widget build(BuildContext context) {
    if (widget.lines.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 24),
        child: Center(child: Text('No products added yet.')),
      );
    }

    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: widget.lines.length,
      separatorBuilder: (context, index) => const Divider(height: 1),
      itemBuilder: (context, index) {
        final line = widget.lines[index];
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(line.product.productName, style: const TextStyle(fontWeight: FontWeight.w600)),
                  ),
                  IconButton(
                    icon: const Icon(Icons.delete_outline, color: Colors.red),
                    onPressed: () => widget.onDelete(index),
                  ),
                ],
              ),
              Row(
                children: [
                  SizedBox(
                    width: 80,
                    child: InputDecorator(
                      decoration: const InputDecoration(isDense: true, labelText: 'MRP'),
                      child: Text(_formatMoney(line.mrp)),
                    ),
                  ),
                  const SizedBox(width: 12),
                  SizedBox(
                    width: 90,
                    child: InputDecorator(
                      decoration: const InputDecoration(isDense: true, labelText: 'Rate'),
                      child: Text(_formatMoney(line.rate)),
                    ),
                  ),
                  const SizedBox(width: 12),
                  SizedBox(
                    width: 70,
                    child: TextFormField(
                      key: ValueKey('qty-${line.product.productId}-$index'),
                      initialValue: line.qty == line.qty.roundToDouble() ? line.qty.toInt().toString() : line.qty.toString(),
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(isDense: true, labelText: 'Qty'),
                      onChanged: (value) {
                        final parsed = double.tryParse(value);
                        if (parsed != null && parsed > 0) widget.onQtyChanged(index, parsed);
                      },
                    ),
                  ),
                  const Spacer(),
                  Text(
                    line.totalAmount.toStringAsFixed(2),
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}
