// ignore_for_file: use_build_context_synchronously

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../../../../../core/network/api_error_formatter.dart';
import 'package:image_picker/image_picker.dart';
import 'package:google_mlkit_image_labeling/google_mlkit_image_labeling.dart';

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
    if (stockQty <= 0 || (_unit != 0 && stockQty < 1) || (_unit == 0 && stockQty < 0.5)) {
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

  Future<void> _optimizePriceWithAi() => _fetchPriceRecommendation(silent: false);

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
    final expiryDay = DateTime(_expiryDate!.year, _expiryDate!.month, _expiryDate!.day);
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
          currentPrice: null, // Avoid polluting ML lag regression features with draft inputs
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
        _marketMin = _unit == 1 ? double.parse((rec.minPriceLkr / 1000.0).toStringAsFixed(2)) : rec.minPriceLkr;
        _marketMax = _unit == 1 ? double.parse((rec.maxPriceLkr / 1000.0).toStringAsFixed(2)) : rec.maxPriceLkr;
        _benchmarkPrice = rec.baseBenchmarkPriceLkr ?? rec.latestObservedPriceLkr;
        if (_unit == 1) {
          _benchmarkPrice = double.parse((_benchmarkPrice / 1000.0).toStringAsFixed(2));
        }
        _trendPct = rec.priceTrendPct;
        _priceUnit = _unit == 1 ? 'LKR per g' : rec.unit;
        _modelName = rec.modelName;
        _confidence = 'High';
        _lotStock = stockQty;
        _lotDaysLeft = daysLeft;
        _lotRevenue = rec.estimatedLotRevenueLkr ?? (_suggestedPrice * _lotStock);

        if (_aiPriceApplied) {
          _price.text = _suggestedPrice.toStringAsFixed(2);
        }
      } else {
        // Fallback calculation if offline or server unreachable
        final base = _unit == 1 ? 0.15 : 150.0;
        final qty = normalizedStock > 0 ? normalizedStock : 1.0;
        double discount = 0.12;
        if (qty > 50) {
          discount = 0.20;
        } else if (qty > 20) {
          discount = 0.15;
        }
        double calculated = double.parse((base * (1.0 - discount)).toStringAsFixed(2));
        _suggestedPrice = calculated;
        _marketMin = double.parse((_suggestedPrice * 0.90).toStringAsFixed(2));
        _marketMax = double.parse((_suggestedPrice * 1.10).toStringAsFixed(2));
        _benchmarkPrice = base;
        _trendPct = 0.0;
        _priceUnit = 'LKR per $_currentUnitName';
        _modelName = 'AI Price Model';
        _confidence = 'Medium';
        _lotStock = stockQty;
        _lotDaysLeft = daysLeft;
        _lotRevenue = double.parse((_suggestedPrice * stockQty).toStringAsFixed(2));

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
            SnackBar(content: Text('Price recommendation failed: ${ApiErrorFormatter.format(e)}')),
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
                    color: Color(0xFFE8F5E9),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.auto_graph_rounded,
                    color: Color(0xFF2E7D32),
                    size: 24,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'AI Price Recommendation',
                        style: TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        _modelName,
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey.shade600,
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
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F8E9),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFC8E6C9)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.inventory_2_outlined, size: 18, color: Color(0xFF2E7D32)),
                    const SizedBox(width: 8),
                    Text(
                      'Lot: ${_lotStock % 1 == 0 ? _lotStock.toInt() : _lotStock} ${_unit == 0 ? "kg" : (_unit == 1 ? "g" : "units")}',
                      style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: Color(0xFF1B5E20)),
                    ),
                    if (_lotDaysLeft != null && _lotDaysLeft! >= 0) ...[
                      const Spacer(),
                      const Icon(Icons.timer_outlined, size: 18, color: Color(0xFF2E7D32)),
                      const SizedBox(width: 6),
                      Text(
                        '$_lotDaysLeft days left',
                        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: Color(0xFF1B5E20)),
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
                color: Colors.grey.shade50,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.grey.shade200),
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
                            'Recommended Price',
                            style: TextStyle(
                              color: Colors.black54,
                              fontSize: 14,
                            ),
                          ),
                          Text(
                            _priceUnit,
                            style: const TextStyle(
                              color: Colors.black45,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                      Text(
                        'Rs ${_suggestedPrice.toStringAsFixed(2)}',
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF16A34A),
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
                                color: Colors.black54,
                                fontSize: 13,
                              ),
                            ),
                            Text(
                              '(${_lotStock % 1 == 0 ? _lotStock.toInt() : _lotStock} × Rs ${_suggestedPrice.toStringAsFixed(2)})',
                              style: const TextStyle(
                                color: Colors.black45,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                        Text(
                          'Rs ${_lotRevenue.toStringAsFixed(2)}',
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF2E7D32),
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
                        style: TextStyle(fontSize: 13, color: Colors.black87),
                      ),
                      Text(
                        'Rs ${_marketMin.toStringAsFixed(2)} - Rs ${_marketMax.toStringAsFixed(2)}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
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
                          style: TextStyle(fontSize: 13, color: Colors.black87),
                        ),
                        Text(
                          'LKR ${_benchmarkPrice.toStringAsFixed(2)}',
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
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
                        style: TextStyle(fontSize: 13, color: Colors.black87),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: _trendPct >= 0
                              ? Colors.green.shade50
                              : Colors.red.shade50,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              _trendPct >= 0
                                  ? Icons.trending_up
                                  : Icons.trending_down,
                              size: 14,
                              color: _trendPct >= 0
                                  ? Colors.green.shade700
                                  : Colors.red.shade700,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              '${_trendPct.toStringAsFixed(1)}%',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: _trendPct >= 0
                                    ? Colors.green.shade700
                                    : Colors.red.shade700,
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
                          style: TextStyle(fontSize: 13, color: Colors.black87),
                        ),
                        Text(
                          _confidence,
                          style: TextStyle(
                            fontSize: 13,
                            color: Colors.green.shade700,
                            fontWeight: FontWeight.w600,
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
                    icon: const Icon(Icons.check, size: 18),
                    label: const Text(
                      'Apply Price',
                      style: TextStyle(fontSize: 15),
                    ),
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF16A34A),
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
                      decoration: BoxDecoration(
                        color: Colors.teal.shade50,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.insights_outlined,
                        color: Colors.teal,
                      ),
                    ),
                    const SizedBox(width: 16),
                    const Expanded(
                      child: Text(
                        'Demand Outlook',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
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
                        ? Colors.green.shade50
                        : Colors.orange.shade50,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: isHighDemand
                          ? Colors.green.shade200
                          : Colors.orange.shade200,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        isHighDemand ? Icons.trending_up : Icons.trending_flat,
                        color: isHighDemand
                            ? Colors.green.shade700
                            : Colors.orange.shade700,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Current Outlook is ${result?.demandOutlook}',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: isHighDemand
                                ? Colors.green.shade700
                                : Colors.orange.shade700,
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
        Text(label, style: const TextStyle(color: Colors.black54)),
        const SizedBox(width: 16),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(fontWeight: FontWeight.w600),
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
          'Applied AI price: LKR ${_suggestedPrice.toStringAsFixed(2)}/$_currentUnitName',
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
      const DropdownMenuItem<String?>(value: null, child: Text('Not selected')),
      ...options.map(
        (option) =>
            DropdownMenuItem<String?>(value: option, child: Text(option)),
      ),
    ];
  }

  Widget _buildSectionHeader(String title, ThemeData theme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Divider(thickness: 1.5, color: Color(0xFFE2E8F0)),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 12.0),
          child: Text(
            title,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
            textAlign: TextAlign.center,
          ),
        ),
        const Divider(thickness: 1.5, color: Color(0xFFE2E8F0)),
        const SizedBox(height: AppSpacing.sm),
      ],
    );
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
                const Divider(thickness: 1.5, color: Color(0xFFE2E8F0)),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8.0),
                  child: Text(
                    'Add New Product',
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
                const Divider(thickness: 1.5, color: Color(0xFFE2E8F0)),
                const SizedBox(height: AppSpacing.md),

                _buildSectionHeader('Product Images', theme),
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
                  duration: const Duration(milliseconds: 300),
                  transitionBuilder: (child, animation) => SizeTransition(
                    sizeFactor: CurvedAnimation(parent: animation, curve: Curves.easeOut),
                    child: FadeTransition(opacity: animation, child: child),
                  ),
                  child: _imageRejected
                      ? Container(
                          key: const ValueKey('reject_banner'),
                          margin: const EdgeInsets.only(top: 10),
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFEBEE),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.warning_amber_rounded, color: Color(0xFFE53935), size: 20),
                              const SizedBox(width: 10),
                              const Expanded(
                                child: Text(
                                  'Only fruit or vegetable photos are allowed.',
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: Color(0xFFB71C1C),
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                              GestureDetector(
                                onTap: () => setState(() => _imageRejected = false),
                                child: const Icon(Icons.close_rounded, color: Color(0xFFE53935), size: 18),
                              ),
                            ],
                          ),
                        )
                      : const SizedBox.shrink(key: ValueKey('no_banner')),
                ),
                const SizedBox(height: AppSpacing.md),

                _buildSectionHeader('Product Information', theme),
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
                    final names = _catalogForSelectedCategory().map(
                      (e) => e.name,
                    );
                    if (query.isEmpty) return names;
                    return names.where((n) => n.toLowerCase().contains(query));
                  },
                  onSelected: (value) {
                    _title.text = value;
                    _triggerDebouncedPriceRefresh();
                  },
                  fieldViewBuilder:
                      (context, controller, focusNode, onFieldSubmitted) {
                        controller.value = TextEditingValue(
                          text: _title.text,
                          selection: TextSelection.collapsed(
                            offset: _title.text.length,
                          ),
                        );
                        return TextFormField(
                          controller: controller,
                          focusNode: focusNode,
                          decoration: const InputDecoration(
                            labelText: 'Product Name',
                            prefixIcon: Icon(Icons.sell_outlined),
                          ),
                          validator: (v) => _required(v, 'product name'),
                          onChanged: (v) {
                            _title.text = v;
                            _triggerDebouncedPriceRefresh();
                          },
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
                SwitchListTile(
                  value: _isOrganic,
                  onChanged: _submitting
                      ? null
                      : (v) => setState(() => _isOrganic = v),
                  title: const Text(
                    'Organic Product',
                    style: TextStyle(fontSize: 14),
                  ),
                  subtitle: Text(
                    _isOrganic ? 'Certified Organic' : 'Not Certified',
                    style: TextStyle(fontSize: 12),
                  ),
                  contentPadding: EdgeInsets.zero,
                ),
                const SizedBox(height: AppSpacing.md),

                _buildSectionHeader('Inventory & Freshness', theme),
                Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: TextFormField(
                        controller: _stock,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: const InputDecoration(
                          labelText: 'Available Stock',
                          prefixIcon: Icon(Icons.warehouse_outlined),
                        ),
                        validator: (v) => _positiveNumber(v, 'stock quantity'),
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
                          DropdownMenuItem(value: 2, child: Text('Litre')),
                          DropdownMenuItem(value: 3, child: Text('Ml')),
                          DropdownMenuItem(value: 4, child: Text('Piece')),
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
                const SizedBox(height: AppSpacing.sm),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _submitting
                            ? null
                            : () => _pickDate(expiry: true),
                        icon: const Icon(Icons.event_outlined),
                        label: Text(
                          _expiryDate != null
                              ? 'Best Before: ${_formatDateLabel(_expiryDate, "")} (${_expiryDate!.difference(DateTime(DateTime.now().year, DateTime.now().month, DateTime.now().day)).inDays}d left)'
                              : 'Best Before / Expiry (Required)',
                        ),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: _expiryDate != null ? const Color(0xFF1E293B) : const Color(0xFFB45309),
                          side: BorderSide(
                            color: _expiryDate != null ? const Color(0xFFCBD5E1) : const Color(0xFFF59E0B),
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 12),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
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
                        onPressed: _submitting
                            ? null
                            : () => _pickDate(expiry: false),
                        icon: const Icon(Icons.agriculture_outlined),
                        label: Text(
                          _formatDateLabel(
                            _harvestDate,
                            'Harvest Date (Optional)',
                          ),
                        ),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFF475569),
                          padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 12),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),

                _buildSectionHeader('Smart Pricing & Market Intelligence', theme),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF0FDF4),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFFBBF7D0)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: const [
                          Icon(Icons.auto_awesome, size: 20, color: Color(0xFF15803D)),
                          SizedBox(width: 8),
                          Text(
                            'AI Market Assistant',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF15803D),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Calculates dynamic volume & clearance pricing based on your stock and expiry.',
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
                              onPressed: _optimizingPrice ? null : _optimizePriceWithAi,
                              icon: _optimizingPrice
                                  ? const SizedBox(
                                      height: 14,
                                      width: 14,
                                      child: CircularProgressIndicator(strokeWidth: 2),
                                    )
                                  : const Icon(Icons.payments_outlined, size: 18),
                              label: const Text('Recommend Price', style: TextStyle(fontSize: 13)),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: const Color(0xFF15803D),
                                side: const BorderSide(color: Color(0xFF86EFAC)),
                                padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: _checkingDemand ? null : _checkDemandOutlook,
                              icon: _checkingDemand
                                  ? const SizedBox(
                                      height: 14,
                                      width: 14,
                                      child: CircularProgressIndicator(strokeWidth: 2),
                                    )
                                  : const Icon(Icons.insights_outlined, size: 18),
                              label: const Text('Demand Outlook', style: TextStyle(fontSize: 13)),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: const Color(0xFF0F766E),
                                side: const BorderSide(color: Color(0xFF99F6E4)),
                                padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (_suggestedPrice > 0) ...[
                        const SizedBox(height: 10),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(8),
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
                                  Icons.auto_awesome,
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
                                    fontWeight: FontWeight.w600,
                                    color: _isRecalculatingPrice
                                        ? const Color(0xFF1D4ED8)
                                        : const Color(0xFF166534),
                                  ),
                                ),
                              ),
                              if (!_aiPriceApplied &&
                                  _price.text != _suggestedPrice.toStringAsFixed(2))
                                TextButton(
                                  onPressed: _acceptSuggestion,
                                  style: TextButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                    minimumSize: Size.zero,
                                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                    foregroundColor: const Color(0xFF15803D),
                                  ),
                                  child: const Text(
                                    'Apply',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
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
                const SizedBox(height: AppSpacing.sm),

                TextFormField(
                  controller: _price,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: InputDecoration(
                    labelText: 'Price (LKR per $_currentUnitName)',
                    prefixIcon: const Icon(Icons.price_change_outlined),
                    helperText: _liveLotRevenue > 0
                        ? 'Total Lot Value: LKR ${_liveLotRevenue.toStringAsFixed(2)}${_suggestedPrice > 0 ? ' • Benchmark: LKR ${_suggestedPrice.toStringAsFixed(2)}' : ''}'
                        : (_suggestedPrice > 0
                            ? 'AI Benchmark: LKR ${_suggestedPrice.toStringAsFixed(2)}/$_currentUnitName'
                            : null),
                    suffixIcon: _suggestedPrice > 0 &&
                            _price.text != _suggestedPrice.toStringAsFixed(2)
                        ? TextButton.icon(
                            onPressed: _acceptSuggestion,
                            icon: const Icon(Icons.check, size: 16),
                            label: const Text('Apply AI'),
                            style: TextButton.styleFrom(
                              foregroundColor: const Color(0xFF16A34A),
                              padding: const EdgeInsets.symmetric(horizontal: 8),
                            ),
                          )
                        : (_aiPriceApplied && _suggestedPrice > 0
                            ? Container(
                                margin: const EdgeInsets.only(right: 12),
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFDCFCE7),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: const Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.auto_awesome, size: 12, color: Color(0xFF16A34A)),
                                    SizedBox(width: 4),
                                    Text(
                                      'AI Volume Price',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold,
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
                const SizedBox(height: AppSpacing.md),

                _buildSectionHeader('Description', theme),
                TextFormField(
                  controller: _description,
                  decoration: const InputDecoration(
                    labelText: 'Describe your product...',
                    prefixIcon: Icon(Icons.description_outlined),
                  ),
                  minLines: 2,
                  maxLines: 4,
                  validator: (v) => _required(v, 'description'),
                ),
                const SizedBox(height: AppSpacing.sm),

                const SizedBox(height: AppSpacing.lg),
                const Divider(thickness: 1.5, color: Color(0xFFE2E8F0)),
                const SizedBox(height: AppSpacing.sm),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: _submitting
                            ? null
                            : () => Navigator.of(context).pop(),
                        child: const Text('Cancel'),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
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
                                ),
                              )
                            : const Icon(Icons.publish_outlined),
                        label: const Text('Publish Product'),
                      ),
                    ),
                  ],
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
                            Text('+ Add Photos (up to 5)'),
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
