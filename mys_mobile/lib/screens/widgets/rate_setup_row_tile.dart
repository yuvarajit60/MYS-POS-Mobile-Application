import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

/// One editable row in a Rate Setup grid (general or customer-specific —
/// both use this same tile, just pointed at a different upsert callback).
/// Edits (Discount%/Rate/Start/End/Active) are local until the Save button
/// is tapped, which calls [onSave] with the current Discount% (the only
/// thing the backend ever persists — see RateSetupService.UpsertAsync,
/// which always derives RATE from MRP/DiscountPercentage server-side).
/// Discount% and Rate are two-way bound: editing one recomputes the other
/// from [mrp] (Rate = MRP x (1 - discount/100), discount = (1 - Rate/MRP) x
/// 100), so whichever the admin typed last is what actually gets saved. A
/// blank Discount% means no discount — Rate falls back to MRP, matching how
/// Sales Order/Trip Entry resolve it when no rate setup row exists at all.
class RateSetupRowTile extends StatefulWidget {
  final String productName;
  final double mrp;
  final double? initialDiscountPercentage;
  final DateTime initialStartDate;
  final DateTime? initialEndDate;
  final bool initialActive;
  final Future<void> Function(double? discountPercentage, DateTime startDate, DateTime? endDate, bool active) onSave;

  const RateSetupRowTile({
    super.key,
    required this.productName,
    required this.mrp,
    required this.initialDiscountPercentage,
    required this.initialStartDate,
    required this.initialEndDate,
    required this.initialActive,
    required this.onSave,
  });

  @override
  State<RateSetupRowTile> createState() => _RateSetupRowTileState();
}

class _RateSetupRowTileState extends State<RateSetupRowTile> {
  late final _discountController = TextEditingController(text: widget.initialDiscountPercentage?.toString());
  late final _rateController = TextEditingController(text: _initialRate.toStringAsFixed(2));
  static final _dateFormat = DateFormat('dd-MMM-yyyy');

  late DateTime _startDate = widget.initialStartDate;
  late DateTime? _endDate = widget.initialEndDate;
  late bool _active = widget.initialActive;
  bool _saving = false;

  double get _initialRate {
    final discount = widget.initialDiscountPercentage;
    if (discount == null) return widget.mrp;
    return widget.mrp * (1 - discount / 100);
  }

  /// Discount% changed — recompute Rate from MRP (never touches the
  /// discount text itself, so no feedback loop with [_onRateChanged]).
  void _onDiscountChanged(String _) {
    final discount = double.tryParse(_discountController.text.trim());
    final rate = discount == null ? widget.mrp : widget.mrp * (1 - discount / 100);
    _rateController.text = rate.toStringAsFixed(2);
    setState(() {});
  }

  /// Rate changed — reverse-compute the Discount% that produces it from MRP.
  void _onRateChanged(String _) {
    if (widget.mrp == 0) return;
    final rate = double.tryParse(_rateController.text.trim());
    if (rate == null) return;
    final discount = (1 - rate / widget.mrp) * 100;
    _discountController.text = discount.toStringAsFixed(4);
    setState(() {});
  }

  Future<void> _pickStartDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _startDate,
      firstDate: DateTime(_startDate.year - 5),
      lastDate: DateTime(_startDate.year + 5),
    );
    if (picked != null) setState(() => _startDate = picked);
  }

  Future<void> _pickEndDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _endDate ?? _startDate,
      firstDate: DateTime(_startDate.year - 5),
      lastDate: DateTime(_startDate.year + 5),
    );
    if (picked != null) setState(() => _endDate = picked);
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await widget.onSave(double.tryParse(_discountController.text.trim()), _startDate, _endDate, _active);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  void dispose() {
    _discountController.dispose();
    _rateController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(widget.productName, style: const TextStyle(fontWeight: FontWeight.w600)),
                ),
                Text('MRP: ${widget.mrp.toStringAsFixed(2)}', style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _discountController,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(isDense: true, labelText: 'Discount %'),
                    onChanged: _onDiscountChanged,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: _rateController,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(isDense: true, labelText: 'Rate'),
                    onChanged: _onRateChanged,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: InkWell(
                    onTap: _pickStartDate,
                    child: InputDecorator(
                      decoration: const InputDecoration(isDense: true, labelText: 'Start Date'),
                      child: Text(_dateFormat.format(_startDate), style: const TextStyle(fontSize: 13)),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: InkWell(
                    onTap: _pickEndDate,
                    child: InputDecorator(
                      decoration: InputDecoration(
                        isDense: true,
                        labelText: 'End Date',
                        suffixIcon: _endDate == null
                            ? null
                            : IconButton(
                                icon: const Icon(Icons.clear, size: 16),
                                onPressed: () => setState(() => _endDate = null),
                              ),
                      ),
                      child: Text(_endDate == null ? 'Ongoing' : _dateFormat.format(_endDate!), style: const TextStyle(fontSize: 13)),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                Checkbox(value: _active, onChanged: (v) => setState(() => _active = v ?? false)),
                const Text('Active'),
                const Spacer(),
                FilledButton(
                  onPressed: _saving ? null : _save,
                  style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10)),
                  child: _saving
                      ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : const Text('Save'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
