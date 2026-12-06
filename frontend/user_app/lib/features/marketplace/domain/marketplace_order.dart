enum MarketplaceOrderStatus {
  pending('Pending'),
  accepted('Accepted'),
  rejected('Rejected'),
  completed('Completed'),
  dispatched('Dispatched'),
  delivered('Delivered'),
  readyForPickup('Ready for pickup'),
  pickedUp('Picked up'),
  pendingSellerConfirmation('Pending seller confirmation'),
  sellerConfirmed('Seller confirmed'),
  cancelled('Cancelled');

  const MarketplaceOrderStatus(this.label);
  final String label;

  static MarketplaceOrderStatus fromJson(dynamic value) {
    if (value is num) {
      final idx = value.toInt();
      if (idx >= 0 && idx < MarketplaceOrderStatus.values.length) {
        return MarketplaceOrderStatus.values[idx];
      }
    }
    if (value is String) {
      final normalized = value.trim().toLowerCase();
      if (normalized == 'cancelled' || normalized == 'canceled') {
        return MarketplaceOrderStatus.cancelled;
      }
      for (final status in MarketplaceOrderStatus.values) {
        if (status.name.toLowerCase() == normalized) return status;
      }
    }
    return MarketplaceOrderStatus.pending;
  }
}

enum MarketplaceOrderFulfillmentType {
  delivery('Delivery'),
  pickup('Pickup');

  const MarketplaceOrderFulfillmentType(this.label);
  final String label;

  static MarketplaceOrderFulfillmentType fromJson(dynamic value) {
    if (value is num) {
      final idx = value.toInt();
      if (idx >= 0 && idx < MarketplaceOrderFulfillmentType.values.length) {
        return MarketplaceOrderFulfillmentType.values[idx];
      }
    }
    if (value is String) {
      final normalized = value.trim().toLowerCase();
      for (final item in MarketplaceOrderFulfillmentType.values) {
        if (item.name.toLowerCase() == normalized) return item;
      }
    }
    return MarketplaceOrderFulfillmentType.pickup;
  }
}

enum MarketplaceDeliveryStatus {
  none('None'),
  pendingAssignment('Pending assignment'),
  assigned('Assigned'),
  pickedUp('Picked up'),
  delivered('Delivered'),
  cancelled('Cancelled'),
  searchingDriver('Searching driver'),
  driverNotAvailable('Driver not available');

  const MarketplaceDeliveryStatus(this.label);
  final String label;

  static MarketplaceDeliveryStatus fromJson(dynamic value) {
    if (value is num) {
      final idx = value.toInt();
      if (idx >= 0 && idx < MarketplaceDeliveryStatus.values.length) {
        return MarketplaceDeliveryStatus.values[idx];
      }
    }
    if (value is String) {
      final normalized = value.trim().toLowerCase();
      if (normalized == 'cancelled' || normalized == 'canceled') {
        return MarketplaceDeliveryStatus.cancelled;
      }
      for (final item in MarketplaceDeliveryStatus.values) {
        if (item.name.toLowerCase() == normalized) return item;
      }
    }
    return MarketplaceDeliveryStatus.none;
  }
}

class MarketplaceOrder {
  const MarketplaceOrder({
    required this.id,
    required this.sellerStoreName,
    required this.createdAt,
    required this.totalAmount,
    required this.status,
    required this.fulfillmentType,
    required this.deliveryStatus,
    required this.itemCount,
    required this.items,
    this.sellerStoreRating,
    this.sellerStreetAddress,
    this.sellerCity,
    this.sellerPhone,
    this.paymentMethod = 'CashOnDelivery',
    this.paymentStatus = 'NotRequired',
    this.produceSubtotal,
    this.isPrepaidOnline = false,
    this.isSettled = false,
    this.payHerePaymentId,
    this.assignedDriverName,
    this.assignedDriverPhone,
    this.driverRating,
    this.deliveryFee,
    this.updatedAt,
    this.completedAt,
    this.requiresAdminReview = false,
    this.adminReviewReason,
    this.contactPhone,
    this.deliveryStreet,
    this.deliveryCity,
    this.deliveryDistrict,
    this.rejectionReason,
  });

  final String id;
  final String sellerStoreName;
  final DateTime createdAt;
  final double totalAmount;
  final MarketplaceOrderStatus status;
  final MarketplaceOrderFulfillmentType fulfillmentType;
  final MarketplaceDeliveryStatus deliveryStatus;
  final int itemCount;
  final List<MarketplaceOrderItem> items;
  final double? sellerStoreRating;
  final String? sellerStreetAddress;
  final String? sellerCity;
  final String? sellerPhone;
  final String paymentMethod;
  final String paymentStatus;
  final double? produceSubtotal;
  final bool isPrepaidOnline;
  final bool isSettled;
  final String? payHerePaymentId;
  final String? assignedDriverName;
  final String? assignedDriverPhone;
  final double? driverRating;
  final double? deliveryFee;
  final DateTime? updatedAt;
  final DateTime? completedAt;
  final bool requiresAdminReview;
  final String? adminReviewReason;
  final String? contactPhone;
  final String? deliveryStreet;
  final String? deliveryCity;
  final String? deliveryDistrict;
  final String? rejectionReason;

  bool get canCancel {
    if (status == MarketplaceOrderStatus.pending ||
        status == MarketplaceOrderStatus.pendingSellerConfirmation) {
      return true;
    }
    if (status == MarketplaceOrderStatus.sellerConfirmed &&
        deliveryStatus == MarketplaceDeliveryStatus.driverNotAvailable &&
        (assignedDriverName == null || assignedDriverName!.trim().isEmpty)) {
      return true;
    }
    return false;
  }

  bool get isOnlinePayment {
    final lower = paymentMethod.trim().toLowerCase();
    return lower == 'onlinepayhere' || lower == 'payhere' || lower == 'online';
  }

  bool get isAwaitingOnlinePayment {
    if (!isOnlinePayment) return false;
    final st = paymentStatus.trim().toLowerCase();
    return (st == 'pending' || st == 'failed') &&
        status != MarketplaceOrderStatus.cancelled &&
        status != MarketplaceOrderStatus.rejected;
  }

  String get formattedPaymentMethod {
    final lower = paymentMethod.trim().toLowerCase();
    if (lower.isEmpty ||
        lower == 'cashondelivery' ||
        lower == 'cod' ||
        lower == 'cash on delivery') {
      return 'Cash on Delivery';
    }
    if (lower == 'onlinepayhere' || lower == 'payhere' || lower == 'online') {
      return 'Online Payment (PayHere)';
    }
    return paymentMethod;
  }

  factory MarketplaceOrder.fromJson(Map<String, dynamic> json) {
    final id = _string(json['id']);
    final storeName = _string(json['sellerStoreName']);
    final createdAt =
        DateTime.tryParse(_string(json['createdAt'])) ?? DateTime.now();
    final totalAmount = _num(json['totalAmount']);

    final status = MarketplaceOrderStatus.fromJson(json['status']);
    final fulfillment = MarketplaceOrderFulfillmentType.fromJson(
      json['fulfillmentType'],
    );
    final deliveryStatus = MarketplaceDeliveryStatus.fromJson(
      json['deliveryStatus'],
    );

    final rawItems = json['items'];
    final parsedItems = <MarketplaceOrderItem>[];
    var itemCount = 0;
    if (rawItems is List) {
      for (final it in rawItems) {
        if (it is Map) {
          final map = Map<String, dynamic>.from(it);
          final item = MarketplaceOrderItem.fromJson(map);
          parsedItems.add(item);
          itemCount += item.quantity;
        }
      }
    }

    return MarketplaceOrder(
      id: id,
      sellerStoreName: storeName.isEmpty ? 'Store' : storeName,
      createdAt: createdAt,
      totalAmount: totalAmount,
      status: status,
      fulfillmentType: fulfillment,
      deliveryStatus: deliveryStatus,
      itemCount: itemCount,
      items: parsedItems,
      sellerStoreRating: _nullableNum(
        json['sellerStoreRating'] ??
            json['storeRating'] ??
            json['averageRating'],
      ),
      sellerStreetAddress: _nullableString(json['sellerStreetAddress']),
      sellerCity: _nullableString(json['sellerCity']),
      sellerPhone: _nullableString(json['sellerPhone']),
      paymentMethod:
          _nullableString(json['paymentMethod']) ?? 'CashOnDelivery',
      paymentStatus:
          _nullableString(json['paymentStatus']) ?? 'NotRequired',
      produceSubtotal: _nullableNum(json['produceSubtotal']),
      isPrepaidOnline: json['isPrepaidOnline'] == true,
      isSettled: json['isSettled'] == true,
      payHerePaymentId: _nullableString(json['payHerePaymentId']),
      assignedDriverName: _nullableString(json['assignedDriverName']),
      assignedDriverPhone: _nullableString(json['assignedDriverPhone']),
      driverRating: _nullableNum(json['driverRating']),
      deliveryFee: _nullableNum(json['deliveryFee']),
      updatedAt: DateTime.tryParse(_string(json['updatedAt'])),
      completedAt: DateTime.tryParse(_string(json['completedAt'])),
      requiresAdminReview: json['requiresAdminReview'] == true,
      adminReviewReason: _nullableString(json['adminReviewReason']),
      contactPhone: _nullableString(json['contactPhone']),
      deliveryStreet: _nullableString(json['deliveryStreet']),
      deliveryCity: _nullableString(json['deliveryCity']),
      deliveryDistrict: _nullableString(json['deliveryDistrict']),
      rejectionReason: _nullableString(
        json['rejectionReason'] ?? json['RejectionReason'],
      ),
    );
  }

  static double _num(dynamic value) {
    if (value is double) return value;
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value) ?? 0;
    return 0;
  }

  static String _string(dynamic value) {
    if (value == null) return '';
    return value.toString();
  }

  static String? _nullableString(dynamic value) {
    if (value == null) return null;
    final text = value.toString().trim();
    return text.isEmpty ? null : text;
  }

  static double? _nullableNum(dynamic value) {
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value);
    return null;
  }
}

class MarketplaceOrderItem {
  const MarketplaceOrderItem({
    required this.produceId,
    required this.title,
    required this.quantity,
    this.unitPrice,
  });

  final String produceId;
  final String title;
  final int quantity;
  final double? unitPrice;

  factory MarketplaceOrderItem.fromJson(Map<String, dynamic> json) {
    final rawId = json['produceId'] ?? json['productId'] ?? json['id'];
    final rawTitle = json['title'] ?? json['produceTitle'] ?? json['name'];
    final rawQty = json['quantity'];
    final rawUnitPrice =
        json['unitPrice'] ?? json['effectivePrice'] ?? json['price'];
    final id = rawId == null ? '' : rawId.toString();
    final title = (rawTitle == null ? 'Item' : rawTitle.toString()).trim();

    var qty = 0;
    if (rawQty is int) {
      qty = rawQty;
    } else if (rawQty is num) {
      qty = rawQty.toInt();
    } else if (rawQty is String) {
      qty = int.tryParse(rawQty) ?? 0;
    }

    double? unitPrice;
    if (rawUnitPrice is num) {
      unitPrice = rawUnitPrice.toDouble();
    } else if (rawUnitPrice is String) {
      unitPrice = double.tryParse(rawUnitPrice);
    }

    return MarketplaceOrderItem(
      produceId: id,
      title: title.isEmpty ? 'Item' : title,
      quantity: qty < 0 ? 0 : qty,
      unitPrice: unitPrice,
    );
  }
}

class MarketplaceProductReview {
  const MarketplaceProductReview({
    required this.id,
    required this.produceId,
    required this.userId,
    required this.userName,
    required this.rating,
    required this.comment,
    required this.createdAt,
  });

  final String id;
  final String produceId;
  final String userId;
  final String userName;
  final int rating;
  final String comment;
  final DateTime createdAt;

  factory MarketplaceProductReview.fromJson(Map<String, dynamic> json) {
    final rawRating = json['rating'] ?? json['Rating'];
    var rating = 5;
    if (rawRating is num) {
      rating = rawRating.round().clamp(1, 5);
    } else if (rawRating is String) {
      rating = (int.tryParse(rawRating) ?? 5).clamp(1, 5);
    }

    final rawName = (json['userName'] ??
            json['UserName'] ??
            json['reviewerName'] ??
            json['ReviewerName'] ??
            json['buyerName'] ??
            (json['user'] is Map ? json['user']['name'] : null) ??
            (json['User'] is Map ? json['User']['Name'] : null) ??
            'Verified Buyer')
        .toString()
        .trim();

    return MarketplaceProductReview(
      id: (json['id'] ?? '').toString(),
      produceId: (json['produceId'] ?? '').toString(),
      userId: (json['userId'] ?? '').toString(),
      userName: rawName.isEmpty ? 'Verified Buyer' : rawName,
      rating: rating,
      comment: (json['comment'] ?? '').toString().trim(),
      createdAt:
          DateTime.tryParse((json['createdAt'] ?? '').toString()) ??
          DateTime.now(),
    );
  }
}
