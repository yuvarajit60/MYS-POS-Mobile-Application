import 'dart:async';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../core/app_theme.dart';
import '../../models/customer.dart';
import '../../models/customer_rate_setup.dart';
import '../../services/customer_rate_setup_service.dart';
import '../../services/customer_service.dart';
import '../widgets/customer_rate_setup_form_dialog.dart';
import '../widgets/web_search_picker.dart';
import '../web_toast.dart';

/// Web-only Customer Rate Setup screen — pick a customer, then manage that
/// customer's Rate Setup overrides, same search/table/dialog pattern as the
/// other web masters. Same CustomerRateSetupService/model as mobile.
class CustomerRateSetupWebScreen extends StatefulWidget {
  const CustomerRateSetupWebScreen({super.key});

  @override
  State<CustomerRateSetupWebScreen> createState() => _CustomerRateSetupWebScreenState();
}

class _CustomerRateSetupWebScreenState extends State<CustomerRateSetupWebScreen> {
  final _customerService = CustomerService();
  final _customerRateSetupService = CustomerRateSetupService();
  final _searchController = TextEditingController();
  static final _dateFormat = DateFormat('dd-MMM-yyyy');
  Timer? _debounce;

  Customer? _selectedCustomer;
  List<CustomerRateSetup> _results = [];
  bool _loading = false;

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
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

  Future<void> _runSearch(String query) async {
    final customer = _selectedCustomer;
    if (customer == null) return;
    setState(() => _loading = true);
    try {
      final results = await _customerRateSetupService.search(customer.customerId, query);
      if (!mounted) return;
      setState(() {
        _results = results;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  Future<void> _addNew() async {
    final customer = _selectedCustomer;
    if (customer == null) return;
    final saved = await showDialog<bool>(context: context, builder: (_) => CustomerRateSetupFormDialog(customer: customer));
    if (saved == true) _runSearch(_searchController.text);
  }

  Future<void> _edit(CustomerRateSetup rateSetup) async {
    final customer = _selectedCustomer;
    if (customer == null) return;
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => CustomerRateSetupFormDialog(customer: customer, editing: rateSetup),
    );
    if (saved == true) _runSearch(_searchController.text);
  }

  Future<void> _delete(CustomerRateSetup rateSetup) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete rate setup?'),
        content: Text('Delete the rate setup for "${rateSetup.productName}"? This cannot be undone.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Delete', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    try {
      await _customerRateSetupService.delete(rateSetup.customerRateSetupId);
      _runSearch(_searchController.text);
    } on CustomerRateSetupServiceException catch (e) {
      if (!mounted) return;
      showWebMessage(context, e.message);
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
                    decoration: const InputDecoration(
                      labelText: 'Customer',
                      filled: true,
                      fillColor: Colors.white,
                    ),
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
              const Spacer(),
              FilledButton.icon(
                onPressed: customer == null ? null : _addNew,
                icon: const Icon(Icons.add),
                label: const Text('Add Customer Rate'),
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
                  : _results.isEmpty && !_loading
                      ? const Center(child: Text('No rate setups found for this customer.'))
                      : SingleChildScrollView(
                          child: DataTable(
                            headingRowColor: WidgetStateProperty.all(MysColors.bgLight),
                            columns: const [
                              DataColumn(label: Text('Product')),
                              DataColumn(label: Text('MRP'), numeric: true),
                              DataColumn(label: Text('Rate'), numeric: true),
                              DataColumn(label: Text('Discount %'), numeric: true),
                              DataColumn(label: Text('Start')),
                              DataColumn(label: Text('End')),
                              DataColumn(label: Text('Actions')),
                            ],
                            rows: [
                              for (final rateSetup in _results)
                                DataRow(
                                  cells: [
                                    DataCell(Text(rateSetup.productName)),
                                    DataCell(Text(rateSetup.mrp.toStringAsFixed(2))),
                                    DataCell(Text(rateSetup.rate.toStringAsFixed(2))),
                                    DataCell(Text(rateSetup.discountPercentage?.toStringAsFixed(2) ?? '-')),
                                    DataCell(Text(_dateFormat.format(rateSetup.startDate))),
                                    DataCell(Text(rateSetup.endDate == null ? 'Ongoing' : _dateFormat.format(rateSetup.endDate!))),
                                    DataCell(Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        IconButton(
                                          icon: const Icon(Icons.edit_outlined, size: 20),
                                          tooltip: 'Edit',
                                          onPressed: () => _edit(rateSetup),
                                        ),
                                        IconButton(
                                          icon: const Icon(Icons.delete_outline, size: 20, color: Colors.red),
                                          tooltip: 'Delete',
                                          onPressed: () => _delete(rateSetup),
                                        ),
                                      ],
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
