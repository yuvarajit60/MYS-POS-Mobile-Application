import 'dart:async';
import 'package:flutter/material.dart';
import '../models/customer.dart';
import '../models/customer_rate_setup.dart';
import '../services/customer_rate_setup_service.dart';
import '../services/customer_service.dart';
import 'widgets/rate_setup_row_tile.dart';
import 'widgets/search_picker_sheet.dart';

/// Pick a customer, then every product is listed with its own editable row
/// (Discount % -> Rate, Start/End date, Active) scoped to that customer's
/// overrides — same grid shape as the general Rate Setup screen.
class ManageCustomerRateSetupScreen extends StatefulWidget {
  const ManageCustomerRateSetupScreen({super.key});

  @override
  State<ManageCustomerRateSetupScreen> createState() => _ManageCustomerRateSetupScreenState();
}

class _ManageCustomerRateSetupScreenState extends State<ManageCustomerRateSetupScreen> {
  final _customerService = CustomerService();
  final _customerRateSetupService = CustomerRateSetupService();
  final _searchController = TextEditingController();
  Timer? _debounce;

  Customer? _selectedCustomer;
  List<CustomerRateSetupRow> _rows = [];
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
      final rows = await _customerRateSetupService.searchAll(customer.customerId, query);
      if (!mounted) return;
      setState(() {
        _rows = rows;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  Future<void> _save(int productId, double? discountPercentage, DateTime startDate, DateTime? endDate, bool active) async {
    final customer = _selectedCustomer;
    if (customer == null) return;
    try {
      await _customerRateSetupService.upsert(
        customerId: customer.customerId,
        productId: productId,
        discountPercentage: discountPercentage,
        startDate: startDate,
        endDate: endDate,
        active: active,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Rate setup saved.')));
    } on CustomerRateSetupServiceException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final customer = _selectedCustomer;
    return Scaffold(
      appBar: AppBar(title: const Text('Customer Rate Setup')),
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
          if (customer != null)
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
          if (_loading) const LinearProgressIndicator(),
          Expanded(
            child: customer == null
                ? const Center(child: Text('Select a customer to manage their rates.'))
                : _rows.isEmpty && !_loading
                    ? const Center(child: Text('No products found.'))
                    : ListView.builder(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        itemCount: _rows.length,
                        itemBuilder: (context, index) {
                          final row = _rows[index];
                          return RateSetupRowTile(
                            key: ValueKey(row.productId),
                            productName: row.productName,
                            mrp: row.mrp,
                            initialDiscountPercentage: row.discountPercentage,
                            initialStartDate: row.startDate,
                            initialEndDate: row.endDate,
                            initialActive: row.active,
                            onSave: (discount, start, end, active) => _save(row.productId, discount, start, end, active),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }
}
