// ignore_for_file: use_build_context_synchronously

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../../core/services/backend_image_upload_service.dart';
import '../../../../../core/ui/app_spacing.dart';
import '../../domain/seller_models.dart';

class AddProductSheet extends StatefulWidget {
  const AddProductSheet({
    super.key,
    required this.onSubmit,
    required this.catalogItems,
    this.onDemandPreview,
  });

  final Future<bool> Function(Map<String, dynamic> payload) onSubmit;
  final List<SellerProduceCatalogItem> catalogItems;
  final Future<SellerDemandSuggestion?> Function({
    required String productName,
    required String category,
    required double price,
    required double stock,
  })? onDemandPreview;

  @override
  State<AddProductSheet> createState() => _AddProductSheetState();
}

class _AddProductSheetState extends State<AddProductSheet> {
  final _formKey = GlobalKey<FormState>();

  final _title = TextEditingController();
  final _description = TextEditingController();
  final _price = TextEditingController();
  final _stock = TextEditingController(text: '10');
  final _imagePicker = ImagePicker();
  final _imageUploadService = BackendImageUploadService();

  int _category = 0;
  String? _subType;
  int _unit = 0;
  bool _isOrganic = false;
  DateTime? _expiryDate;
  DateTime? _harvestDate;
  String? _mainImageUrl;
  String? _mainImageUploadError;
  bool _uploadingMainImage = false;
  bool _optimizingPrice = false;
  bool _checkingDemand = false;
  bool _showAiSuggestion = false;
  double _suggestedPrice = 0;
  double _marketMin = 0;
  double _marketMax = 0;
  String _confidence = 'High';
  SellerDemandSuggestion? _demandSuggestion;
  bool _submitting = false;

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    _price.dispose();
    _stock.dispose();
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

  List<SellerProduceCatalogItem> _catalogForSelectedCategory() {
    final categoryLabel = _category == 1 ? 'Fruits' : 'Vegetables';
    return widget.catalogItems
        .where((item) => item.categoryLabel.toLowerCase() == categoryLabel.toLowerCase())
        .toList()
      ..sort((a, b) => a.name.compareTo(b.name));
  }

  bool _isTitleInCatalogForCategory(String title) {
    final normalized = title.trim().toLowerCase();
    if (normalized.isEmpty) return false;
    return _catalogForSelectedCategory()
        .any((item) => item.name.toLowerCase() == normalized);
  }

  Future<void> _pickDate({required bool expiry}) async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final minHarvest = today.subtract(const Duration(days: 30));
    final maxExpiry = today.add(const Duration(days: 8));
    final firstDate = expiry ? today : minHarvest;
    final lastDate = expiry ? maxExpiry : DateTime(now.year + 5);
    final selectedDate = (expiry ? _expiryDate : _harvestDate) ?? now;
    final normalizedSelected = DateTime(
      selectedDate.year,
      selectedDate.month,
      selectedDate.day,
    );
    final initial = normalizedSelected.isBefore(firstDate)
        ? firstDate
        : (normalizedSelected.isAfter(lastDate) ? lastDate : normalizedSelected);

    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: firstDate,
      lastDate: lastDate,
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
    if (!_isTitleInCatalogForCategory(_title.text)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Select a valid product name from the catalog for this category'),
        ),
      );
      return;
    }
    if (_expiryDate == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Select expiry date')),
      );
      return;
    }
    if (_uploadingMainImage) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please wait until image upload is completed')),
      );
      return;
    }
    if (_mainImageUrl == null || _mainImageUrl!.trim().isEmpty) {
      final message = _mainImageUploadError == null
          ? 'Upload at least one product image'
          : 'Main image upload failed. $_mainImageUploadError';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message)),
      );
      return;
    }
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final maxExpiry = today.add(const Duration(days: 8));
    final expiryDay = DateTime(
      _expiryDate!.year,
      _expiryDate!.month,
      _expiryDate!.day,
    );
    if (expiryDay.isBefore(today)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Expiry date cannot be earlier than today'),
        ),
      );
      return;
    }
    if (expiryDay.isAfter(maxExpiry)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Expiry date cannot be more than 8 days from today'),
        ),
      );
      return;
    }
    if (_harvestDate != null) {
      final harvestDay = DateTime(
        _harvestDate!.year,
        _harvestDate!.month,
        _harvestDate!.day,
      );
      if (harvestDay.isAfter(today)) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Harvest date cannot be in the future'),
          ),
        );
        return;
      }
      if (harvestDay.isAfter(expiryDay)) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Harvest date cannot be after expiry date'),
          ),
        );
        return;
      }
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
      'subType': _subType,
      'price': price,
      'unit': _unit,
      'stockQuantity': stockQty,
      'expiryDate': expiryLocal.toUtc().toIso8601String(),
      'harvestDate': _harvestDate?.toUtc().toIso8601String(),
      'isOrganic': _isOrganic,
      'mainImageUrl': _mainImageUrl!.trim(),
      'galleryImageUrls': const <String>[],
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

  Future<ImageSource?> _askImageSource() async {
    return showModalBottomSheet<ImageSource>(
      context: context,
      showDragHandle: true,
      builder: (context) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.photo_library_outlined),
                title: const Text('Choose from gallery'),
                onTap: () => Navigator.of(context).pop(ImageSource.gallery),
              ),
              ListTile(
                leading: const Icon(Icons.photo_camera_outlined),
                title: const Text('Take a photo'),
                onTap: () => Navigator.of(context).pop(ImageSource.camera),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _pickMainImage() async {
    if (_submitting || _uploadingMainImage) return;
    final source = await _askImageSource();
    if (source == null) return;

    final picked = await _imagePicker.pickImage(
      source: source,
      imageQuality: 85,
      maxWidth: 1800,
    );
    if (picked == null) return;

    setState(() {
      _uploadingMainImage = true;
      _mainImageUploadError = null;
    });
    try {
      final url = await _imageUploadService.uploadImage(
        file: picked,
        purpose: BackendUploadPurpose.product,
      );
      if (!mounted) return;
      setState(() {
        _mainImageUrl = url;
        _mainImageUploadError = null;
      });
    } catch (e) {
      if (!mounted) return;
      final errorText = e.toString().replaceFirst('Exception: ', '').trim();
      setState(() {
        _mainImageUrl = null;
        _mainImageUploadError = errorText;
      });
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Main image upload failed: $e')));
    } finally {
      if (mounted) setState(() => _uploadingMainImage = false);
    }
  }

  Future<void> _optimizePriceWithMockAi() async {
    if (_optimizingPrice || _submitting) return;
    final basePrice = double.tryParse(_price.text.trim());
    if (basePrice == null || basePrice <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter a valid price first')),
      );
      return;
    }

    setState(() => _optimizingPrice = true);
    await Future<void>.delayed(const Duration(milliseconds: 900));

    final stock = double.tryParse(_stock.text.trim()) ?? 0;
    final suggested = (basePrice * 0.84);
    final low = (basePrice * 0.76);
    final high = (basePrice * 0.92);

    if (!mounted) return;
    setState(() {
      _suggestedPrice = double.parse(suggested.toStringAsFixed(2));
      _marketMin = double.parse(low.toStringAsFixed(2));
      _marketMax = double.parse(high.toStringAsFixed(2));
      _confidence = stock <= 20 ? 'High' : 'Medium';
      _showAiSuggestion = true;
      _optimizingPrice = false;
    });
  }

  Future<void> _checkDemandOutlook() async {
    if (widget.onDemandPreview == null || _checkingDemand || _submitting) return;
    final price = double.tryParse(_price.text.trim());
    final stock = double.tryParse(_stock.text.trim());
    final title = _title.text.trim();
    if (price == null || price <= 0 || stock == null || stock < 0 || title.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter product title, price, and stock first')),
      );
      return;
    }

    setState(() => _checkingDemand = true);
    try {
      final categoryLabel = _category == 1 ? 'Fruits' : 'Vegetables';
      final result = await widget.onDemandPreview!(
        productName: title,
        category: categoryLabel,
        price: price,
        stock: stock,
      );
      if (!mounted) return;
      setState(() => _demandSuggestion = result);
    } finally {
      if (mounted) {
        setState(() => _checkingDemand = false);
      }
    }
  }

  void _acceptSuggestion() {
    _price.text = _suggestedPrice.toStringAsFixed(2);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Suggested price applied')),
    );
  }

  String _formatDateLabel(DateTime? date, String placeholder) {
    if (date == null) return placeholder;
    const months = <String>[
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    final month = months[date.month - 1];
    return '${date.day.toString().padLeft(2, '0')} $month ${date.year}';
  }

  List<DropdownMenuItem<String?>> _subTypeItems() {
    final optionsByCategory = <int, List<String>>{
      0: const ['Leafy', 'Root', 'Gourd', 'Other'],
      1: const ['Citrus', 'Tropical', 'Berry', 'Other'],
    };
    final options = optionsByCategory[_category] ?? const <String>['Other'];
    return <DropdownMenuItem<String?>>[
      const DropdownMenuItem<String?>(
        value: null,
        child: Text('Not selected'),
      ),
      ...options.map(
        (option) => DropdownMenuItem<String?>(
          value: option,
          child: Text(option),
        ),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final viewInsets = MediaQuery.viewInsetsOf(context);
    final theme = Theme.of(context);

    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
      ),
      child: Padding(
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
                Center(
                  child: Container(
                    width: 52,
                    height: 6,
                    decoration: BoxDecoration(
                      color: const Color(0xFFE2E8F0),
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                    vertical: AppSpacing.xs,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF0F9F4),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'New Product',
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
                ),
                const SizedBox(height: AppSpacing.md),
                _MainImagePicker(
                  imageUrl: _mainImageUrl,
                  loading: _uploadingMainImage,
                  onPick: _pickMainImage,
                  onRemove: _mainImageUrl == null
                      ? null
                      : () => setState(() => _mainImageUrl = null),
                ),
                const SizedBox(height: AppSpacing.md),
                DropdownButtonFormField<int>(
                  initialValue: _category,
                  decoration: const InputDecoration(
                    labelText: 'Category',
                    prefixIcon: Icon(Icons.category_outlined),
                  ),
                  items: const [
                    DropdownMenuItem(value: 0, child: Text('Vegetables')),
                    DropdownMenuItem(value: 1, child: Text('Fruits')),
                  ],
                  onChanged: (v) => setState(() {
                    _category = v ?? 0;
                    _subType = null;
                    if (!_isTitleInCatalogForCategory(_title.text)) {
                      _title.clear();
                    }
                  }),
                ),
                const SizedBox(height: AppSpacing.sm),
                Autocomplete<String>(
                  optionsBuilder: (value) {
                    final query = value.text.trim().toLowerCase();
                    final names = _catalogForSelectedCategory().map((e) => e.name);
                    if (query.isEmpty) return names;
                    return names.where((n) => n.toLowerCase().contains(query));
                  },
                  onSelected: (value) => _title.text = value,
                  fieldViewBuilder: (context, controller, focusNode, onFieldSubmitted) {
                    controller.value = TextEditingValue(
                      text: _title.text,
                      selection: TextSelection.collapsed(offset: _title.text.length),
                    );
                    return TextFormField(
                      controller: controller,
                      focusNode: focusNode,
                      decoration: const InputDecoration(
                        labelText: 'Product Name',
                        prefixIcon: Icon(Icons.sell_outlined),
                      ),
                      validator: (v) => _required(v, 'product name'),
                      onChanged: (v) => _title.text = v,
                    );
                  },
                ),
                const SizedBox(height: AppSpacing.sm),
                DropdownButtonFormField<String?>(
                  initialValue: _subType,
                  decoration: const InputDecoration(
                    labelText: 'Sub Type (optional)',
                    prefixIcon: Icon(Icons.tune_outlined),
                  ),
                  items: _subTypeItems(),
                  onChanged: (v) => setState(() => _subType = v),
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
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _price,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(
                          labelText: 'Price (Rs)',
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
                Align(
                  alignment: Alignment.centerLeft,
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      TextButton.icon(
                        onPressed: _optimizingPrice ? null : _optimizePriceWithMockAi,
                        icon: _optimizingPrice
                            ? const SizedBox(
                                height: 14,
                                width: 14,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.bolt, color: Color(0xFFF59E0B)),
                        label: const Text('Optimize Price'),
                      ),
                      TextButton.icon(
                        onPressed: _checkingDemand ? null : _checkDemandOutlook,
                        icon: _checkingDemand
                            ? const SizedBox(
                                height: 14,
                                width: 14,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.insights_outlined),
                        label: const Text('Demand Outlook'),
                      ),
                    ],
                  ),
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
                        onPressed: _submitting ? null : () => _pickDate(expiry: false),
                        icon: const Icon(Icons.agriculture_outlined),
                        label: Text(
                          _formatDateLabel(_harvestDate, 'Harvest Date (Optional)'),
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
                        onPressed: _submitting ? null : () => _pickDate(expiry: true),
                        icon: const Icon(Icons.event_outlined),
                        label: Text(_formatDateLabel(_expiryDate, 'Expiry Date')),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                SwitchListTile(
                  value: _isOrganic,
                  onChanged: _submitting ? null : (v) => setState(() => _isOrganic = v),
                  title: const Text('Organic Product'),
                  subtitle: Text(_isOrganic ? 'ON' : 'OFF'),
                  secondary: const Icon(Icons.eco_outlined),
                  contentPadding: EdgeInsets.zero,
                ),
                const SizedBox(height: AppSpacing.sm),
                if (_showAiSuggestion) ...[
                  _AiSuggestionCard(
                    suggestedPrice: _suggestedPrice,
                    marketMin: _marketMin,
                    marketMax: _marketMax,
                    confidence: _confidence,
                    onAccept: _acceptSuggestion,
                    onKeep: () {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Kept your entered price')),
                      );
                    },
                  ),
                  const SizedBox(height: AppSpacing.sm),
                ],
                if (_demandSuggestion != null) ...[
                  _DemandOutlookCard(suggestion: _demandSuggestion!),
                  const SizedBox(height: AppSpacing.sm),
                ],
                const SizedBox(height: AppSpacing.lg),
                FilledButton.icon(
                  onPressed: (_submitting || _uploadingMainImage) ? null : _submit,
                  icon: _submitting
                      ? const SizedBox(
                          height: 18,
                          width: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.publish_outlined),
                  label: const Text('Publish Product'),
                ),
                const SizedBox(height: AppSpacing.sm),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DemandOutlookCard extends StatelessWidget {
  const _DemandOutlookCard({required this.suggestion});

  final SellerDemandSuggestion suggestion;

  @override
  Widget build(BuildContext context) {
    final outlook = suggestion.demandOutlook.toLowerCase();
    final color = outlook == 'high'
        ? const Color(0xFF166534)
        : outlook == 'low'
            ? const Color(0xFFB45309)
            : const Color(0xFF1E40AF);

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.insights_outlined, size: 18, color: Color(0xFF334155)),
              const SizedBox(width: 8),
              const Text(
                'Demand Outlook',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  suggestion.demandOutlook,
                  style: TextStyle(
                    color: color,
                    fontWeight: FontWeight.w700,
                    fontSize: 11,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text('Action: ${suggestion.action}', style: const TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 4),
          Text('Price band: ${suggestion.priceBand}', style: const TextStyle(color: Color(0xFF475569))),
          Text('Stock target: ${suggestion.stockTarget}', style: const TextStyle(color: Color(0xFF475569))),
          Text('Best timing: ${suggestion.listingTiming}', style: const TextStyle(color: Color(0xFF475569))),
        ],
      ),
    );
  }
}

class _MainImagePicker extends StatelessWidget {
  const _MainImagePicker({
    required this.imageUrl,
    required this.loading,
    required this.onPick,
    required this.onRemove,
  });

  final String? imageUrl;
  final bool loading;
  final VoidCallback onPick;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Product Image',
          style: Theme.of(
            context,
          ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: AppSpacing.xs),
        InkWell(
          onTap: loading ? null : onPick,
          borderRadius: BorderRadius.circular(12),
          child: Ink(
            height: 138,
            decoration: BoxDecoration(
              border: Border.all(color: const Color(0xFFCBD5E1)),
              borderRadius: BorderRadius.circular(12),
              color: const Color(0xFFF8FAFC),
            ),
            child: loading
                ? const Center(child: CircularProgressIndicator())
                : imageUrl == null
                    ? const Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.add_a_photo_outlined),
                            SizedBox(height: 6),
                            Text('Tap to upload main image'),
                          ],
                        ),
                      )
                    : Stack(
                        fit: StackFit.expand,
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: Image.network(imageUrl!, fit: BoxFit.cover),
                          ),
                          if (onRemove != null)
                            Positioned(
                              top: 8,
                              right: 8,
                              child: IconButton.filledTonal(
                                onPressed: onRemove,
                                icon: const Icon(Icons.delete_outline),
                              ),
                            ),
                        ],
                      ),
          ),
        ),
      ],
    );
  }
}

class _AiSuggestionCard extends StatelessWidget {
  const _AiSuggestionCard({
    required this.suggestedPrice,
    required this.marketMin,
    required this.marketMax,
    required this.confidence,
    required this.onAccept,
    required this.onKeep,
  });

  final double suggestedPrice;
  final double marketMin;
  final double marketMax;
  final String confidence;
  final VoidCallback onAccept;
  final VoidCallback onKeep;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFBEB),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFFDE68A)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'AI Suggestion',
            style: TextStyle(
              fontWeight: FontWeight.w700,
              color: Color(0xFF92400E),
            ),
          ),
          const SizedBox(height: 6),
          Text('Suggested Price: Rs ${suggestedPrice.toStringAsFixed(2)}'),
          Text(
            'Market Range: ${marketMin.toStringAsFixed(2)} - ${marketMax.toStringAsFixed(2)}',
          ),
          Text('Confidence: $confidence'),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: onAccept,
                  child: const Text('Accept Suggestion'),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: TextButton(
                  onPressed: onKeep,
                  child: const Text('Keep My Price'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
