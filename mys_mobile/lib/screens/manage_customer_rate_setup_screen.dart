import 'dart:async';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/customer.dart';
import '../models/customer_rate_setup.dart';
import '../services/customer_rate_setup_service.dart';
import '../services/customer_service.dart';
import 'customer_rate_setup_form_screen.dart';
import 'widgets/search_picker_sheet.dart';

/// Pick a customer, then manage that customer's Rate Setup overrides —
/// same shape as RateSetupFormScreen's list but scoped to one customer at a
/// time, since overrides only make sense in that context.
class ManageCustomerRateSetupScreen extends StatefulWidget {
  const ManageCustomerRateSetupScreen({super.key});

  @override
  State<ManageCustomerRateSetupScreen> createState() => _ManageCustomerRateSetupScreenState();
}

class _ManageCustomerRateSetupScreenState extends State<ManageCustomerRateSetupScreen> {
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
    final customer = await showSearchPicker<Customer>(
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
    final result = await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => CustomerRateSetupFormScreen(customer: customer)),
    );
    if (result != null) _runSearch(_searchController.text);
  }

  Future<void> _edit(CustomerRateSetup rateSetup) async {
    final customer = _selectedCustomer;
    if (customer == null) return;
    final result = await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => CustomerRateSetupFormScreen(customer: customer, editing: rateSetup)),
    );
    if (result != null) _runSearch(_searchController.text);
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
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  String _dateRange(CustomerRateSetup r) {
    final end = r.endDate == null ? 'ongoing' : _dateFormat.format(r.endDate!);
    return '${_dateFormat.format(r.startDate)} to $end';
  }

  @override
  Widget build(BuildContext context) {
    final customer = _selectedCustomer;
    return Scaffold(
      appBar: AppBar(title: const Text('Customer Rate Setup')),
      floatingActionButton: customer == null
          ? null
          : FloatingActionButton(
              onPressed: _addNew,
              child: const Icon(Icons.add),
            ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: InkWell(
              onTap: _pickCustomer,
              child: InputDecorator(
                decoration: const InputDecoration(border: OutlineInputBorder(), labelText: 'Customer'),
                child: Text(customer == null ? 'Tap to select a customer' : '${customer.customerName}  (${customer.mobileNo})'),
              ),
            ),
          ),
          if (customer != null) ...[
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: TextField(
                controller: _searchController,
                decoration: const InputDecoration(
                  labelText: 'Search product',
                  prefixIcon: Icon(Icons.search),
                  border: OutlineInputBorder(),
                ),
                onChanged: _onChanged,
              ),
            ),
            const SizedBox(height: 8),
          ],
          if (_loading) const LinearProgressIndicator(),
          Expanded(
            child: customer == null
                ? const Center(child: Text('Select a customer to manage their rates.'))
                : _results.isEmpty && !_loading
                    ? const Center(child: Text('No rate setups found for this customer.'))
                    : ListView.builder(
                        itemCount: _results.length,
                        itemBuilder: (context, index) {
                          final rateSetup = _results[index];
                          return ListTile(
                            title: Text(rateSetup.productName),
                            subtitle: Text('Rate: ${rateSetup.rate.toStringAsFixed(2)}  •  ${_dateRange(rateSetup)}'),
                            onTap: () => _edit(rateSetup),
                            trailing: IconButton(
                              icon: const Icon(Icons.delete_outline, color: Colors.red),
                              onPressed: () => _delete(rateSetup),
                            ),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }
}
