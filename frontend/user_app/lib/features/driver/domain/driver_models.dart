enum DriverDeliveryStatus {
  none('None'),
  pendingAssignment('PendingAssignment'),
  assigned('Assigned'),
  pickedUp('PickedUp'),
  delivered('Delivered'),
  cancelled('Cancelled'),
  searchingDriver('SearchingDriver'),
  driverNotAvailable('DriverNotAvailable');

  const DriverDeliveryStatus(this.apiValue);
  final String apiValue;

  String get label {
    switch (this) {
      case DriverDeliveryStatus.none:
        return 'None';
      case DriverDeliveryStatus.pendingAssignment:
        return 'Pending assignment';
      case DriverDeliveryStatus.assigned:
        return 'Assigned';
      case DriverDeliveryStatus.pickedUp:
        return 'Picked up';
      case DriverDeliveryStatus.delivered:
        return 'Delivered';
      case DriverDeliveryStatus.cancelled:
        return 'Cancelled';
      case DriverDeliveryStatus.searchingDriver:
        return 'Searching driver';
      case DriverDeliveryStatus.driverNotAvailable:
        return 'No driver available';
    }
  }

  static DriverDeliveryStatus fromJson(dynamic value) {
    if (value is String) {
      final normalized = value.trim().toLowerCase();
      for (final status in DriverDeliveryStatus.values) {
        if (status.apiValue.toLowerCase() == normalized) return status;
      }
    }
    if (value is num) {
      final i = value.toInt();
      if (i >= 0 && i < DriverDeliveryStatus.values.length) {
        return DriverDeliveryStatus.values[i];
      }
    }
    return DriverDeliveryStatus.none;
  }
}

enum DriverVehicleType {
  bicycle('Bicycle'),
  bike('Bike'),
  car('Car'),
  van('Van');

  const DriverVehicleType(this.apiValue);
  final String apiValue;

  String get label => apiValue;

  static DriverVehicleType fromJson(dynamic value) {
    if (value is String) {
      final normalized = value.trim().toLowerCase();
      for (final type in DriverVehicleType.values) {
        if (type.apiValue.toLowerCase() == normalized) return type;
      }
    }
    if (value is num) {
      final i = value.toInt();
      if (i >= 0 && i < DriverVehicleType.values.length) {
        return DriverVehicleType.values[i];
      }
    }
    return DriverVehicleType.bike;
  }
}

enum DriverApprovalStatus {
  pending('Pending'),
  approved('Approved'),
  rejected('Rejected'),
  suspended('Suspended');

  const DriverApprovalStatus(this.label);
  final String label;

  static DriverApprovalStatus fromJson(
    dynamic value, {
    bool isApprovedFallback = false,
  }) {
    if (value is String) {
      final normalized = value.trim().toLowerCase();
      for (final s in DriverApprovalStatus.values) {
        if (s.name.toLowerCase() == normalized ||
            s.label.toLowerCase() == normalized) {
          return s;
        }
      }
    }
    if (value is num) {
      final i = value.toInt();
      if (i >= 0 && i < DriverApprovalStatus.values.length) {
        return DriverApprovalStatus.values[i];
      }
    }
    return isApprovedFallback
        ? DriverApprovalStatus.approved
        : DriverApprovalStatus.pending;
  }
}

class DriverProfile {
  const DriverProfile({
    required this.id,
    required this.userId,
    required this.applicantName,
    this.applicantEmail = '',
    this.applicantPhone = '',
    required this.applicantProfileImageUrl,
    required this.vehicleType,
    required this.vehicleYear,
    required this.vehicleImageUrl,
    required this.licenseNumber,
    required this.nicFrontImageUrl,
    required this.nicBackImageUrl,
    required this.vehicleRegistrationNumber,
    required this.isApproved,
    this.status = DriverApprovalStatus.pending,
    this.requiresReverification = false,
    this.rejectionReason,
    required this.isAvailable,
    required this.currentLatitude,
    required this.currentLongitude,
    required this.maxDeliveryRadiusKm,
    required this.rating,
    required this.completedDeliveriesCount,
    required this.createdAt,
  });

  final String id;
  final String userId;
  final String applicantName;
  final String applicantEmail;
  final String applicantPhone;
  final String? applicantProfileImageUrl;
  final DriverVehicleType vehicleType;
  final int vehicleYear;
  final String vehicleImageUrl;
  final String licenseNumber;
  final String nicFrontImageUrl;
  final String nicBackImageUrl;
  final String vehicleRegistrationNumber;
  final bool isApproved;
  final DriverApprovalStatus status;
  final bool requiresReverification;
  final String? rejectionReason;
  final bool isAvailable;
  final double currentLatitude;
  final double currentLongitude;
  final double maxDeliveryRadiusKm;
  final double rating;
  final int completedDeliveriesCount;
  final DateTime createdAt;

  DriverProfile copyWith({
    bool? isAvailable,
    double? currentLatitude,
    double? currentLongitude,
    int? completedDeliveriesCount,
  }) {
    return DriverProfile(
      id: id,
      userId: userId,
      applicantName: applicantName,
      applicantEmail: applicantEmail,
      applicantPhone: applicantPhone,
      applicantProfileImageUrl: applicantProfileImageUrl,
      vehicleType: vehicleType,
      vehicleYear: vehicleYear,
      vehicleImageUrl: vehicleImageUrl,
      licenseNumber: licenseNumber,
      nicFrontImageUrl: nicFrontImageUrl,
      nicBackImageUrl: nicBackImageUrl,
      vehicleRegistrationNumber: vehicleRegistrationNumber,
      isApproved: isApproved,
      status: status,
      requiresReverification: requiresReverification,
      rejectionReason: rejectionReason,
      isAvailable: isAvailable ?? this.isAvailable,
      currentLatitude: currentLatitude ?? this.currentLatitude,
      currentLongitude: currentLongitude ?? this.currentLongitude,
      maxDeliveryRadiusKm: maxDeliveryRadiusKm,
      rating: rating,
      completedDeliveriesCount:
          completedDeliveriesCount ?? this.completedDeliveriesCount,
      createdAt: createdAt,
    );
  }

  factory DriverProfile.fromJson(Map<String, dynamic> json) {
    final isApproved = _bool(json, const ['isApproved']);
    final rawStatus = _first(json, const ['status']);
    final status = rawStatus != null
        ? DriverApprovalStatus.fromJson(
            rawStatus,
            isApprovedFallback: isApproved,
          )
        : (isApproved
            ? DriverApprovalStatus.approved
            : DriverApprovalStatus.pending);

    return DriverProfile(
      id: _string(json, const ['id']),
      userId: _string(json, const ['userId']),
      applicantName: _string(json, const ['applicantName']),
      applicantEmail: _string(json, const ['applicantEmail']),
      applicantPhone: _string(json, const ['applicantPhone']),
      applicantProfileImageUrl:
          _nullableString(json, const ['applicantProfileImageUrl']),
      vehicleType: DriverVehicleType.fromJson(
        _first(json, const ['vehicleType']),
      ),
      vehicleYear: _int(json, const ['vehicleYear']),
      vehicleImageUrl: _string(json, const ['vehicleImageUrl']),
      licenseNumber: _string(json, const ['licenseNumber']),
      nicFrontImageUrl: _string(json, const ['nicFrontImageUrl']),
      nicBackImageUrl: _string(json, const ['nicBackImageUrl']),
      vehicleRegistrationNumber: _string(json, const [
        'vehicleRegistrationNumber',
      ]),
      isApproved: isApproved,
      status: status,
      requiresReverification: _bool(json, const ['requiresReverification']),
      rejectionReason: _nullableString(json, const ['rejectionReason']),
      isAvailable: _bool(json, const ['isAvailable']),
      currentLatitude: _double(json, const ['currentLatitude']),
      currentLongitude: _double(json, const ['currentLongitude']),
      maxDeliveryRadiusKm: _double(json, const ['maxDeliveryRadiusKm']),
      rating: _double(json, const ['rating']),
      completedDeliveriesCount: _int(json, const ['completedDeliveriesCount']),
      createdAt: _date(json, const ['createdAt']),
    );
  }
}

class DriverOrderItem {
  const DriverOrderItem({
    required this.produceId,
    required this.title,
    required this.quantity,
    required this.unitPrice,
    required this.lineTotal,
  });

  final String produceId;
  final String title;
  final double quantity;
  final double unitPrice;
  final double lineTotal;

  String get quantityLabel {
    if (quantity == quantity.roundToDouble()) {
      return '${quantity.round()}';
    }
    return quantity.toStringAsFixed(1);
  }

  factory DriverOrderItem.fromJson(Map<String, dynamic> json) {
    return DriverOrderItem(
      produceId: _string(json, const ['produceId']),
      title: _string(json, const ['title']),
      quantity: _double(json, const ['quantity']),
      unitPrice: _double(json, const ['unitPrice']),
      lineTotal: _double(json, const ['lineTotal']),
    );
  }
}

class DriverOrder {
  const DriverOrder({
    required this.id,
    required this.sellerStoreName,
    required this.totalAmount,
    required this.createdAt,
    required this.deliveryStatus,
    required this.contactPhone,
    required this.deliveryStreet,
    required this.deliveryCity,
    required this.deliveryDistrict,
    this.sellerStreetAddress,
    this.sellerCity,
    this.sellerPhone,
    this.buyerName,
    this.buyerPhone,
    this.pickupLat = 0,
    this.pickupLng = 0,
    this.deliveryLat = 0,
    this.deliveryLng = 0,
    this.deliveryDistanceKm = 0,
    this.produceSubtotal = 0,
    this.deliveryFee = 0,
    this.paymentMethod = 'CashOnDelivery',
    this.paymentStatus = 'NotRequired',
    this.cashRequiredAtPickupLkr = 0,
    this.cashToCollectFromBuyerLkr = 0,
    this.isPrepaidOnline = false,
    this.status,
    this.assignedDriverLat,
    this.assignedDriverLng,
    this.assignedDriverLocationUpdatedAt,
    this.items = const <DriverOrderItem>[],
  });

  final String id;
  final String sellerStoreName;
  final String? sellerStreetAddress;
  final String? sellerCity;
  final String? sellerPhone;
  final String? buyerName;
  final String? buyerPhone;
  final double totalAmount;
  final double produceSubtotal;
  final double deliveryFee;
  final DateTime createdAt;
  final DriverDeliveryStatus deliveryStatus;
  final String? status;
  final String paymentMethod;
  final String paymentStatus;
  final double cashRequiredAtPickupLkr;
  final double cashToCollectFromBuyerLkr;
  final bool isPrepaidOnline;
  final String? contactPhone;
  final String? deliveryStreet;
  final String? deliveryCity;
  final String? deliveryDistrict;
  final double pickupLat;
  final double pickupLng;
  final double deliveryLat;
  final double deliveryLng;
  final double deliveryDistanceKm;
  final double? assignedDriverLat;
  final double? assignedDriverLng;
  final DateTime? assignedDriverLocationUpdatedAt;
  final List<DriverOrderItem> items;

  bool get isActiveDelivery =>
      deliveryStatus == DriverDeliveryStatus.assigned ||
      deliveryStatus == DriverDeliveryStatus.pickedUp;

  bool get isPickupPhase => deliveryStatus == DriverDeliveryStatus.assigned;

  bool get isDropoffPhase => deliveryStatus == DriverDeliveryStatus.pickedUp;

  bool get hasPickupCoords => pickupLat != 0 || pickupLng != 0;

  bool get hasDeliveryCoords => deliveryLat != 0 || deliveryLng != 0;

  bool get hasActiveTargetCoords =>
      isPickupPhase ? hasPickupCoords : hasDeliveryCoords;

  double get activeTargetLat => isPickupPhase ? pickupLat : deliveryLat;

  double get activeTargetLng => isPickupPhase ? pickupLng : deliveryLng;

  String get formattedSellerAddress {
    final parts = [sellerStreetAddress, sellerCity]
        .where((e) => (e ?? '').trim().isNotEmpty)
        .map((e) => e!.trim())
        .toList();
    return parts.isEmpty ? 'Seller Store Location' : parts.join(', ');
  }

  String get formattedDeliveryAddress {
    final parts = [deliveryStreet, deliveryCity, deliveryDistrict]
        .where((e) => (e ?? '').trim().isNotEmpty)
        .map((e) => e!.trim())
        .toList();
    return parts.isEmpty ? 'Customer Delivery Address' : parts.join(', ');
  }

  String? get buyerDisplayPhone {
    if ((contactPhone ?? '').trim().isNotEmpty) return contactPhone!.trim();
    if ((buyerPhone ?? '').trim().isNotEmpty) return buyerPhone!.trim();
    return null;
  }

  String? get activeTargetPhone =>
      isPickupPhase ? sellerPhone : buyerDisplayPhone;

  String get activeTargetName {
    if (isPickupPhase) {
      return sellerStoreName.trim().isNotEmpty
          ? sellerStoreName.trim()
          : 'Partner Store';
    }
    return (buyerName ?? '').trim().isNotEmpty
        ? buyerName!.trim()
        : 'Customer';
  }

  String get activeTargetAddress =>
      isPickupPhase ? formattedSellerAddress : formattedDeliveryAddress;

  factory DriverOrder.fromJson(Map<String, dynamic> json) {
    final rawItems = _first(json, const ['items']);
    final parsedItems = rawItems is List
        ? rawItems
            .whereType<Map>()
            .map((e) => DriverOrderItem.fromJson(Map<String, dynamic>.from(e)))
            .toList()
        : const <DriverOrderItem>[];

    return DriverOrder(
      id: _string(json, const ['id']),
      sellerStoreName: _string(json, const ['sellerStoreName']),
      sellerStreetAddress: _nullableString(json, const ['sellerStreetAddress']),
      sellerCity: _nullableString(json, const ['sellerCity']),
      sellerPhone: _nullableString(json, const ['sellerPhone']),
      buyerName: _nullableString(json, const ['buyerName']),
      buyerPhone: _nullableString(json, const ['buyerPhone']),
      totalAmount: _double(json, const ['totalAmount']),
      produceSubtotal: _double(json, const ['produceSubtotal']),
      deliveryFee: _double(json, const ['deliveryFee']),
      createdAt: _date(json, const ['createdAt']),
      deliveryStatus: DriverDeliveryStatus.fromJson(
        _first(json, const ['deliveryStatus']),
      ),
      status: _nullableString(json, const ['status']),
      paymentMethod:
          _nullableString(json, const ['paymentMethod']) ?? 'CashOnDelivery',
      paymentStatus:
          _nullableString(json, const ['paymentStatus']) ?? 'NotRequired',
      cashRequiredAtPickupLkr: _double(
        json,
        const ['cashRequiredAtPickupLkr'],
      ),
      cashToCollectFromBuyerLkr: _double(
        json,
        const ['cashToCollectFromBuyerLkr'],
      ),
      isPrepaidOnline: _first(json, const ['isPrepaidOnline']) == true,
      contactPhone: _nullableString(json, const ['contactPhone']),
      deliveryStreet: _nullableString(json, const ['deliveryStreet']),
      deliveryCity: _nullableString(json, const ['deliveryCity']),
      deliveryDistrict: _nullableString(json, const ['deliveryDistrict']),
      pickupLat: _double(json, const ['pickupLat']),
      pickupLng: _double(json, const ['pickupLng']),
      deliveryLat: _double(json, const ['deliveryLat']),
      deliveryLng: _double(json, const ['deliveryLng']),
      deliveryDistanceKm: _double(json, const ['deliveryDistanceKm']),
      assignedDriverLat: _nullableDouble(json, const ['assignedDriverLat']),
      assignedDriverLng: _nullableDouble(json, const ['assignedDriverLng']),
      assignedDriverLocationUpdatedAt: _nullableDate(
        json,
        const ['assignedDriverLocationUpdatedAt'],
      ),
      items: parsedItems,
    );
  }
}

class DeliveryRequestModel {
  const DeliveryRequestModel({
    required this.id,
    required this.orderId,
    required this.status,
    required this.createdAt,
    required this.expiresAt,
    required this.sellerStoreName,
    required this.totalAmount,
    this.sellerStreetAddress,
    this.sellerCity,
    this.sellerPhone,
    this.buyerName,
    this.pickupLat = 0,
    this.pickupLng = 0,
    this.deliveryLat = 0,
    this.deliveryLng = 0,
    this.deliveryDistanceKm = 0,
    this.produceSubtotal = 0,
    this.deliveryFee = 0,
    this.cashRequiredAtPickupLkr = 0,
    this.cashToCollectFromBuyerLkr = 0,
    this.isPrepaidOnline = false,
    this.paymentMethod = 'CashOnDelivery',
    this.paymentStatus = 'NotRequired',
    this.deliveryStreet,
    this.deliveryCity,
    this.deliveryDistrict,
    this.contactPhone,
    this.itemCount = 1,
    this.itemSummary,
  });

  final String id;
  final String orderId;
  final String status;
  final DateTime createdAt;
  final DateTime expiresAt;
  final String sellerStoreName;
  final String? sellerStreetAddress;
  final String? sellerCity;
  final String? sellerPhone;
  final String? buyerName;
  final double pickupLat;
  final double pickupLng;
  final double deliveryLat;
  final double deliveryLng;
  final double deliveryDistanceKm;
  final double produceSubtotal;
  final double deliveryFee;
  final double totalAmount;
  final double cashRequiredAtPickupLkr;
  final double cashToCollectFromBuyerLkr;
  final bool isPrepaidOnline;
  final String paymentMethod;
  final String paymentStatus;
  final String? deliveryStreet;
  final String? deliveryCity;
  final String? deliveryDistrict;
  final String? contactPhone;
  final int itemCount;
  final String? itemSummary;

  String get formattedSellerAddress {
    final parts = [sellerStreetAddress, sellerCity]
        .where((e) => (e ?? '').trim().isNotEmpty)
        .map((e) => e!.trim())
        .toList();
    return parts.join(', ');
  }

  factory DeliveryRequestModel.fromJson(Map<String, dynamic> json) {
    return DeliveryRequestModel(
      id: _string(json, const ['id']),
      orderId: _string(json, const ['orderId']),
      status: _string(json, const ['status']),
      createdAt: _date(json, const ['createdAt']),
      expiresAt: _date(json, const ['expiresAt']),
      sellerStoreName: _string(json, const ['sellerStoreName']),
      sellerStreetAddress: _nullableString(json, const ['sellerStreetAddress']),
      sellerCity: _nullableString(json, const ['sellerCity']),
      sellerPhone: _nullableString(json, const ['sellerPhone']),
      buyerName: _nullableString(json, const ['buyerName']),
      pickupLat: _double(json, const ['pickupLat']),
      pickupLng: _double(json, const ['pickupLng']),
      deliveryLat: _double(json, const ['deliveryLat']),
      deliveryLng: _double(json, const ['deliveryLng']),
      deliveryDistanceKm: _double(json, const ['deliveryDistanceKm']),
      produceSubtotal: _double(json, const ['produceSubtotal']),
      deliveryFee: _double(json, const ['deliveryFee']),
      totalAmount: _double(json, const ['totalAmount']),
      cashRequiredAtPickupLkr: _double(
        json,
        const ['cashRequiredAtPickupLkr'],
      ),
      cashToCollectFromBuyerLkr: _double(
        json,
        const ['cashToCollectFromBuyerLkr'],
      ),
      isPrepaidOnline: _first(json, const ['isPrepaidOnline']) == true,
      paymentMethod:
          _nullableString(json, const ['paymentMethod']) ?? 'CashOnDelivery',
      paymentStatus:
          _nullableString(json, const ['paymentStatus']) ?? 'NotRequired',
      deliveryStreet: _nullableString(json, const ['deliveryStreet']),
      deliveryCity: _nullableString(json, const ['deliveryCity']),
      deliveryDistrict: _nullableString(json, const ['deliveryDistrict']),
      contactPhone: _nullableString(json, const ['contactPhone']),
      itemCount: _int(json, const ['itemCount']),
      itemSummary: _nullableString(json, const ['itemSummary']),
    );
  }
}

class DriverNavigationTarget {
  const DriverNavigationTarget({
    required this.kind,
    required this.label,
    required this.name,
    required this.address,
    this.phone,
    required this.latitude,
    required this.longitude,
    this.distanceFromDriverKm,
    this.estimatedMinutes,
  });

  final String kind; // SellerPickup | BuyerDropoff
  final String label;
  final String name;
  final String address;
  final String? phone;
  final double latitude;
  final double longitude;
  final double? distanceFromDriverKm;
  final int? estimatedMinutes;

  bool get hasCoordinates => latitude != 0 || longitude != 0;

  factory DriverNavigationTarget.fromJson(Map<String, dynamic> json) {
    return DriverNavigationTarget(
      kind: _string(json, const ['kind']),
      label: _string(json, const ['label']),
      name: _string(json, const ['name']),
      address: _string(json, const ['address']),
      phone: _nullableString(json, const ['phone']),
      latitude: _double(json, const ['latitude']),
      longitude: _double(json, const ['longitude']),
      distanceFromDriverKm:
          _nullableDouble(json, const ['distanceFromDriverKm']),
      estimatedMinutes: _nullableInt(json, const ['estimatedMinutes']),
    );
  }
}

class DriverActiveDelivery {
  const DriverActiveDelivery({
    required this.hasActiveDelivery,
    required this.phase,
    required this.currentStep,
    this.totalSteps = 2,
    required this.driverLat,
    required this.driverLng,
    this.driverLocationUpdatedAt,
    this.activeTarget,
    this.nextTarget,
    this.order,
  });

  final bool hasActiveDelivery;
  final String phase; // Standby | PickupFromSeller | DeliverToBuyer
  final int currentStep;
  final int totalSteps;
  final double driverLat;
  final double driverLng;
  final DateTime? driverLocationUpdatedAt;
  final DriverNavigationTarget? activeTarget;
  final DriverNavigationTarget? nextTarget;
  final DriverOrder? order;

  factory DriverActiveDelivery.standby({
    double driverLat = 0,
    double driverLng = 0,
  }) {
    return DriverActiveDelivery(
      hasActiveDelivery: false,
      phase: 'Standby',
      currentStep: 0,
      driverLat: driverLat,
      driverLng: driverLng,
    );
  }

  factory DriverActiveDelivery.fromOrder(
    DriverOrder order, {
    double driverLat = 0,
    double driverLng = 0,
  }) {
    if (!order.isActiveDelivery) {
      return DriverActiveDelivery.standby(
        driverLat: driverLat,
        driverLng: driverLng,
      );
    }

    final sellerTarget = DriverNavigationTarget(
      kind: 'SellerPickup',
      label: 'Pickup at Seller',
      name: order.sellerStoreName.trim().isNotEmpty
          ? order.sellerStoreName.trim()
          : 'Partner Store',
      address: order.formattedSellerAddress,
      phone: order.sellerPhone,
      latitude: order.pickupLat,
      longitude: order.pickupLng,
    );

    final buyerTarget = DriverNavigationTarget(
      kind: 'BuyerDropoff',
      label: 'Deliver to Buyer',
      name: (order.buyerName ?? '').trim().isNotEmpty
          ? order.buyerName!.trim()
          : 'Customer',
      address: order.formattedDeliveryAddress,
      phone: order.buyerDisplayPhone,
      latitude: order.deliveryLat,
      longitude: order.deliveryLng,
    );

    if (order.isPickupPhase) {
      return DriverActiveDelivery(
        hasActiveDelivery: true,
        phase: 'PickupFromSeller',
        currentStep: 1,
        driverLat: driverLat,
        driverLng: driverLng,
        activeTarget: sellerTarget,
        nextTarget: buyerTarget,
        order: order,
      );
    }

    return DriverActiveDelivery(
      hasActiveDelivery: true,
      phase: 'DeliverToBuyer',
      currentStep: 2,
      driverLat: driverLat,
      driverLng: driverLng,
      activeTarget: buyerTarget,
      nextTarget: null,
      order: order,
    );
  }

  factory DriverActiveDelivery.fromJson(Map<String, dynamic> json) {
    final rawActive = _first(json, const ['activeTarget']);
    final rawNext = _first(json, const ['nextTarget']);
    final rawOrder = _first(json, const ['order']);

    return DriverActiveDelivery(
      hasActiveDelivery: _bool(json, const ['hasActiveDelivery']),
      phase: _nullableString(json, const ['phase']) ?? 'Standby',
      currentStep: _int(json, const ['currentStep']),
      totalSteps: _int(json, const ['totalSteps']) > 0
          ? _int(json, const ['totalSteps'])
          : 2,
      driverLat: _double(json, const ['driverLat']),
      driverLng: _double(json, const ['driverLng']),
      driverLocationUpdatedAt: _nullableDate(
        json,
        const ['driverLocationUpdatedAt'],
      ),
      activeTarget: rawActive is Map
          ? DriverNavigationTarget.fromJson(Map<String, dynamic>.from(rawActive))
          : null,
      nextTarget: rawNext is Map
          ? DriverNavigationTarget.fromJson(Map<String, dynamic>.from(rawNext))
          : null,
      order: rawOrder is Map
          ? DriverOrder.fromJson(Map<String, dynamic>.from(rawOrder))
          : null,
    );
  }
}

dynamic _first(Map<String, dynamic> json, List<String> keys) {
  for (final key in keys) {
    final exact = json[key];
    if (exact != null) return exact;
    final lower = key.toLowerCase();
    final found = json.keys.firstWhere(
      (k) => k.toLowerCase() == lower,
      orElse: () => '',
    );
    if (found.isNotEmpty && json[found] != null) return json[found];
  }
  return null;
}

String _string(Map<String, dynamic> json, List<String> keys) {
  final value = _first(json, keys);
  return value?.toString() ?? '';
}

String? _nullableString(Map<String, dynamic> json, List<String> keys) {
  final value = _first(json, keys);
  if (value == null) return null;
  final text = value.toString().trim();
  return text.isEmpty ? null : text;
}

bool _bool(Map<String, dynamic> json, List<String> keys) {
  final value = _first(json, keys);
  if (value is bool) return value;
  if (value is num) return value.toInt() != 0;
  if (value is String) {
    final normalized = value.trim().toLowerCase();
    return normalized == 'true' || normalized == '1' || normalized == 'yes';
  }
  return false;
}

double _double(Map<String, dynamic> json, List<String> keys) {
  final value = _first(json, keys);
  if (value is num) return value.toDouble();
  if (value is String) return double.tryParse(value) ?? 0;
  return 0;
}

double? _nullableDouble(Map<String, dynamic> json, List<String> keys) {
  final value = _first(json, keys);
  if (value == null) return null;
  if (value is num) return value.toDouble();
  if (value is String) return double.tryParse(value);
  return null;
}

int _int(Map<String, dynamic> json, List<String> keys) {
  final value = _first(json, keys);
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value) ?? 0;
  return 0;
}

int? _nullableInt(Map<String, dynamic> json, List<String> keys) {
  final value = _first(json, keys);
  if (value == null) return null;
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value);
  return null;
}

DateTime _date(Map<String, dynamic> json, List<String> keys) {
  final value = _first(json, keys);
  if (value is DateTime) return value;
  if (value is String) return DateTime.tryParse(value) ?? DateTime.now();
  return DateTime.now();
}

DateTime? _nullableDate(Map<String, dynamic> json, List<String> keys) {
  final value = _first(json, keys);
  if (value == null) return null;
  if (value is DateTime) return value;
  if (value is String) return DateTime.tryParse(value);
  return null;
}
