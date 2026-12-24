import 'dart:async';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../core/app_theme.dart';
import '../../models/rate_setup.dart';
import '../../services/rate_setup_service.dart';
import '../web_toast.dart';

/// Web-only general Rate Setup screen — every product listed as an
/// editable table row (Discount % -> Rate, Start/End date, Active), rather
/// than a separate add/edit dialog. Per-row edit state (controllers/dates)
/// lives here in the parent State, same pattern as LineItemsGrid.
class RateSetupWebScreen extends StatefulWidget {
  const RateSetupWebScreen({super.key});

  @override
  State<RateSetupWebScreen> createState() => _RateSetupWebScreenState();
}

class _RateSetupWebScreenState extends State<RateSetupWebScreen> {
  final _rateSetupService = RateSetupService();
  final _searchController = TextEditingController();
  Timer? _debounce;
  static final _dateFormat = DateFormat('dd-MMM-yyyy');

  List<RateSetupRow> _rows = [];
  bool _loading = false;

  final Map<int, TextEditingController> _discountControllers = {};
  final Map<int, TextEditingController> _rateControllers = {};
  final Map<int, DateTime> _startDates = {};
  final Map<int, DateTime?> _endDates = {};
  final Map<int, bool> _actives = {};
  final Set<int> _saving = {};

  @override
  void initState() {
    super.initState();
    _runSearch('');
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    for (final controller in _discountControllers.values) {
      controller.dispose();
    }
    for (final controller in _rateControllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  void _onChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () => _runSearch(value));
  }

  void _resetEditStateFor(List<RateSetupRow> rows) {
    for (final controller in _discountControllers.values) {
      controller.dispose();
    }
    for (final controller in _rateControllers.values) {
      controller.dispose();
    }
    _discountControllers.clear();
    _rateControllers.clear();
    _startDates.clear();
    _endDates.clear();
    _actives.clear();
    for (final row in rows) {
      _discountControllers[row.productId] = TextEditingController(text: row.discountPercentage?.toString());
      _rateControllers[row.productId] = TextEditingController(text: row.rate.toStringAsFixed(2));
      _startDates[row.productId] = row.startDate;
      _endDates[row.productId] = row.endDate;
      _actives[row.productId] = row.active;
    }
  }

  /// Discount% changed — recompute Rate from MRP (never touches the
  /// discount text itself, so no feedback loop with [_onRateChanged]).
  void _onDiscountChanged(RateSetupRow row) {
    final discount = double.tryParse(_discountControllers[row.productId]?.text.trim() ?? '');
    final rate = discount == null ? row.mrp : row.mrp * (1 - discount / 100);
    _rateControllers[row.productId]?.text = rate.toStringAsFixed(2);
    setState(() {});
  }

  /// Rate changed — reverse-compute the Discount% that produces it from MRP.
  void _onRateChanged(RateSetupRow row) {
    if (row.mrp == 0) return;
    final rate = double.tryParse(_rateControllers[row.productId]?.text.trim() ?? '');
    if (rate == null) return;
    final discount = (1 - rate / row.mrp) * 100;
    _discountControllers[row.productId]?.text = discount.toStringAsFixed(2);
    setState(() {});
  }

  Future<void> _runSearch(String query) async {
    setState(() => _loading = true);
    try {
      final rows = await _rateSetupService.searchAll(query);
      if (!mounted) return;
      setState(() {
        _rows = rows;
        _resetEditStateFor(rows);
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  Future<void> _pickStartDate(int productId) async {
    final current = _startDates[productId] ?? DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: current,
      firstDate: DateTime(current.year - 5),
      lastDate: DateTime(current.year + 5),
    );
    if (picked != null) setState(() => _startDates[productId] = picked);
  }

  Future<void> _pickEndDate(int productId) async {
    final current = _endDates[productId] ?? _startDates[productId] ?? DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: current,
      firstDate: DateTime(current.year - 5),
      lastDate: DateTime(current.year + 5),
    );
    if (picked != null) setState(() => _endDates[productId] = picked);
  }

  Future<void> _save(int productId) async {
    setState(() => _saving.add(productId));
    try {
      await _rateSetupService.upsert(
        productId: productId,
        discountPercentage: double.tryParse(_discountControllers[productId]?.text.trim() ?? ''),
        startDate: _startDates[productId] ?? DateTime.now(),
        endDate: _endDates[productId],
        active: _actives[productId] ?? false,
      );
      if (!mounted) return;
      showWebMessage(context, 'Rate setup saved.');
    } on RateSetupServiceException catch (e) {
      if (!mounted) return;
      showWebMessage(context, e.message);
    } finally {
      if (mounted) setState(() => _saving.remove(productId));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      color: MysColors.bgLight,
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 320,
            child: TextField(
              controller: _searchController,
              decoration: const InputDecoration(
                hintText: 'Search product',
                prefixIcon: Icon(Icons.search),
                filled: true,
                fillColor: Colors.white,
              ),
              onChanged: _onChanged,
            ),
          ),
          const SizedBox(height: 16),
          if (_loading) const LinearProgressIndicator(),
          const SizedBox(height: 8),
          Expanded(
            child: Card(
              clipBehavior: Clip.antiAlias,
              margin: EdgeInsets.zero,
              child: _rows.isEmpty && !_loading
                  ? const Center(child: Text('No products found.'))
                  : SingleChildScrollView(
                      child: DataTable(
                        headingRowColor: WidgetStateProperty.all(MysColors.bgLight),
                        columns: const [
                          DataColumn(label: Text('Product')),
                          DataColumn(label: Text('MRP'), numeric: true),
                          DataColumn(label: Text('Discount %'), numeric: true),
                          DataColumn(label: Text('Rate'), numeric: true),
                          DataColumn(label: Text('Start')),
                          DataColumn(label: Text('End')),
                          DataColumn(label: Text('Active')),
                          DataColumn(label: Text('')),
                        ],
                        rows: [
                          for (final row in _rows)
                            DataRow(
                              cells: [
                                DataCell(Text(row.productName)),
                                DataCell(Text(row.mrp.toStringAsFixed(2))),
                                DataCell(SizedBox(
                                  width: 90,
                                  child: TextField(
                                    controller: _discountControllers[row.productId],
                                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                    decoration: const InputDecoration(isDense: true),
                                    onChanged: (_) => _onDiscountChanged(row),
                                  ),
                                )),
                                DataCell(SizedBox(
                                  width: 90,
                                  child: TextField(
                                    controller: _rateControllers[row.productId],
                                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                    decoration: const InputDecoration(isDense: true),
                                    onChanged: (_) => _onRateChanged(row),
                                  ),
                                )),
                                DataCell(InkWell(
                                  onTap: () => _pickStartDate(row.productId),
                                  child: Text(_dateFormat.format(_startDates[row.productId] ?? row.startDate)),
                                )),
                                DataCell(InkWell(
                                  onTap: () => _pickEndDate(row.productId),
                                  child: Text(_endDates[row.productId] == null ? 'Ongoing' : _dateFormat.format(_endDates[row.productId]!)),
                                )),
                                DataCell(Checkbox(
                                  value: _actives[row.productId] ?? false,
                                  onChanged: (v) => setState(() => _actives[row.productId] = v ?? false),
                                )),
                                DataCell(_saving.contains(row.productId)
                                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                                    : IconButton(
                                        icon: const Icon(Icons.save_outlined, size: 20),
                                        tooltip: 'Save',
                                        onPressed: () => _save(row.productId),
                                      )),
                              ],
                            ),
                        ],
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
