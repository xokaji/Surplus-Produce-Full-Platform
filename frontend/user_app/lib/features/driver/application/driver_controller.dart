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
    this.activeDelivery,
  });

  final DriverProfile? profile;
  final List<DriverOrder> orders;
  final List<DeliveryRequestModel> requests;
  final DriverActiveDelivery? activeDelivery;

  DriverOrder? get activeOrder {
    final activeFromServer = activeDelivery?.order;
    if (activeFromServer != null && activeFromServer.isActiveDelivery) {
      return activeFromServer;
    }
    for (final order in orders) {
      if (order.isActiveDelivery) return order;
    }
    return null;
  }

  DriverState copyWith({
    DriverProfile? profile,
    List<DriverOrder>? orders,
    List<DeliveryRequestModel>? requests,
    DriverActiveDelivery? activeDelivery,
    bool clearActiveDelivery = false,
  }) {
    return DriverState(
      profile: profile ?? this.profile,
      orders: orders ?? this.orders,
      requests: requests ?? this.requests,
      activeDelivery: clearActiveDelivery
          ? null
          : (activeDelivery ?? this.activeDelivery),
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

  DriverActiveDelivery? _resolveActiveDelivery({
    required DriverProfile? profile,
    required List<DriverOrder> orders,
    required DriverActiveDelivery? serverActive,
  }) {
    if (serverActive != null) return serverActive;
    for (final order in orders) {
      if (order.isActiveDelivery) {
        return DriverActiveDelivery.fromOrder(
          order,
          driverLat: profile?.currentLatitude ?? 0,
          driverLng: profile?.currentLongitude ?? 0,
        );
      }
    }
    return DriverActiveDelivery.standby(
      driverLat: profile?.currentLatitude ?? 0,
      driverLng: profile?.currentLongitude ?? 0,
    );
  }

  @override
  Future<DriverState> build() async {
    final profile = await _repo.getMeOrNull();
    if (profile == null) {
      return const DriverState(
        profile: null,
        orders: <DriverOrder>[],
        requests: <DeliveryRequestModel>[],
      );
    }

    final results = await Future.wait<dynamic>([
      _repo.getMyOrders(),
      _repo.getPendingRequests(),
      _repo.getActiveDelivery().catchError((_) => null),
    ]);
    final orders = results[0] as List<DriverOrder>;
    final requests = results[1] as List<DeliveryRequestModel>;
    final activeDelivery = results[2] as DriverActiveDelivery?;

    _syncIncomingRequestAlert(requests: requests, playSound: false);
    return DriverState(
      profile: profile,
      orders: orders,
      requests: requests,
      activeDelivery: _resolveActiveDelivery(
        profile: profile,
        orders: orders,
        serverActive: activeDelivery,
      ),
    );
  }

  Future<void> refreshAll() async {
    final current = state.valueOrNull;
    if (current == null) {
      state = const AsyncLoading();
    }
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
        activeDelivery: previous?.activeDelivery,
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
        activeDelivery: previous?.activeDelivery,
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
        activeDelivery: previous?.activeDelivery,
      ),
    );
    return updated;
  }

  /// Explicit GPS refresh (keeps UI mounted without flashing a full-screen spinner).
  Future<void> updateLocation({
    required double latitude,
    required double longitude,
  }) async {
    final previous = state.valueOrNull;
    final updated = await _repo.updateLocation(
      latitude: latitude,
      longitude: longitude,
    );
    final orders = previous?.orders ?? await _repo.getMyOrders();
    final requests = previous?.requests ?? await _repo.getPendingRequests();
    final activeDelivery = await _repo
        .getActiveDelivery()
        .catchError((_) => previous?.activeDelivery);
    state = AsyncData(
      DriverState(
        profile: updated,
        orders: orders,
        requests: requests,
        activeDelivery: _resolveActiveDelivery(
          profile: updated,
          orders: orders,
          serverActive: activeDelivery,
        ),
      ),
    );
  }

  /// Background live GPS sync during active trips (never blocks or flashes UI).
  Future<void> syncLiveLocationSilently({
    required double latitude,
    required double longitude,
  }) async {
    final current = state.valueOrNull;
    if (current?.profile == null) return;
    try {
      final updated = await _repo.updateLocation(
        latitude: latitude,
        longitude: longitude,
      );
      final latest = state.valueOrNull;
      if (latest != null) {
        state = AsyncData(latest.copyWith(profile: updated));
      }
    } catch (_) {
      // Silent background sync: ignore transient network errors.
    }
  }

  Future<void> updateAvailability(bool isAvailable) async {
    final previous = state.valueOrNull;
    final updated = await _repo.updateAvailability(isAvailable);
    state = AsyncData(
      DriverState(
        profile: updated,
        orders: previous?.orders ?? const [],
        requests: previous?.requests ?? const [],
        activeDelivery: previous?.activeDelivery,
      ),
    );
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

      final results = await Future.wait<dynamic>([
        _repo.getMyOrders(),
        _repo.getPendingRequests(),
        _repo.getActiveDelivery().catchError((_) => null),
      ]);
      final orders = results[0] as List<DriverOrder>;
      final requests = results[1] as List<DeliveryRequestModel>;
      final activeDelivery = results[2] as DriverActiveDelivery?;

      _syncIncomingRequestAlert(requests: requests, playSound: true);
      state = AsyncData(
        DriverState(
          profile: profile,
          orders: orders,
          requests: requests,
          activeDelivery: _resolveActiveDelivery(
            profile: profile,
            orders: orders,
            serverActive: activeDelivery,
          ),
        ),
      );
    } catch (_) {
      if (current != null) {
        state = AsyncData(current);
      }
    }
  }

  Future<DriverOrder?> acceptRequest(String requestId) async {
    final acceptedOrder = await _repo.acceptRequest(requestId);
    final current = state.valueOrNull;
    if (acceptedOrder != null && current != null) {
      final updatedOrders = [
        acceptedOrder,
        ...current.orders.where((o) => o.id != acceptedOrder.id),
      ];
      final updatedProfile = current.profile?.copyWith(isAvailable: false);
      state = AsyncData(
        DriverState(
          profile: updatedProfile,
          orders: updatedOrders,
          requests: current.requests
              .where((r) => r.id != requestId && r.orderId != acceptedOrder.id)
              .toList(),
          activeDelivery: DriverActiveDelivery.fromOrder(
            acceptedOrder,
            driverLat: updatedProfile?.currentLatitude ?? 0,
            driverLng: updatedProfile?.currentLongitude ?? 0,
          ),
        ),
      );
    }
    // Sync full authoritative state (including backend active-delivery distances/ETA).
    await refreshOrders();
    return acceptedOrder;
  }

  Future<DriverOrder?> updateOrderStatus({
    required String orderId,
    required DriverDeliveryStatus statusValue,
  }) async {
    final updatedOrder = await _repo.updateOrderStatus(
      orderId: orderId,
      status: statusValue,
    );
    final current = state.valueOrNull;
    if (updatedOrder != null && current != null) {
      final updatedOrders = current.orders
          .map((o) => o.id == updatedOrder.id ? updatedOrder : o)
          .toList();
      if (!updatedOrders.any((o) => o.id == updatedOrder.id)) {
        updatedOrders.insert(0, updatedOrder);
      }

      final completed = statusValue == DriverDeliveryStatus.delivered;
      final released =
          completed || statusValue == DriverDeliveryStatus.cancelled;
      final updatedProfile = current.profile?.copyWith(
        isAvailable: released ? true : current.profile!.isAvailable,
        completedDeliveriesCount: completed
            ? current.profile!.completedDeliveriesCount + 1
            : current.profile!.completedDeliveriesCount,
      );

      state = AsyncData(
        DriverState(
          profile: updatedProfile,
          orders: updatedOrders,
          requests: current.requests,
          activeDelivery: DriverActiveDelivery.fromOrder(
            updatedOrder,
            driverLat: updatedProfile?.currentLatitude ?? 0,
            driverLng: updatedProfile?.currentLongitude ?? 0,
          ),
        ),
      );
    }
    await refreshOrders();
    return updatedOrder;
  }
}
