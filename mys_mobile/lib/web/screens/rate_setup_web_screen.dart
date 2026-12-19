import 'dart:async';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../core/app_theme.dart';
import '../../models/rate_setup.dart';
import '../../services/rate_setup_service.dart';
import '../widgets/rate_setup_form_dialog.dart';
import '../web_toast.dart';

/// Web-only general Rate Setup screen — same search/table/dialog pattern as
/// the other web masters. Same RateSetupService/model as mobile.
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

  List<RateSetup> _results = [];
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
      final results = await _rateSetupService.search(query);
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
    final saved = await showDialog<bool>(context: context, builder: (_) => const RateSetupFormDialog());
    if (saved == true) _runSearch(_searchController.text);
  }

  Future<void> _edit(RateSetup rateSetup) async {
    final saved = await showDialog<bool>(context: context, builder: (_) => RateSetupFormDialog(editing: rateSetup));
    if (saved == true) _runSearch(_searchController.text);
  }

  Future<void> _delete(RateSetup rateSetup) async {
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
      await _rateSetupService.delete(rateSetup.rateSetupId);
      _runSearch(_searchController.text);
    } on RateSetupServiceException catch (e) {
      if (!mounted) return;
      showWebMessage(context, e.message);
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
          Row(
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
              const Spacer(),
              FilledButton.icon(
                onPressed: _addNew,
                icon: const Icon(Icons.add),
                label: const Text('Add Rate Setup'),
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
              child: _results.isEmpty && !_loading
                  ? const Center(child: Text('No rate setups found.'))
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
