import 'dart:async';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/rate_setup.dart';
import '../services/rate_setup_service.dart';
import 'rate_setup_form_screen.dart';

class ManageRateSetupScreen extends StatefulWidget {
  const ManageRateSetupScreen({super.key});

  @override
  State<ManageRateSetupScreen> createState() => _ManageRateSetupScreenState();
}

class _ManageRateSetupScreenState extends State<ManageRateSetupScreen> {
  final _rateSetupService = RateSetupService();
  final _searchController = TextEditingController();
  static final _dateFormat = DateFormat('dd-MMM-yyyy');
  Timer? _debounce;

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
    final result = await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const RateSetupFormScreen()),
    );
    if (result != null) _runSearch(_searchController.text);
  }

  Future<void> _edit(RateSetup rateSetup) async {
    final result = await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => RateSetupFormScreen(editing: rateSetup)),
    );
    if (result != null) _runSearch(_searchController.text);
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
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  String _dateRange(RateSetup r) {
    final end = r.endDate == null ? 'ongoing' : _dateFormat.format(r.endDate!);
    return '${_dateFormat.format(r.startDate)} to $end';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Rate Setup')),
      floatingActionButton: FloatingActionButton(
        onPressed: _addNew,
        child: const Icon(Icons.add),
      ),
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
            child: _results.isEmpty && !_loading
                ? const Center(child: Text('No rate setups found.'))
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
