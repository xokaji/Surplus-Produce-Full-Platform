// ignore_for_file: use_build_context_synchronously

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_mlkit_image_labeling/google_mlkit_image_labeling.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../../core/network/api_error_formatter.dart';
import '../../../../../core/services/backend_image_upload_service.dart';
import '../../../../../core/ui/app_spacing.dart';
import '../../domain/seller_models.dart';

class AddProductSheet extends StatefulWidget {
  const AddProductSheet({
    super.key,
    required this.onSubmit,
    required this.catalogItems,
    this.onDemandPreview,
    this.onPriceRecommend,
  });

  final Future<bool> Function(Map<String, dynamic> payload) onSubmit;
  final List<SellerProduceCatalogItem> catalogItems;
  final Future<SellerDemandSuggestion?> Function({
    required String productName,
    required String category,
    required double price,
    required double stock,
  })? onDemandPreview;
  final Future<SellerPriceRecommendation?> Function({
    required String productName,
    required String category,
    double? currentPrice,
    double? stockQuantity,
    int? daysToExpiry,
  })? onPriceRecommend;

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
  bool _isRecalculatingPrice = false;
  bool _aiPriceApplied = false;
  Timer? _priceDebounceTimer;
  bool _checkingDemand = false;
  double _suggestedPrice = 0;
  double _marketMin = 0;
  double _marketMax = 0;
  double _benchmarkPrice = 0;
  double _trendPct = 0;
  String _priceUnit = 'kg';
  String _modelName = 'ML Price Model';
  String _confidence = 'High';
  double _lotStock = 0;
  double _lotRevenue = 0;
  int? _lotDaysLeft;
  bool _submitting = false;
  bool _imageRejected = false;

  ImageLabeler? _imageLabeler;

  double get _currentStockQty => double.tryParse(_stock.text.trim()) ?? 0.0;
  double get _currentEnteredPrice => double.tryParse(_price.text.trim()) ?? 0.0;
  double get _effectivePrice =>
      _currentEnteredPrice > 0 ? _currentEnteredPrice : _suggestedPrice;
  double get _liveLotRevenue => _currentStockQty * _effectivePrice;

  bool get _supportsMlKit =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  @override
  void initState() {
    super.initState();
    if (_supportsMlKit) {
      final options = ImageLabelerOptions(confidenceThreshold: 0.65);
      _imageLabeler = ImageLabeler(options: options);
    }
  }

  @override
  void dispose() {
    _priceDebounceTimer?.cancel();
    _imageLabeler?.close();
    _title.dispose();
    _description.dispose();
    _price.dispose();
    _stock.dispose();
    super.dispose();
  }

  String get _currentUnitName {
    switch (_unit) {
      case 0:
        return 'kg';
      case 1:
        return 'g';
      case 2:
        return 'Litre';
      case 3:
        return 'ml';
      case 4:
        return 'piece';
      case 5:
        return 'pack';
      default:
        return 'kg';
    }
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

  List<SellerProduceCatalogItem> _catalogForSelectedCategory() {
    final categoryLabel = _category == 1 ? 'Fruits' : 'Vegetables';
    return widget.catalogItems
        .where(
          (item) =>
              item.categoryLabel.toLowerCase() == categoryLabel.toLowerCase(),
        )
        .toList()
      ..sort((a, b) => a.name.compareTo(b.name));
  }

  bool _isTitleInCatalogForCategory(String title) {
    final normalized = title.trim().toLowerCase();
    if (normalized.isEmpty) return false;
    return _catalogForSelectedCategory().any(
      (item) => item.name.toLowerCase() == normalized,
    );
  }

  Future<void> _pickDate({required bool expiry}) async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final minHarvest = today.subtract(const Duration(days: 4));
    final maxHarvest = today;
    final maxExpiry = today.add(const Duration(days: 30));
    final firstDate = expiry ? today : minHarvest;
    final lastDate = expiry ? maxExpiry : maxHarvest;
    final selectedDate = (expiry ? _expiryDate : _harvestDate) ?? now;
    final normalizedSelected = DateTime(
      selectedDate.year,
      selectedDate.month,
      selectedDate.day,
    );
    final initial = normalizedSelected.isBefore(firstDate)
        ? firstDate
        : (normalizedSelected.isAfter(lastDate)
              ? lastDate
              : normalizedSelected);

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
    if (expiry) {
      _triggerDebouncedPriceRefresh();
    }
  }

  void _triggerDebouncedPriceRefresh() {
    if (_suggestedPrice <= 0 && !_aiPriceApplied) return;
    final productName = _title.text.trim();
    final stockQty = _currentStockQty;
    if (productName.isEmpty || stockQty <= 0 || _expiryDate == null) return;

    _priceDebounceTimer?.cancel();
    _priceDebounceTimer = Timer(const Duration(milliseconds: 500), () {
      if (mounted) {
        _fetchPriceRecommendation(silent: true);
      }
    });
  }

  Future<void> _submit() async {
    final valid = _formKey.currentState?.validate() ?? false;
    if (!valid) return;
    if (!_isTitleInCatalogForCategory(_title.text)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Select a valid product name from the catalog for this category',
          ),
        ),
      );
      return;
    }
    if (_expiryDate == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Select expiry date')));
      return;
    }
    if (_uploadingMainImage) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please wait until image upload is completed'),
        ),
      );
      return;
    }
    if (_mainImageUrl == null || _mainImageUrl!.trim().isEmpty) {
      final message = _mainImageUploadError == null
          ? 'Upload at least one product image'
          : 'Main image upload failed. $_mainImageUploadError';
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
      return;
    }
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final maxExpiry = today.add(const Duration(days: 30));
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
          content: Text('Expiry date cannot be more than 30 days from today'),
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
          const SnackBar(content: Text('Harvest date cannot be in the future')),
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
    if (stockQty <= 0 ||
        (_unit != 0 && stockQty < 1) ||
        (_unit == 0 && stockQty < 0.5)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Stock quantity must be at least 1 (or 0.5 for kg)'),
        ),
      );
      return;
    }

    final expiryLocal = DateTime(
      _expiryDate!.year,
      _expiryDate!.month,
      _expiryDate!.day,
      23,
      59,
      59,
    );

    // Map int → enum string name (backend uses JsonStringEnumConverter)
    const categoryNames = ['Vegetables', 'Fruits'];
    const unitNames = ['Kg', 'G', 'Litre', 'Ml', 'Piece', 'Pack'];

    final payload = <String, dynamic>{
      'title': _title.text.trim(),
      'description': _description.text.trim(),
      'category': categoryNames[_category],
      'subType': _subType,
      'price': price,
      'unit': unitNames[_unit],
      'stockQuantity': stockQty,
      'expiryDate': expiryLocal.toUtc().toIso8601String(),
      'harvestDate': _harvestDate?.toUtc().toIso8601String(),
      'isOrganic': _isOrganic,
      'mainImageUrl': _mainImageUrl!.trim(),
      'galleryImageUrls': const <String>[],
      'visibilityStatus': 'Published',
    };

    setState(() => _submitting = true);
    try {
      final ok = await widget.onSubmit(payload);
      if (!mounted) return;
      if (ok) {
        Navigator.of(context).pop(true);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Add product failed. Please try again.'),
          ),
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
      bool isValidProduce = false;
      if (_supportsMlKit && _imageLabeler != null) {
        final inputImage = InputImage.fromFilePath(picked.path);
        final labels = await _imageLabeler!.processImage(inputImage);

        final whitelist = [
          // Categories
          'fruit', 'vegetable', 'produce', 'food', 'natural foods',
          'plant', 'ingredient', 'staple food', 'superfood',
          'local food', 'whole food', 'organic food', 'vegan nutrition',
          // Vegetables
          'tomato', 'potato', 'carrot', 'onion', 'garlic', 'pepper',
          'capsicum', 'chili', 'cucumber', 'eggplant', 'brinjal',
          'spinach', 'lettuce', 'cabbage', 'cauliflower', 'broccoli',
          'leek', 'celery', 'kale', 'radish', 'turnip', 'beetroot',
          'pumpkin', 'squash', 'zucchini', 'courgette', 'corn', 'maize',
          'pea', 'bean', 'lentil', 'okra', 'bitter gourd', 'bottle gourd',
          'yam', 'cassava', 'sweet potato', 'ginger', 'turmeric',
          'leaf vegetable', 'root vegetable', 'cruciferous', 'legume',
          'herb', 'mushroom', 'sprout',
          // Fruits
          'apple', 'mango', 'banana', 'orange', 'grape', 'strawberry',
          'watermelon', 'pineapple', 'papaya', 'guava', 'pomegranate',
          'lemon', 'lime', 'coconut', 'avocado', 'pear', 'peach',
          'plum', 'cherry', 'kiwi', 'fig', 'date', 'melon', 'jackfruit',
          'passion fruit', 'dragon fruit', 'lychee', 'durian', 'rambutan',
          'citrus', 'berry', 'drupe', 'tropical fruit',
        ];

        for (final label in labels) {
          final text = label.label.toLowerCase();
          if (whitelist.any((word) => text.contains(word))) {
            isValidProduce = true;
            break;
          }
        }
      } else {
        isValidProduce = true;
      }

      if (!isValidProduce) {
        if (!mounted) return;
        setState(() {
          _uploadingMainImage = false;
          _imageRejected = true;
        });
        return;
      }

      setState(() => _imageRejected = false);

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

  Future<void> _optimizePriceWithAi() =>
      _fetchPriceRecommendation(silent: false);

  Future<void> _fetchPriceRecommendation({bool silent = false}) async {
    if (_optimizingPrice || _isRecalculatingPrice || _submitting) return;

    final productName = _title.text.trim();
    if (productName.isEmpty) {
      if (!silent) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Please select or enter a produce name first (e.g. Tomato, Carrot)',
            ),
          ),
        );
      }
      return;
    }

    final stockQty = _currentStockQty;
    if (stockQty <= 0) {
      if (!silent) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Please enter available stock quantity first to calculate volume pricing.',
            ),
          ),
        );
      }
      return;
    }

    if (_expiryDate == null) {
      if (!silent) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Please select an expiry date first to calculate freshness and clearance pricing.',
            ),
          ),
        );
      }
      return;
    }

    final categoryLabel = _category == 1 ? 'Fruits' : 'Vegetables';
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final expiryDay = DateTime(
      _expiryDate!.year,
      _expiryDate!.month,
      _expiryDate!.day,
    );
    final daysLeft = expiryDay.difference(today).inDays;

    // Normalize stock to kg if unit is grams
    double normalizedStock = stockQty;
    if (_unit == 1) {
      normalizedStock = stockQty / 1000.0;
    }

    if (silent) {
      setState(() => _isRecalculatingPrice = true);
    } else {
      setState(() => _optimizingPrice = true);
    }

    try {
      SellerPriceRecommendation? rec;
      if (widget.onPriceRecommend != null) {
        rec = await widget.onPriceRecommend!(
          productName: productName,
          category: categoryLabel,
          currentPrice: null,
          stockQuantity: normalizedStock,
          daysToExpiry: daysLeft,
        );
      }

      if (!mounted) return;

      if (rec != null && rec.predictedPriceLkr > 0) {
        double predPrice = rec.predictedPriceLkr;
        if (_unit == 1) {
          predPrice = double.parse((predPrice / 1000.0).toStringAsFixed(2));
        }
        _suggestedPrice = predPrice;
        _marketMin = _unit == 1
            ? double.parse((rec.minPriceLkr / 1000.0).toStringAsFixed(2))
            : rec.minPriceLkr;
        _marketMax = _unit == 1
            ? double.parse((rec.maxPriceLkr / 1000.0).toStringAsFixed(2))
            : rec.maxPriceLkr;
        _benchmarkPrice =
            rec.baseBenchmarkPriceLkr ?? rec.latestObservedPriceLkr;
        if (_unit == 1) {
          _benchmarkPrice = double.parse(
            (_benchmarkPrice / 1000.0).toStringAsFixed(2),
          );
        }
        _trendPct = rec.priceTrendPct;
        _priceUnit = _unit == 1 ? 'LKR per g' : rec.unit;
        _modelName = rec.modelName;
        _confidence = 'High';
        _lotStock = stockQty;
        _lotDaysLeft = daysLeft;
        _lotRevenue =
            rec.estimatedLotRevenueLkr ?? (_suggestedPrice * _lotStock);

        if (_aiPriceApplied) {
          _price.text = _suggestedPrice.toStringAsFixed(2);
        }
      } else {
        final base = _unit == 1 ? 0.15 : 150.0;
        final qty = normalizedStock > 0 ? normalizedStock : 1.0;
        double discount = 0.12;
        if (qty > 50) {
          discount = 0.20;
        } else if (qty > 20) {
          discount = 0.15;
        }
        double calculated = double.parse(
          (base * (1.0 - discount)).toStringAsFixed(2),
        );
        _suggestedPrice = calculated;
        _marketMin = double.parse((_suggestedPrice * 0.90).toStringAsFixed(2));
        _marketMax = double.parse((_suggestedPrice * 1.10).toStringAsFixed(2));
        _benchmarkPrice = base;
        _trendPct = 0.0;
        _priceUnit = 'LKR per $_currentUnitName';
        _modelName = 'Market Price Engine';
        _confidence = 'Medium';
        _lotStock = stockQty;
        _lotDaysLeft = daysLeft;
        _lotRevenue = double.parse(
          (_suggestedPrice * stockQty).toStringAsFixed(2),
        );

        if (_aiPriceApplied) {
          _price.text = _suggestedPrice.toStringAsFixed(2);
        }
      }

      setState(() {
        _optimizingPrice = false;
        _isRecalculatingPrice = false;
      });

      if (!silent) {
        _showPriceRecommendationModal();
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _optimizingPrice = false;
          _isRecalculatingPrice = false;
        });
        if (!silent) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Price recommendation failed: ${ApiErrorFormatter.format(e)}',
              ),
            ),
          );
        }
      }
    }
  }

  void _showPriceRecommendationModal() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        padding: const EdgeInsets.all(24),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey[300],
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: const BoxDecoration(
                    color: Color(0xFFEAF6EE),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.query_stats_rounded,
                    color: Color(0xFF1F7A4D),
                    size: 24,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Dynamic Price Recommendation',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                      Text(
                        _modelName,
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xFF64748B),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            if (_lotStock > 0) ...[
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFEAF6EE),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFB7E4C7)),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.inventory_2_outlined,
                      size: 18,
                      color: Color(0xFF1F7A4D),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Lot: ${_lotStock % 1 == 0 ? _lotStock.toInt() : _lotStock} $_currentUnitName',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                        color: Color(0xFF14532D),
                      ),
                    ),
                    if (_lotDaysLeft != null && _lotDaysLeft! >= 0) ...[
                      const Spacer(),
                      const Icon(
                        Icons.timer_outlined,
                        size: 18,
                        color: Color(0xFF1F7A4D),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '$_lotDaysLeft days left',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                          color: Color(0xFF14532D),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 16),
            ],
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Recommended Unit Price',
                            style: TextStyle(
                              color: Color(0xFF475569),
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            _priceUnit,
                            style: const TextStyle(
                              color: Color(0xFF64748B),
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                      Text(
                        'LKR ${_suggestedPrice.toStringAsFixed(2)}',
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF1F7A4D),
                        ),
                      ),
                    ],
                  ),
                  if (_lotRevenue > 0 && _lotStock > 1) ...[
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Estimated Lot Revenue',
                              style: TextStyle(
                                color: Color(0xFF475569),
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              '(${_lotStock % 1 == 0 ? _lotStock.toInt() : _lotStock} × LKR ${_suggestedPrice.toStringAsFixed(2)})',
                              style: const TextStyle(
                                color: Color(0xFF64748B),
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                        Text(
                          'LKR ${_lotRevenue.toStringAsFixed(2)}',
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF15803D),
                          ),
                        ),
                      ],
                    ),
                  ],
                  const Divider(height: 24),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Recommended Range',
                        style: TextStyle(
                          fontSize: 13,
                          color: Color(0xFF334155),
                        ),
                      ),
                      Text(
                        'LKR ${_marketMin.toStringAsFixed(2)} - LKR ${_marketMax.toStringAsFixed(2)}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                    ],
                  ),
                  if (_benchmarkPrice > 0) ...[
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Market Benchmark',
                          style: TextStyle(
                            fontSize: 13,
                            color: Color(0xFF334155),
                          ),
                        ),
                        Text(
                          'LKR ${_benchmarkPrice.toStringAsFixed(2)}',
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        '7-Day Market Trend',
                        style: TextStyle(
                          fontSize: 13,
                          color: Color(0xFF334155),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: _trendPct >= 0
                              ? const Color(0xFFDCFCE7)
                              : const Color(0xFFFEE2E2),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              _trendPct >= 0
                                  ? Icons.trending_up_rounded
                                  : Icons.trending_down_rounded,
                              size: 14,
                              color: _trendPct >= 0
                                  ? const Color(0xFF15803D)
                                  : const Color(0xFFB91C1C),
                            ),
                            const SizedBox(width: 4),
                            Text(
                              '${_trendPct.toStringAsFixed(1)}%',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: _trendPct >= 0
                                    ? const Color(0xFF15803D)
                                    : const Color(0xFFB91C1C),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  if (_confidence.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Model Confidence',
                          style: TextStyle(
                            fontSize: 13,
                            color: Color(0xFF334155),
                          ),
                        ),
                        Text(
                          _confidence,
                          style: const TextStyle(
                            fontSize: 13,
                            color: Color(0xFF15803D),
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 24),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.of(context).pop(),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text('Cancel', style: TextStyle(fontSize: 15)),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () {
                      Navigator.of(context).pop();
                      _acceptSuggestion();
                    },
                    icon: const Icon(Icons.check_rounded, size: 18),
                    label: const Text(
                      'Apply Price',
                      style: TextStyle(fontSize: 15),
                    ),
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF1F7A4D),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            SizedBox(height: MediaQuery.paddingOf(context).bottom + 8),
          ],
        ),
      ),
    );
  }

  Future<void> _checkDemandOutlook() async {
    if (widget.onDemandPreview == null || _checkingDemand || _submitting) {
      return;
    }
    final title = _title.text.trim();
    if (title.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select or enter a produce name first.'),
        ),
      );
      return;
    }
    final stock = double.tryParse(_stock.text.trim()) ?? 0;
    if (stock <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter available stock quantity first.'),
        ),
      );
      return;
    }
    if (_expiryDate == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select an expiry date first.'),
        ),
      );
      return;
    }
    final price = double.tryParse(_price.text.trim()) ??
        (_suggestedPrice > 0 ? _suggestedPrice : 100.0);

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

      showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (context) {
          final isHighDemand = result?.demandOutlook.toLowerCase() == 'high';

          return Container(
            padding: const EdgeInsets.all(24),
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.grey[300],
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: const BoxDecoration(
                        color: Color(0xFFF0FDFA),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.bar_chart_rounded,
                        color: Color(0xFF0F766E),
                      ),
                    ),
                    const SizedBox(width: 16),
                    const Expanded(
                      child: Text(
                        'Market Demand Outlook',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: isHighDemand
                        ? const Color(0xFFDCFCE7)
                        : const Color(0xFFFEF3C7),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: isHighDemand
                          ? const Color(0xFF86EFAC)
                          : const Color(0xFFFCD34D),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        isHighDemand
                            ? Icons.trending_up_rounded
                            : Icons.trending_flat_rounded,
                        color: isHighDemand
                            ? const Color(0xFF15803D)
                            : const Color(0xFFB45309),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Current Demand Outlook: ${result?.demandOutlook ?? "Moderate"}',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: isHighDemand
                                ? const Color(0xFF15803D)
                                : const Color(0xFFB45309),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                _buildInfoRow('Recommended Action', result?.action ?? '-'),
                const Divider(height: 24),
                _buildInfoRow('Price Band', result?.priceBand ?? '-'),
                const Divider(height: 24),
                _buildInfoRow('Stock Target', result?.stockTarget ?? '-'),
                const Divider(height: 24),
                _buildInfoRow('Best Timing', result?.listingTiming ?? '-'),
                const SizedBox(height: 32),
                FilledButton(
                  onPressed: () => Navigator.of(context).pop(),
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF1F7A4D),
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text('Got it', style: TextStyle(fontSize: 16)),
                ),
                SizedBox(height: MediaQuery.paddingOf(context).bottom),
              ],
            ),
          );
        },
      );
    } finally {
      if (mounted) {
        setState(() => _checkingDemand = false);
      }
    }
  }

  Widget _buildInfoRow(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: Color(0xFF64748B),
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(
              fontWeight: FontWeight.w700,
              color: Color(0xFF0F172A),
            ),
            textAlign: TextAlign.right,
          ),
        ),
      ],
    );
  }

  void _acceptSuggestion() {
    setState(() {
      _aiPriceApplied = true;
      _price.text = _suggestedPrice.toStringAsFixed(2);
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Applied recommended price: LKR ${_suggestedPrice.toStringAsFixed(2)}/$_currentUnitName',
        ),
      ),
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
    final title = _title.text.trim().toLowerCase();
    final catalogItem = widget.catalogItems
        .where((item) => item.name.toLowerCase() == title)
        .firstOrNull;
    final dynamicSubTypes = catalogItem?.subTypes ?? const <String>[];
    final defaultOptionsByCategory = <int, List<String>>{
      0: const ['Leafy', 'Root', 'Gourd', 'Cruciferous', 'Other'],
      1: const ['Citrus', 'Tropical', 'Berry', 'Stone Fruit', 'Other'],
    };
    final options = dynamicSubTypes.isNotEmpty
        ? dynamicSubTypes
        : (defaultOptionsByCategory[_category] ?? const <String>['Other']);

    return <DropdownMenuItem<String?>>[
      const DropdownMenuItem<String?>(
        value: null,
        child: Text('Not specified'),
      ),
      ...options.map(
        (option) =>
            DropdownMenuItem<String?>(value: option, child: Text(option)),
      ),
    ];
  }

  int? get _daysUntilExpiry {
    if (_expiryDate == null) return null;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final expiry = DateTime(
      _expiryDate!.year,
      _expiryDate!.month,
      _expiryDate!.day,
    );
    return expiry.difference(today).inDays;
  }

  @override
  Widget build(BuildContext context) {
    final viewInsets = MediaQuery.viewInsetsOf(context);
    final catalogCount = _catalogForSelectedCategory().length;
    final isCatalogMatch = _isTitleInCatalogForCategory(_title.text);
    final daysLeft = _daysUntilExpiry;

    return Container(
      decoration: const BoxDecoration(
        color: Color(0xFFF8FAF9),
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Padding(
        padding: EdgeInsets.only(
          left: AppSpacing.md,
          right: AppSpacing.md,
          top: AppSpacing.sm,
          bottom: AppSpacing.md + viewInsets.bottom,
        ),
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // 1. Botanical Mint Hero Header Banner
                Container(
                  padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFFEAF6EE), Color(0xFFDDF4E6)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: const Color(0xFFB7E4C7)),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: const Color(0xFF1F7A4D),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          Icons.inventory_2_outlined,
                          color: Colors.white,
                          size: 22,
                        ),
                      ),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Add New Produce Listing',
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                                color: Color(0xFF0F172A),
                              ),
                            ),
                            SizedBox(height: 2),
                            Text(
                              'List surplus produce with live market intelligence',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF166534),
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: _submitting
                            ? null
                            : () => Navigator.of(context).pop(),
                        icon: const Icon(
                          Icons.close_rounded,
                          color: Color(0xFF1E293B),
                        ),
                        tooltip: 'Close',
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                // 2. Product Media Card
                _ProductSectionCard(
                  icon: Icons.photo_camera_back_outlined,
                  title: 'Product Media',
                  trailing: _mainImageUrl != null
                      ? Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFDCFCE7),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.verified_outlined,
                                size: 13,
                                color: Color(0xFF15803D),
                              ),
                              SizedBox(width: 4),
                              Text(
                                'Produce Verified',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  color: Color(0xFF15803D),
                                ),
                              ),
                            ],
                          ),
                        )
                      : null,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _MainImagePicker(
                        imageUrl: _mainImageUrl,
                        loading: _uploadingMainImage,
                        onPick: _pickMainImage,
                        onRemove: _mainImageUrl == null
                            ? null
                            : () => setState(() {
                                _mainImageUrl = null;
                                _imageRejected = false;
                              }),
                      ),
                      AnimatedSwitcher(
                        duration: const Duration(milliseconds: 280),
                        transitionBuilder: (child, animation) => SizeTransition(
                          sizeFactor: CurvedAnimation(
                            parent: animation,
                            curve: Curves.easeOut,
                          ),
                          child: FadeTransition(
                            opacity: animation,
                            child: child,
                          ),
                        ),
                        child: _imageRejected
                            ? Container(
                                key: const ValueKey('reject_banner'),
                                margin: const EdgeInsets.only(top: 10),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 10,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFFEF2F2),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: const Color(0xFFFECACA),
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    const Icon(
                                      Icons.report_problem_outlined,
                                      color: Color(0xFFDC2626),
                                      size: 20,
                                    ),
                                    const SizedBox(width: 10),
                                    const Expanded(
                                      child: Text(
                                        'Only fruit or vegetable photos are accepted by automated quality check.',
                                        style: TextStyle(
                                          fontSize: 12.5,
                                          color: Color(0xFF991B1B),
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                    GestureDetector(
                                      onTap: () => setState(
                                        () => _imageRejected = false,
                                      ),
                                      child: const Icon(
                                        Icons.close_rounded,
                                        color: Color(0xFFDC2626),
                                        size: 18,
                                      ),
                                    ),
                                  ],
                                ),
                              )
                            : const SizedBox.shrink(key: ValueKey('no_banner')),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                // 3. Produce Classification Card
                _ProductSectionCard(
                  icon: Icons.local_offer_outlined,
                  title: 'Produce Classification',
                  trailing: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      '$catalogCount Catalog Items',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF475569),
                      ),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        'Select Produce Category',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF475569),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: _CategoryChoiceCard(
                              label: 'Vegetables',
                              subtitle: 'Leafy, root & gourd',
                              icon: Icons.eco_outlined,
                              selected: _category == 0,
                              onTap: () => setState(() {
                                _category = 0;
                                _subType = null;
                                if (!_isTitleInCatalogForCategory(
                                  _title.text,
                                )) {
                                  _title.clear();
                                }
                              }),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _CategoryChoiceCard(
                              label: 'Fruits',
                              subtitle: 'Tropical, citrus & berry',
                              icon: Icons.spa_outlined,
                              selected: _category == 1,
                              onTap: () => setState(() {
                                _category = 1;
                                _subType = null;
                                if (!_isTitleInCatalogForCategory(
                                  _title.text,
                                )) {
                                  _title.clear();
                                }
                              }),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Autocomplete<String>(
                        optionsBuilder: (value) {
                          final query = value.text.trim().toLowerCase();
                          final names = _catalogForSelectedCategory().map(
                            (e) => e.name,
                          );
                          if (query.isEmpty) return names;
                          return names.where(
                            (n) => n.toLowerCase().contains(query),
                          );
                        },
                        onSelected: (value) {
                          setState(() {
                            _title.text = value;
                          });
                          _triggerDebouncedPriceRefresh();
                        },
                        fieldViewBuilder:
                            (
                              context,
                              controller,
                              focusNode,
                              onFieldSubmitted,
                            ) {
                              controller.value = TextEditingValue(
                                text: _title.text,
                                selection: TextSelection.collapsed(
                                  offset: _title.text.length,
                                ),
                              );
                              return TextFormField(
                                controller: controller,
                                focusNode: focusNode,
                                decoration: InputDecoration(
                                  labelText: 'Produce Name (Catalog Search)',
                                  hintText: _category == 0
                                      ? 'Search e.g. Tomato, Carrot, Cabbage...'
                                      : 'Search e.g. Mango, Banana, Papaya...',
                                  prefixIcon: const Icon(Icons.search_rounded),
                                  suffixIcon: isCatalogMatch
                                      ? const Tooltip(
                                          message: 'Verified catalog item',
                                          child: Icon(
                                            Icons.fact_check_outlined,
                                            color: Color(0xFF1F7A4D),
                                            size: 20,
                                          ),
                                        )
                                      : null,
                                ),
                                validator: (v) => _required(v, 'product name'),
                                onChanged: (v) {
                                  setState(() {
                                    _title.text = v;
                                  });
                                  _triggerDebouncedPriceRefresh();
                                },
                              );
                            },
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String?>(
                        initialValue: _subType,
                        decoration: const InputDecoration(
                          labelText: 'Sub Type (Optional)',
                          prefixIcon: Icon(Icons.category_outlined),
                        ),
                        items: _subTypeItems(),
                        onChanged: (v) => setState(() => _subType = v),
                      ),
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: _isOrganic
                              ? const Color(0xFFF0FDF4)
                              : const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: _isOrganic
                                ? const Color(0xFF86EFAC)
                                : const Color(0xFFE2E8F0),
                          ),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                color: _isOrganic
                                    ? const Color(0xFFDCFCE7)
                                    : const Color(0xFFE2E8F0),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Icon(
                                _isOrganic
                                    ? Icons.verified_user_outlined
                                    : Icons.nature_outlined,
                                size: 19,
                                color: _isOrganic
                                    ? const Color(0xFF15803D)
                                    : const Color(0xFF64748B),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Organic Certification',
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700,
                                      color: Color(0xFF0F172A),
                                    ),
                                  ),
                                  Text(
                                    _isOrganic
                                        ? 'Certified Organic Produce'
                                        : 'Standard Farm / Retail Produce',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                      color: _isOrganic
                                          ? const Color(0xFF15803D)
                                          : const Color(0xFF64748B),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Switch.adaptive(
                              value: _isOrganic,
                              activeTrackColor: const Color(0xFF1F7A4D),
                              onChanged: _submitting
                                  ? null
                                  : (v) => setState(() => _isOrganic = v),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                // 4. Inventory & Freshness Card
                _ProductSectionCard(
                  icon: Icons.warehouse_outlined,
                  title: 'Inventory & Freshness',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            flex: 3,
                            child: TextFormField(
                              controller: _stock,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              decoration: const InputDecoration(
                                labelText: 'Available Stock',
                                prefixIcon: Icon(Icons.scale_outlined),
                              ),
                              validator: (v) =>
                                  _positiveNumber(v, 'stock quantity'),
                              onChanged: (v) {
                                setState(() {});
                                _triggerDebouncedPriceRefresh();
                              },
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            flex: 2,
                            child: DropdownButtonFormField<int>(
                              initialValue: _unit,
                              decoration: const InputDecoration(
                                labelText: 'Unit',
                                prefixIcon: Icon(Icons.straighten_outlined),
                              ),
                              items: const [
                                DropdownMenuItem(value: 0, child: Text('Kg')),
                                DropdownMenuItem(value: 1, child: Text('G')),
                                DropdownMenuItem(
                                  value: 2,
                                  child: Text('Litre'),
                                ),
                                DropdownMenuItem(value: 3, child: Text('Ml')),
                                DropdownMenuItem(
                                  value: 4,
                                  child: Text('Piece'),
                                ),
                                DropdownMenuItem(value: 5, child: Text('Pack')),
                              ],
                              onChanged: (v) {
                                setState(() => _unit = v ?? 0);
                                _triggerDebouncedPriceRefresh();
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      _DateSelectorCard(
                        icon: Icons.event_available_outlined,
                        label: 'Best Before / Expiry Date',
                        valueText: _formatDateLabel(
                          _expiryDate,
                          'Select expiry date (up to 30 days)',
                        ),
                        isSelected: _expiryDate != null,
                        isRequired: true,
                        badgeText: daysLeft != null
                            ? '$daysLeft ${daysLeft == 1 ? "day" : "days"} left'
                            : 'Required',
                        badgeColor: daysLeft == null
                            ? const Color(0xFFB45309)
                            : (daysLeft <= 2
                                  ? const Color(0xFFD97706)
                                  : const Color(0xFF15803D)),
                        onTap: _submitting
                            ? null
                            : () => _pickDate(expiry: true),
                      ),
                      const SizedBox(height: 10),
                      _DateSelectorCard(
                        icon: Icons.agriculture_outlined,
                        label: 'Harvest Date',
                        valueText: _formatDateLabel(
                          _harvestDate,
                          'Select harvest date (optional)',
                        ),
                        isSelected: _harvestDate != null,
                        isRequired: false,
                        badgeText: _harvestDate != null
                            ? 'Recorded'
                            : 'Optional',
                        badgeColor: _harvestDate != null
                            ? const Color(0xFF0F766E)
                            : const Color(0xFF64748B),
                        onTap: _submitting
                            ? null
                            : () => _pickDate(expiry: false),
                        onClear: _harvestDate == null
                            ? null
                            : () => setState(() => _harvestDate = null),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                // 5. Smart Pricing & Market Intelligence Card
                _ProductSectionCard(
                  icon: Icons.query_stats_rounded,
                  title: 'Smart Pricing & Market Intelligence',
                  trailing: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEAF6EE),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.hub_outlined,
                          size: 12,
                          color: Color(0xFF1F7A4D),
                        ),
                        SizedBox(width: 4),
                        Text(
                          'ML Engine',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF1F7A4D),
                          ),
                        ),
                      ],
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(13),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF0FDF4),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: const Color(0xFFBBF7D0)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Row(
                              children: [
                                Icon(
                                  Icons.analytics_outlined,
                                  size: 20,
                                  color: Color(0xFF15803D),
                                ),
                                SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'Market Intelligence Assistant',
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w800,
                                      color: Color(0xFF14532D),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            const Text(
                              'Calculates dynamic volume & clearance pricing based on your stock quantity and remaining shelf life.',
                              style: TextStyle(
                                fontSize: 12,
                                color: Color(0xFF166534),
                              ),
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Expanded(
                                  child: OutlinedButton.icon(
                                    onPressed: _optimizingPrice
                                        ? null
                                        : _optimizePriceWithAi,
                                    icon: _optimizingPrice
                                        ? const SizedBox(
                                            height: 14,
                                            width: 14,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                            ),
                                          )
                                        : const Icon(
                                            Icons.trending_up_rounded,
                                            size: 18,
                                          ),
                                    label: const Text(
                                      'Recommend Price',
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    style: OutlinedButton.styleFrom(
                                      backgroundColor: Colors.white,
                                      foregroundColor: const Color(0xFF15803D),
                                      side: const BorderSide(
                                        color: Color(0xFF86EFAC),
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 10,
                                        horizontal: 8,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: OutlinedButton.icon(
                                    onPressed: _checkingDemand
                                        ? null
                                        : _checkDemandOutlook,
                                    icon: _checkingDemand
                                        ? const SizedBox(
                                            height: 14,
                                            width: 14,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                            ),
                                          )
                                        : const Icon(
                                            Icons.bar_chart_rounded,
                                            size: 18,
                                          ),
                                    label: const Text(
                                      'Demand Outlook',
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    style: OutlinedButton.styleFrom(
                                      backgroundColor: Colors.white,
                                      foregroundColor: const Color(0xFF0F766E),
                                      side: const BorderSide(
                                        color: Color(0xFF99F6E4),
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 10,
                                        horizontal: 8,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            if (_suggestedPrice > 0) ...[
                              const SizedBox(height: 10),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: _isRecalculatingPrice
                                        ? const Color(0xFF93C5FD)
                                        : const Color(0xFF86EFAC),
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    if (_isRecalculatingPrice)
                                      const SizedBox(
                                        width: 14,
                                        height: 14,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: Color(0xFF2563EB),
                                        ),
                                      )
                                    else
                                      const Icon(
                                        Icons.insights_rounded,
                                        size: 16,
                                        color: Color(0xFF15803D),
                                      ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        _isRecalculatingPrice
                                            ? 'Recalculating dynamic volume pricing...'
                                            : 'Suggested: LKR ${_suggestedPrice.toStringAsFixed(2)}/$_currentUnitName (${_currentStockQty % 1 == 0 ? _currentStockQty.toInt() : _currentStockQty} $_currentUnitName)',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                          color: _isRecalculatingPrice
                                              ? const Color(0xFF1D4ED8)
                                              : const Color(0xFF166534),
                                        ),
                                      ),
                                    ),
                                    if (!_aiPriceApplied &&
                                        _price.text !=
                                            _suggestedPrice.toStringAsFixed(2))
                                      TextButton.icon(
                                        onPressed: _acceptSuggestion,
                                        icon: const Icon(
                                          Icons.check_rounded,
                                          size: 14,
                                        ),
                                        label: const Text(
                                          'Apply',
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                        style: TextButton.styleFrom(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 2,
                                          ),
                                          minimumSize: Size.zero,
                                          tapTargetSize:
                                              MaterialTapTargetSize.shrinkWrap,
                                          foregroundColor: const Color(
                                            0xFF15803D,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _price,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: InputDecoration(
                          labelText: 'Unit Price (LKR per $_currentUnitName)',
                          prefixIcon: const Icon(Icons.payments_outlined),
                          suffixIcon:
                              _suggestedPrice > 0 &&
                                  _price.text !=
                                      _suggestedPrice.toStringAsFixed(2)
                              ? TextButton.icon(
                                  onPressed: _acceptSuggestion,
                                  icon: const Icon(
                                    Icons.check_rounded,
                                    size: 16,
                                  ),
                                  label: const Text('Apply Suggested'),
                                  style: TextButton.styleFrom(
                                    foregroundColor: const Color(0xFF16A34A),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                    ),
                                  ),
                                )
                              : (_aiPriceApplied && _suggestedPrice > 0
                                    ? Container(
                                        margin: const EdgeInsets.only(
                                          right: 10,
                                        ),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFFDCFCE7),
                                          borderRadius: BorderRadius.circular(
                                            6,
                                          ),
                                        ),
                                        child: const Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(
                                              Icons.verified_outlined,
                                              size: 13,
                                              color: Color(0xFF15803D),
                                            ),
                                            SizedBox(width: 4),
                                            Text(
                                              'Market Optimized',
                                              style: TextStyle(
                                                fontSize: 11,
                                                fontWeight: FontWeight.w800,
                                                color: Color(0xFF15803D),
                                              ),
                                            ),
                                          ],
                                        ),
                                      )
                                    : null),
                        ),
                        validator: (v) => _positiveNumber(v, 'price'),
                        onChanged: (v) {
                          final parsed = double.tryParse(v.trim());
                          if (parsed == null ||
                              (parsed - _suggestedPrice).abs() > 0.01) {
                            _aiPriceApplied = false;
                          }
                          setState(() {});
                        },
                      ),
                      if (_liveLotRevenue > 0) ...[
                        const SizedBox(height: 10),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 9,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: const Color(0xFFE2E8F0)),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.account_balance_wallet_outlined,
                                size: 17,
                                color: Color(0xFF1F7A4D),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Estimated Total Lot Value (${_currentStockQty % 1 == 0 ? _currentStockQty.toInt() : _currentStockQty} $_currentUnitName)',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: Color(0xFF475569),
                                  ),
                                ),
                              ),
                              Text(
                                'LKR ${_liveLotRevenue.toStringAsFixed(2)}',
                                style: const TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w800,
                                  color: Color(0xFF0F172A),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                // 6. Product Description & Notes Card
                _ProductSectionCard(
                  icon: Icons.description_outlined,
                  title: 'Product Description & Notes',
                  child: TextFormField(
                    controller: _description,
                    decoration: const InputDecoration(
                      labelText: 'Describe freshness, farm origin, or grade...',
                      prefixIcon: Icon(Icons.notes_rounded),
                    ),
                    minLines: 2,
                    maxLines: 4,
                    validator: (v) => _required(v, 'description'),
                  ),
                ),
                const SizedBox(height: 16),

                // 7. Bottom Actions
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _submitting
                            ? null
                            : () => Navigator.of(context).pop(),
                        icon: const Icon(Icons.close_rounded, size: 18),
                        label: const Text('Cancel'),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      flex: 2,
                      child: FilledButton.icon(
                        onPressed: (_submitting || _uploadingMainImage)
                            ? null
                            : _submit,
                        icon: _submitting
                            ? const SizedBox(
                                height: 18,
                                width: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.publish_rounded, size: 19),
                        label: const Text(
                          'Publish Listing',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFF1F7A4D),
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ProductSectionCard extends StatelessWidget {
  const _ProductSectionCard({
    required this.icon,
    required this.title,
    required this.child,
    this.trailing,
  });

  final IconData icon;
  final String title;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0A0F172A),
            blurRadius: 8,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: const Color(0xFFEAF6EE),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, size: 17, color: const Color(0xFF1F7A4D)),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF0F172A),
                  ),
                ),
              ),
              ?trailing,
            ],
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}

class _CategoryChoiceCard extends StatelessWidget {
  const _CategoryChoiceCard({
    required this.label,
    required this.subtitle,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final String subtitle;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Ink(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFFEAF6EE) : const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? const Color(0xFF1F7A4D) : const Color(0xFFE2E8F0),
            width: selected ? 1.5 : 1.0,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: selected
                    ? const Color(0xFF1F7A4D)
                    : const Color(0xFFE2E8F0),
                borderRadius: BorderRadius.circular(9),
              ),
              child: Icon(
                icon,
                size: 18,
                color: selected ? Colors.white : const Color(0xFF475569),
              ),
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: selected
                          ? const Color(0xFF14532D)
                          : const Color(0xFF0F172A),
                    ),
                  ),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                      color: selected
                          ? const Color(0xFF166534)
                          : const Color(0xFF64748B),
                    ),
                  ),
                ],
              ),
            ),
            if (selected)
              const Icon(
                Icons.check_circle_rounded,
                size: 17,
                color: Color(0xFF1F7A4D),
              ),
          ],
        ),
      ),
    );
  }
}

class _DateSelectorCard extends StatelessWidget {
  const _DateSelectorCard({
    required this.icon,
    required this.label,
    required this.valueText,
    required this.isSelected,
    required this.isRequired,
    required this.badgeText,
    required this.badgeColor,
    required this.onTap,
    this.onClear,
  });

  final IconData icon;
  final String label;
  final String valueText;
  final bool isSelected;
  final bool isRequired;
  final String badgeText;
  final Color badgeColor;
  final VoidCallback? onTap;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Ink(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
        decoration: BoxDecoration(
          color: isSelected
              ? const Color(0xFFF8FAFC)
              : (isRequired
                    ? const Color(0xFFFFFBEB)
                    : const Color(0xFFF8FAFC)),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected
                ? const Color(0xFFCBD5E1)
                : (isRequired
                      ? const Color(0xFFFCD34D)
                      : const Color(0xFFE2E8F0)),
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: isSelected
                    ? const Color(0xFFEAF6EE)
                    : (isRequired
                          ? const Color(0xFFFEF3C7)
                          : const Color(0xFFE2E8F0)),
                borderRadius: BorderRadius.circular(9),
              ),
              child: Icon(
                icon,
                size: 18,
                color: isSelected
                    ? const Color(0xFF1F7A4D)
                    : (isRequired
                          ? const Color(0xFFB45309)
                          : const Color(0xFF64748B)),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF64748B),
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    valueText,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: isSelected
                          ? FontWeight.w800
                          : FontWeight.w600,
                      color: isSelected
                          ? const Color(0xFF0F172A)
                          : const Color(0xFF475569),
                    ),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: badgeColor.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                badgeText,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: badgeColor,
                ),
              ),
            ),
            if (onClear != null) ...[
              const SizedBox(width: 4),
              InkWell(
                onTap: onClear,
                borderRadius: BorderRadius.circular(999),
                child: const Padding(
                  padding: EdgeInsets.all(4),
                  child: Icon(
                    Icons.clear_rounded,
                    size: 16,
                    color: Color(0xFF64748B),
                  ),
                ),
              ),
            ],
          ],
        ),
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
    final resolvedUrl = BackendImageUploadService.resolveMediaUrl(imageUrl);
    final hasImage = resolvedUrl.isNotEmpty;
    return InkWell(
      onTap: loading ? null : onPick,
      borderRadius: BorderRadius.circular(14),
      child: Ink(
        height: 152,
        decoration: BoxDecoration(
          border: Border.all(
            color: hasImage
                ? const Color(0xFFB7E4C7)
                : const Color(0xFFCBD5E1),
          ),
          borderRadius: BorderRadius.circular(14),
          color: const Color(0xFFF8FAFC),
        ),
        child: loading
            ? const Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircularProgressIndicator(color: Color(0xFF1F7A4D)),
                    SizedBox(height: 10),
                    Text(
                      'Verifying & uploading produce image...',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF475569),
                      ),
                    ),
                  ],
                ),
              )
            : !hasImage
            ? Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 46,
                      height: 46,
                      decoration: const BoxDecoration(
                        color: Color(0xFFEAF6EE),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.cloud_upload_outlined,
                        color: Color(0xFF1F7A4D),
                        size: 24,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Upload Primary Produce Photo',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                    const SizedBox(height: 2),
                    const Text(
                      'JPG or PNG • Automated Produce Verification',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF64748B),
                      ),
                    ),
                  ],
                ),
              )
            : Stack(
                fit: StackFit.expand,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(13),
                    child: Image.network(
                      resolvedUrl,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => const Center(
                        child: Icon(
                          Icons.broken_image_outlined,
                          color: Color(0xFF64748B),
                          size: 32,
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    top: 8,
                    left: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xD90F172A),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.check_circle_outline_rounded,
                            size: 13,
                            color: Color(0xFF86EFAC),
                          ),
                          SizedBox(width: 5),
                          Text(
                            'Primary Listing Photo',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Positioned(
                    top: 8,
                    right: 8,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton.filledTonal(
                          onPressed: onPick,
                          tooltip: 'Replace image',
                          icon: const Icon(
                            Icons.cameraswitch_outlined,
                            size: 18,
                          ),
                        ),
                        if (onRemove != null) ...[
                          const SizedBox(width: 6),
                          IconButton.filledTonal(
                            onPressed: onRemove,
                            tooltip: 'Remove image',
                            icon: const Icon(
                              Icons.delete_outline_rounded,
                              size: 18,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}
