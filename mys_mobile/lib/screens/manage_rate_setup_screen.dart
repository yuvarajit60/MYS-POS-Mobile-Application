import 'dart:async';
import 'package:flutter/material.dart';
import '../models/rate_setup.dart';
import '../services/rate_setup_service.dart';
import 'widgets/rate_setup_row_tile.dart';

/// General (all-customers) Rate Setup — every product is listed with its
/// own editable row (Discount % -> Rate, Start/End date, Active), rather
/// than a separate add/edit form. See RateSetupRowTile.
class ManageRateSetupScreen extends StatefulWidget {
  const ManageRateSetupScreen({super.key});

  @override
  State<ManageRateSetupScreen> createState() => _ManageRateSetupScreenState();
}

class _ManageRateSetupScreenState extends State<ManageRateSetupScreen> {
  final _rateSetupService = RateSetupService();
  final _searchController = TextEditingController();
  Timer? _debounce;

  List<RateSetupRow> _rows = [];
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _runSearch('');
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _onChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () => _runSearch(value));
  }

  Future<void> _runSearch(String query) async {
    setState(() => _loading = true);
    try {
      final rows = await _rateSetupService.searchAll(query);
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
    try {
      await _rateSetupService.upsert(
        productId: productId,
        discountPercentage: discountPercentage,
        startDate: startDate,
        endDate: endDate,
        active: active,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Rate setup saved.')));
    } on RateSetupServiceException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Rate Setup')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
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
          if (_loading) const LinearProgressIndicator(),
          Expanded(
            child: _rows.isEmpty && !_loading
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
