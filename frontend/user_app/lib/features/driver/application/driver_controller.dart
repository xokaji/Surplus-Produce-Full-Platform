import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/services/request_alert_service.dart';
import '../data/driver_repository.dart';
import '../domain/driver_models.dart';

class DriverState {
  const DriverState({
    required this.profile,
    required this.orders,
    required this.requests,
  });

  final DriverProfile? profile;
  final List<DriverOrder> orders;
  final List<DeliveryRequestModel> requests;

  DriverState copyWith({
    DriverProfile? profile,
    List<DriverOrder>? orders,
    List<DeliveryRequestModel>? requests,
  }) {
    return DriverState(
      profile: profile ?? this.profile,
      orders: orders ?? this.orders,
      requests: requests ?? this.requests,
    );
  }
}

final driverRepositoryProvider = Provider<DriverRepository>((ref) {
  return DriverRepository();
});

final driverControllerProvider =
    AsyncNotifierProvider<DriverController, DriverState>(DriverController.new);

class DriverController extends AsyncNotifier<DriverState> {
  DriverRepository get _repo => ref.read(driverRepositoryProvider);
  Set<String> _knownRequestIds = <String>{};
  bool _hasRequestBaseline = false;

  Set<String> _requestIds(List<DeliveryRequestModel> requests) {
    return requests.map((request) => request.id).toSet();
  }

  void _syncIncomingRequestAlert({
    required List<DeliveryRequestModel> requests,
    required bool playSound,
  }) {
    final currentIds = _requestIds(requests);
    if (!_hasRequestBaseline) {
      _knownRequestIds = currentIds;
      _hasRequestBaseline = true;
      return;
    }

    final hasNewRequest = currentIds.difference(_knownRequestIds).isNotEmpty;
    _knownRequestIds = currentIds;
    if (playSound && hasNewRequest) {
      RequestAlertService.playIncomingRequestTone();
    }
  }

  @override
  Future<DriverState> build() async {
    final profile = await _repo.getMeOrNull();
    final orders = profile == null ? <DriverOrder>[] : await _repo.getMyOrders();
    final requests =
        profile == null ? <DeliveryRequestModel>[] : await _repo.getPendingRequests();
    _syncIncomingRequestAlert(requests: requests, playSound: false);
    return DriverState(profile: profile, orders: orders, requests: requests);
  }

  Future<void> refreshAll() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(build);
  }

  Future<void> apply({
    required DriverVehicleType vehicleType,
    required int vehicleYear,
    required String vehicleImageUrl,
    required String licenseNumber,
    required String nicFrontImageUrl,
    required String nicBackImageUrl,
    required String vehicleRegistrationNumber,
    required double latitude,
    required double longitude,
    required double maxDeliveryRadiusKm,
  }) async {
    final previous = state.valueOrNull;
    state = const AsyncLoading();
    state = await AsyncValue.guard(() async {
      try {
        await _repo.apply(
          vehicleType: vehicleType,
          vehicleYear: vehicleYear,
          vehicleImageUrl: vehicleImageUrl,
          licenseNumber: licenseNumber,
          nicFrontImageUrl: nicFrontImageUrl,
          nicBackImageUrl: nicBackImageUrl,
          vehicleRegistrationNumber: vehicleRegistrationNumber,
          latitude: latitude,
          longitude: longitude,
          maxDeliveryRadiusKm: maxDeliveryRadiusKm,
        );
      } on DioException catch (e) {
        final code = e.response?.statusCode;
        final message = (e.response?.data is Map)
            ? (e.response?.data['message']?.toString().toLowerCase() ?? '')
            : '';
        final isAlreadyExists = code == 409 || message.contains('already exists');
        if (!isAlreadyExists) rethrow;
      }
      final profile = await _repo.getMeOrNull();
      return DriverState(
        profile: profile,
        orders: previous?.orders ?? const [],
        requests: previous?.requests ?? const [],
      );
    });
  }

  Future<void> resubmit({
    required DriverVehicleType vehicleType,
    required int vehicleYear,
    required String vehicleImageUrl,
    required String licenseNumber,
    required String nicFrontImageUrl,
    required String nicBackImageUrl,
    required String vehicleRegistrationNumber,
    required double latitude,
    required double longitude,
    required double maxDeliveryRadiusKm,
  }) async {
    final previous = state.valueOrNull;
    state = const AsyncLoading();
    state = await AsyncValue.guard(() async {
      final updated = await _repo.resubmit(
        vehicleType: vehicleType,
        vehicleYear: vehicleYear,
        vehicleImageUrl: vehicleImageUrl,
        licenseNumber: licenseNumber,
        nicFrontImageUrl: nicFrontImageUrl,
        nicBackImageUrl: nicBackImageUrl,
        vehicleRegistrationNumber: vehicleRegistrationNumber,
        latitude: latitude,
        longitude: longitude,
        maxDeliveryRadiusKm: maxDeliveryRadiusKm,
      );
      return DriverState(
        profile: updated,
        orders: previous?.orders ?? const [],
        requests: previous?.requests ?? const [],
      );
    });
  }

  Future<DriverProfile> updateProfile({
    String? applicantName,
    String? applicantPhone,
    String? applicantProfileImageUrl,
    required DriverVehicleType vehicleType,
    required int vehicleYear,
    required String vehicleImageUrl,
    required String licenseNumber,
    required String vehicleRegistrationNumber,
    double? latitude,
    double? longitude,
    required double maxDeliveryRadiusKm,
  }) async {
    final previous = state.valueOrNull;
    final updated = await _repo.updateProfile(
      applicantName: applicantName,
      applicantPhone: applicantPhone,
      applicantProfileImageUrl: applicantProfileImageUrl,
      vehicleType: vehicleType,
      vehicleYear: vehicleYear,
      vehicleImageUrl: vehicleImageUrl,
      licenseNumber: licenseNumber,
      vehicleRegistrationNumber: vehicleRegistrationNumber,
      latitude: latitude,
      longitude: longitude,
      maxDeliveryRadiusKm: maxDeliveryRadiusKm,
    );
    state = AsyncData(
      DriverState(
        profile: updated,
        orders: previous?.orders ?? const [],
        requests: previous?.requests ?? const [],
      ),
    );
    return updated;
  }

  Future<void> updateLocation({
    required double latitude,
    required double longitude,
  }) async {
    final previous = state.value;
    state = const AsyncLoading();
    state = await AsyncValue.guard(() async {
      final updated = await _repo.updateLocation(
        latitude: latitude,
        longitude: longitude,
      );
      final orders = previous?.orders ?? await _repo.getMyOrders();
      final requests = previous?.requests ?? await _repo.getPendingRequests();
      return DriverState(profile: updated, orders: orders, requests: requests);
    });
  }

  Future<void> updateAvailability(bool isAvailable) async {
    final previous = state.value;
    state = const AsyncLoading();
    state = await AsyncValue.guard(() async {
      final updated = await _repo.updateAvailability(isAvailable);
      return DriverState(
        profile: updated,
        orders: previous?.orders ?? const [],
        requests: previous?.requests ?? const [],
      );
    });
  }

  Future<void> refreshOrders() async {
    final current = state.valueOrNull;
    try {
      final profile = current?.profile ?? await _repo.getMeOrNull();
      if (profile == null) {
        state = const AsyncData(
          DriverState(
            profile: null,
            orders: <DriverOrder>[],
            requests: <DeliveryRequestModel>[],
          ),
        );
        return;
      }

      final orders = await _repo.getMyOrders();
      final requests = await _repo.getPendingRequests();
      _syncIncomingRequestAlert(requests: requests, playSound: true);
      state = AsyncData(
        DriverState(
          profile: profile,
          orders: orders,
          requests: requests,
        ),
      );
    } catch (_) {
      if (current != null) {
        state = AsyncData(current);
      }
    }
  }

  Future<void> acceptRequest(String requestId) async {
    await _repo.acceptRequest(requestId);
    await refreshAll();
  }

  Future<void> updateOrderStatus({
    required String orderId,
    required DriverDeliveryStatus statusValue,
  }) async {
    await _repo.updateOrderStatus(orderId: orderId, status: statusValue);
    await refreshAll();
  }
}
