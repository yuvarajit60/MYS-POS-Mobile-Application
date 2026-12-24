import 'dart:async';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../core/app_theme.dart';
import '../../models/customer.dart';
import '../../models/customer_rate_setup.dart';
import '../../services/customer_rate_setup_service.dart';
import '../../services/customer_service.dart';
import '../widgets/web_search_picker.dart';
import '../web_toast.dart';

/// Web-only Customer Rate Setup screen — pick a customer, then every
/// product is listed as an editable table row scoped to that customer's
/// overrides, same shape/edit-state pattern as RateSetupWebScreen.
class CustomerRateSetupWebScreen extends StatefulWidget {
  const CustomerRateSetupWebScreen({super.key});

  @override
  State<CustomerRateSetupWebScreen> createState() => _CustomerRateSetupWebScreenState();
}

class _CustomerRateSetupWebScreenState extends State<CustomerRateSetupWebScreen> {
  final _customerService = CustomerService();
  final _customerRateSetupService = CustomerRateSetupService();
  final _searchController = TextEditingController();
  Timer? _debounce;
  static final _dateFormat = DateFormat('dd-MMM-yyyy');

  Customer? _selectedCustomer;
  List<CustomerRateSetupRow> _rows = [];
  bool _loading = false;

  final Map<int, TextEditingController> _discountControllers = {};
  final Map<int, TextEditingController> _rateControllers = {};
  final Map<int, DateTime> _startDates = {};
  final Map<int, DateTime?> _endDates = {};
  final Map<int, bool> _actives = {};
  final Set<int> _saving = {};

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

  Future<void> _pickCustomer() async {
    final customer = await showWebSearchPicker<Customer>(
      context: context,
      title: 'Search customer name or mobile number',
      search: _customerService.search,
      itemLabel: (c) => c.customerName,
      itemSubtitle: (c) => c.mobileNo,
    );
    if (customer == null) return;
    setState(() => _selectedCustomer = customer);
    _runSearch('');
  }

  void _onChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () => _runSearch(value));
  }

  void _resetEditStateFor(List<CustomerRateSetupRow> rows) {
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
  void _onDiscountChanged(CustomerRateSetupRow row) {
    final discount = double.tryParse(_discountControllers[row.productId]?.text.trim() ?? '');
    final rate = discount == null ? row.mrp : row.mrp * (1 - discount / 100);
    _rateControllers[row.productId]?.text = rate.toStringAsFixed(2);
    setState(() {});
  }

  /// Rate changed — reverse-compute the Discount% that produces it from MRP.
  void _onRateChanged(CustomerRateSetupRow row) {
    if (row.mrp == 0) return;
    final rate = double.tryParse(_rateControllers[row.productId]?.text.trim() ?? '');
    if (rate == null) return;
    final discount = (1 - rate / row.mrp) * 100;
    _discountControllers[row.productId]?.text = discount.toStringAsFixed(4);
    setState(() {});
  }

  Future<void> _runSearch(String query) async {
    final customer = _selectedCustomer;
    if (customer == null) return;
    setState(() => _loading = true);
    try {
      final rows = await _customerRateSetupService.searchAll(customer.customerId, query);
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
    final customer = _selectedCustomer;
    if (customer == null) return;
    setState(() => _saving.add(productId));
    try {
      await _customerRateSetupService.upsert(
        customerId: customer.customerId,
        productId: productId,
        discountPercentage: double.tryParse(_discountControllers[productId]?.text.trim() ?? ''),
        startDate: _startDates[productId] ?? DateTime.now(),
        endDate: _endDates[productId],
        active: _actives[productId] ?? false,
      );
      if (!mounted) return;
      showWebMessage(context, 'Rate setup saved.');
    } on CustomerRateSetupServiceException catch (e) {
      if (!mounted) return;
      showWebMessage(context, e.message);
    } finally {
      if (mounted) setState(() => _saving.remove(productId));
    }
  }

  @override
  Widget build(BuildContext context) {
    final customer = _selectedCustomer;
    return Container(
      color: MysColors.bgLight,
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              SizedBox(
                width: 320,
                child: InkWell(
                  onTap: _pickCustomer,
                  child: InputDecorator(
                    decoration: const InputDecoration(labelText: 'Customer', filled: true, fillColor: Colors.white),
                    child: Text(customer == null ? 'Click to select a customer' : '${customer.customerName}  (${customer.mobileNo})'),
                  ),
                ),
              ),
              const SizedBox(width: 16),
              if (customer != null)
                SizedBox(
                  width: 280,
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
            ],
          ),
          const SizedBox(height: 16),
          if (_loading) const LinearProgressIndicator(),
          const SizedBox(height: 8),
          Expanded(
            child: Card(
              clipBehavior: Clip.antiAlias,
              margin: EdgeInsets.zero,
              child: customer == null
                  ? const Center(child: Text('Select a customer to manage their rates.'))
                  : _rows.isEmpty && !_loading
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
                                      child: Text(
                                          _endDates[row.productId] == null ? 'Ongoing' : _dateFormat.format(_endDates[row.productId]!)),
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
