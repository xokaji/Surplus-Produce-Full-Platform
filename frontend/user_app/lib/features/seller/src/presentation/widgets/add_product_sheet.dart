// ignore_for_file: use_build_context_synchronously

import 'package:flutter/material.dart';

import '../../../../../core/ui/app_spacing.dart';

class AddProductSheet extends StatefulWidget {
  const AddProductSheet({
    super.key,
    required this.onSubmit,
  });

  final Future<bool> Function(Map<String, dynamic> payload) onSubmit;

  @override
  State<AddProductSheet> createState() => _AddProductSheetState();
}

class _AddProductSheetState extends State<AddProductSheet> {
  final _formKey = GlobalKey<FormState>();

  final _title = TextEditingController();
  final _description = TextEditingController();
  final _subType = TextEditingController();
  final _price = TextEditingController();
  final _stock = TextEditingController(text: '1');
  final _mainImageUrl = TextEditingController();

  int _category = 0;
  int _unit = 0;
  bool _isOrganic = false;
  DateTime? _expiryDate;
  DateTime? _harvestDate;
  bool _submitting = false;

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    _subType.dispose();
    _price.dispose();
    _stock.dispose();
    _mainImageUrl.dispose();
    super.dispose();
  }

  String? _required(String? v, String label) {
    if (v == null || v.trim().isEmpty) return 'Enter $label';
    return null;
  }

  String? _positiveNumber(String? v, String label) {
    final base = _required(v, label);
    if (base != null) return base;
    final parsed = double.tryParse(v!.trim());
    if (parsed == null) return 'Enter a valid $label';
    if (parsed <= 0) return '$label must be greater than 0';
    return null;
  }

  String? _nonNegativeNumber(String? v, String label) {
    final base = _required(v, label);
    if (base != null) return base;
    final parsed = double.tryParse(v!.trim());
    if (parsed == null) return 'Enter a valid $label';
    if (parsed < 0) return '$label cannot be negative';
    return null;
  }

  Future<void> _pickDate({required bool expiry}) async {
    final now = DateTime.now();
    final initial = (expiry ? _expiryDate : _harvestDate) ?? now;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(now.year - 2),
      lastDate: DateTime(now.year + 5),
    );

    if (picked == null) return;
    setState(() {
      if (expiry) {
        _expiryDate = picked;
      } else {
        _harvestDate = picked;
      }
    });
  }

  Future<void> _submit() async {
    final valid = _formKey.currentState?.validate() ?? false;
    if (!valid) return;
    if (_expiryDate == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Select expiry date')),
      );
      return;
    }

    final price = double.parse(_price.text.trim());
    final stockQty = double.parse(_stock.text.trim());

    final expiryLocal = DateTime(
      _expiryDate!.year,
      _expiryDate!.month,
      _expiryDate!.day,
      23,
      59,
      59,
    );

    final payload = <String, dynamic>{
      'title': _title.text.trim(),
      'description': _description.text.trim(),
      'category': _category,
      'subType': _subType.text.trim().isEmpty ? null : _subType.text.trim(),
      'price': price,
      'unit': _unit,
      'stockQuantity': stockQty,
      'expiryDate': expiryLocal.toUtc().toIso8601String(),
      'harvestDate': _harvestDate?.toUtc().toIso8601String(),
      'isOrganic': _isOrganic,
      'mainImageUrl': _mainImageUrl.text.trim(),
      'visibilityStatus': 1,
    };

    setState(() => _submitting = true);
    try {
      final ok = await widget.onSubmit(payload);
      if (!mounted) return;
      if (ok) {
        Navigator.of(context).pop(true);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Add product failed. Please try again.')),
        );
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final viewInsets = MediaQuery.viewInsetsOf(context);
    final theme = Theme.of(context);

    return Padding(
      padding: EdgeInsets.only(
        left: AppSpacing.lg,
        right: AppSpacing.lg,
        top: AppSpacing.md,
        bottom: AppSpacing.md + viewInsets.bottom,
      ),
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Add Product',
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: _submitting ? null : () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              TextFormField(
                controller: _title,
                decoration: const InputDecoration(
                  labelText: 'Title',
                  prefixIcon: Icon(Icons.sell_outlined),
                ),
                validator: (v) => _required(v, 'title'),
              ),
              const SizedBox(height: AppSpacing.sm),
              TextFormField(
                controller: _description,
                decoration: const InputDecoration(
                  labelText: 'Description',
                  prefixIcon: Icon(Icons.description_outlined),
                ),
                minLines: 2,
                maxLines: 4,
                validator: (v) => _required(v, 'description'),
              ),
              const SizedBox(height: AppSpacing.sm),
              DropdownButtonFormField<int>(
                initialValue: _category,
                decoration: const InputDecoration(
                  labelText: 'Category',
                  prefixIcon: Icon(Icons.category_outlined),
                ),
                items: const [
                  DropdownMenuItem(value: 0, child: Text('Vegetables')),
                  DropdownMenuItem(value: 1, child: Text('Fruits')),
                  DropdownMenuItem(value: 2, child: Text('Dairy')),
                  DropdownMenuItem(value: 3, child: Text('Bakery')),
                ],
                onChanged: (v) => setState(() => _category = v ?? 0),
              ),
              const SizedBox(height: AppSpacing.sm),
              TextFormField(
                controller: _subType,
                decoration: const InputDecoration(
                  labelText: 'Sub Type (optional)',
                  prefixIcon: Icon(Icons.tune_outlined),
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _price,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(
                        labelText: 'Price',
                        prefixIcon: Icon(Icons.payments_outlined),
                      ),
                      validator: (v) => _positiveNumber(v, 'price'),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: DropdownButtonFormField<int>(
                      initialValue: _unit,
                      decoration: const InputDecoration(
                        labelText: 'Unit',
                        prefixIcon: Icon(Icons.straighten_outlined),
                      ),
                      items: const [
                        DropdownMenuItem(value: 0, child: Text('Kg')),
                        DropdownMenuItem(value: 1, child: Text('G')),
                        DropdownMenuItem(value: 2, child: Text('Litre')),
                        DropdownMenuItem(value: 3, child: Text('Ml')),
                        DropdownMenuItem(value: 4, child: Text('Piece')),
                        DropdownMenuItem(value: 5, child: Text('Pack')),
                      ],
                      onChanged: (v) => setState(() => _unit = v ?? 0),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              TextFormField(
                controller: _stock,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                  labelText: 'Stock Quantity',
                  prefixIcon: Icon(Icons.warehouse_outlined),
                ),
                validator: (v) => _nonNegativeNumber(v, 'stock quantity'),
              ),
              const SizedBox(height: AppSpacing.sm),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _submitting ? null : () => _pickDate(expiry: true),
                      icon: const Icon(Icons.event_outlined),
                      label: Text(
                        _expiryDate == null
                            ? 'Expiry Date'
                            : 'Expiry: ${_expiryDate!.year}-${_expiryDate!.month.toString().padLeft(2, '0')}-${_expiryDate!.day.toString().padLeft(2, '0')}',
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _submitting ? null : () => _pickDate(expiry: false),
                      icon: const Icon(Icons.agriculture_outlined),
                      label: Text(
                        _harvestDate == null
                            ? 'Harvest Date (optional)'
                            : 'Harvest: ${_harvestDate!.year}-${_harvestDate!.month.toString().padLeft(2, '0')}-${_harvestDate!.day.toString().padLeft(2, '0')}',
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              SwitchListTile(
                value: _isOrganic,
                onChanged: _submitting ? null : (v) => setState(() => _isOrganic = v),
                title: const Text('Organic'),
                secondary: const Icon(Icons.eco_outlined),
                contentPadding: EdgeInsets.zero,
              ),
              const SizedBox(height: AppSpacing.sm),
              TextFormField(
                controller: _mainImageUrl,
                decoration: const InputDecoration(
                  labelText: 'Main Image URL',
                  prefixIcon: Icon(Icons.image_outlined),
                ),
                validator: (v) => _required(v, 'main image URL'),
              ),
              const SizedBox(height: AppSpacing.lg),
              FilledButton.icon(
                onPressed: _submitting ? null : _submit,
                icon: _submitting
                    ? const SizedBox(
                        height: 18,
                        width: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.add_circle_outline),
                label: const Text('Add Product'),
              ),
              const SizedBox(height: AppSpacing.sm),
            ],
          ),
        ),
      ),
    );
  }
}
