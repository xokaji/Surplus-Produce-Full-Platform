enum DriverDeliveryStatus {
  none('None'),
  pendingAssignment('PendingAssignment'),
  assigned('Assigned'),
  pickedUp('PickedUp'),
  delivered('Delivered'),
  cancelled('Cancelled');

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
  final String? rejectionReason;
  final bool isAvailable;
  final double currentLatitude;
  final double currentLongitude;
  final double maxDeliveryRadiusKm;
  final double rating;
  final int completedDeliveriesCount;
  final DateTime createdAt;

  factory DriverProfile.fromJson(Map<String, dynamic> json) {
    final isApproved = _bool(json, const ['isApproved']);
    final rawStatus = _first(json, const ['status']);
    final status = rawStatus != null
        ? DriverApprovalStatus.fromJson(rawStatus, isApprovedFallback: isApproved)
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
  });

  final String id;
  final String sellerStoreName;
  final double totalAmount;
  final DateTime createdAt;
  final DriverDeliveryStatus deliveryStatus;
  final String? contactPhone;
  final String? deliveryStreet;
  final String? deliveryCity;
  final String? deliveryDistrict;

  factory DriverOrder.fromJson(Map<String, dynamic> json) {
    return DriverOrder(
      id: _string(json, const ['id']),
      sellerStoreName: _string(json, const ['sellerStoreName']),
      totalAmount: _double(json, const ['totalAmount']),
      createdAt: _date(json, const ['createdAt']),
      deliveryStatus: DriverDeliveryStatus.fromJson(
        _first(json, const ['deliveryStatus']),
      ),
      contactPhone: _nullableString(json, const ['contactPhone']),
      deliveryStreet: _nullableString(json, const ['deliveryStreet']),
      deliveryCity: _nullableString(json, const ['deliveryCity']),
      deliveryDistrict: _nullableString(json, const ['deliveryDistrict']),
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
    this.deliveryStreet,
    this.deliveryCity,
    this.deliveryDistrict,
    this.contactPhone,
  });

  final String id;
  final String orderId;
  final String status;
  final DateTime createdAt;
  final DateTime expiresAt;
  final String sellerStoreName;
  final double totalAmount;
  final String? deliveryStreet;
  final String? deliveryCity;
  final String? deliveryDistrict;
  final String? contactPhone;

  factory DeliveryRequestModel.fromJson(Map<String, dynamic> json) {
    return DeliveryRequestModel(
      id: _string(json, const ['id']),
      orderId: _string(json, const ['orderId']),
      status: _string(json, const ['status']),
      createdAt: _date(json, const ['createdAt']),
      expiresAt: _date(json, const ['expiresAt']),
      sellerStoreName: _string(json, const ['sellerStoreName']),
      totalAmount: _double(json, const ['totalAmount']),
      deliveryStreet: _nullableString(json, const ['deliveryStreet']),
      deliveryCity: _nullableString(json, const ['deliveryCity']),
      deliveryDistrict: _nullableString(json, const ['deliveryDistrict']),
      contactPhone: _nullableString(json, const ['contactPhone']),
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

int _int(Map<String, dynamic> json, List<String> keys) {
  final value = _first(json, keys);
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value) ?? 0;
  return 0;
}

DateTime _date(Map<String, dynamic> json, List<String> keys) {
  final value = _first(json, keys);
  if (value is DateTime) return value;
  if (value is String) return DateTime.tryParse(value) ?? DateTime.now();
  return DateTime.now();
}
