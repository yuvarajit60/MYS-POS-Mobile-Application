import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/customer.dart';
import '../models/customer_rate_setup.dart';
import '../models/product.dart';
import '../services/customer_rate_setup_service.dart';
import '../services/product_service.dart';
import 'widgets/search_picker_sheet.dart';

/// Add-or-edit form for one customer's Rate Setup override. [customer] is
/// fixed by the parent screen (you're already managing that customer's
/// overrides) — only Product/Rate/Discount%/dates are picked here, same
/// Discount-as-convenience behavior as RateSetupFormScreen.
class CustomerRateSetupFormScreen extends StatefulWidget {
  final Customer customer;
  final CustomerRateSetup? editing;
  const CustomerRateSetupFormScreen({super.key, required this.customer, this.editing});

  @override
  State<CustomerRateSetupFormScreen> createState() => _CustomerRateSetupFormScreenState();
}

class _CustomerRateSetupFormScreenState extends State<CustomerRateSetupFormScreen> {
  final _customerRateSetupService = CustomerRateSetupService();
  final _productService = ProductService();
  late final _rateController = TextEditingController(text: widget.editing?.rate.toStringAsFixed(2));
  late final _discountController = TextEditingController(text: widget.editing?.discountPercentage?.toString());
  static final _dateFormat = DateFormat('dd-MMM-yyyy');

  Product? _selectedProduct;
  DateTime _startDate = DateTime.now();
  DateTime? _endDate;
  bool _saving = false;
  bool _deleting = false;

  bool get _isEditing => widget.editing != null;

  @override
  void initState() {
    super.initState();
    final editing = widget.editing;
    if (editing != null) {
      _selectedProduct = Product(
        productId: editing.productId,
        productName: editing.productName,
        mrp: editing.mrp,
        rate: editing.mrp,
        salesCgstPercentage: 0,
        salesSgstPercentage: 0,
      );
      _startDate = editing.startDate;
      _endDate = editing.endDate;
    }
  }

  Future<void> _pickProduct() async {
    final product = await showSearchPicker<Product>(
      context: context,
      title: 'Search product',
      search: _productService.search,
      itemLabel: (p) => p.productName,
      itemSubtitle: (p) => 'MRP: ${p.mrp.toStringAsFixed(2)}',
    );
    if (product == null) return;
    setState(() {
      _selectedProduct = product;
      _recomputeRateFromDiscount();
    });
  }

  void _recomputeRateFromDiscount() {
    final product = _selectedProduct;
    final discount = double.tryParse(_discountController.text.trim());
    if (product == null || discount == null) return;
    final computed = product.mrp * (1 - discount / 100);
    _rateController.text = computed.toStringAsFixed(2);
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
    final product = _selectedProduct;
    if (product == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Select a product.')));
      return;
    }
    final rate = double.tryParse(_rateController.text.trim());
    if (rate == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Enter a valid rate.')));
      return;
    }
    final discount = _discountController.text.trim().isEmpty ? null : double.tryParse(_discountController.text.trim());

    setState(() => _saving = true);
    try {
      final rateSetup = _isEditing
          ? await _customerRateSetupService.update(
              customerRateSetupId: widget.editing!.customerRateSetupId,
              customer: widget.customer,
              product: product,
              rate: rate,
              discountPercentage: discount,
              startDate: _startDate,
              endDate: _endDate,
            )
          : await _customerRateSetupService.create(
              customer: widget.customer,
              product: product,
              rate: rate,
              discountPercentage: discount,
              startDate: _startDate,
              endDate: _endDate,
            );
      if (!mounted) return;
      Navigator.of(context).pop<CustomerRateSetup>(rateSetup);
    } on CustomerRateSetupServiceException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _confirmDelete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete rate setup?'),
        content: const Text('Delete this customer rate setup entry? This cannot be undone.'),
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

    setState(() => _deleting = true);
    try {
      await _customerRateSetupService.delete(widget.editing!.customerRateSetupId);
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on CustomerRateSetupServiceException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => _deleting = false);
    }
  }

  @override
  void dispose() {
    _rateController.dispose();
    _discountController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final busy = _saving || _deleting;
    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? 'Edit Customer Rate' : 'Add Customer Rate'),
        actions: [
          if (_isEditing)
            IconButton(
              icon: const Icon(Icons.delete_outline, color: Colors.red),
              tooltip: 'Delete',
              onPressed: busy ? null : _confirmDelete,
            ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            InputDecorator(
              decoration: const InputDecoration(border: OutlineInputBorder(), labelText: 'Customer'),
              child: Text('${widget.customer.customerName}  (${widget.customer.mobileNo})'),
            ),
            const SizedBox(height: 16),
            InkWell(
              onTap: _pickProduct,
              child: InputDecorator(
                decoration: const InputDecoration(border: OutlineInputBorder(), labelText: 'Product'),
                child: Text(_selectedProduct == null
                    ? 'Tap to select a product'
                    : '${_selectedProduct!.productName}  (MRP: ${_selectedProduct!.mrp.toStringAsFixed(2)})'),
              ),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _discountController,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(
                labelText: 'Discount % (optional)',
                helperText: 'Auto-fills Rate from the product\'s MRP — Rate can still be edited after',
                border: OutlineInputBorder(),
              ),
              onChanged: (_) => _recomputeRateFromDiscount(),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _rateController,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'Rate', border: OutlineInputBorder()),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: InkWell(
                    onTap: _pickStartDate,
                    child: InputDecorator(
                      decoration: const InputDecoration(border: OutlineInputBorder(), labelText: 'Start Date'),
                      child: Text(_dateFormat.format(_startDate)),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: InkWell(
                    onTap: _pickEndDate,
                    child: InputDecorator(
                      decoration: InputDecoration(
                        border: const OutlineInputBorder(),
                        labelText: 'End Date',
                        suffixIcon: _endDate == null
                            ? null
                            : IconButton(icon: const Icon(Icons.clear), onPressed: () => setState(() => _endDate = null)),
                      ),
                      child: Text(_endDate == null ? 'Ongoing' : _dateFormat.format(_endDate!)),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: busy ? null : _save,
              style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 16)),
              child: _saving ? const CircularProgressIndicator() : const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }
}
