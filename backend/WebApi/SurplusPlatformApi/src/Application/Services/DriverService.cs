using System.Data;
using Microsoft.EntityFrameworkCore;
using SurplusPlatformApi.src.Application.DTOs;
using SurplusPlatformApi.src.Application.Interfaces;
using SurplusPlatformApi.src.Application.Utils;
using SurplusPlatformApi.src.Domain.Entities;
using SurplusPlatformApi.src.Domain.Enums;
using SurplusPlatformApi.src.Infrastructure.Persistence;

namespace SurplusPlatformApi.src.Application.Services
{
    public class DriverService : IDriverService
    {
        private readonly IUserRepository _userRepository;
        private readonly IDriverProfileRepository _driverProfileRepository;
        private readonly IOrderRepository _orderRepository;
        private readonly IDeliveryRequestRepository _deliveryRequestRepository;
        private readonly IOrderService _orderService;
        private readonly AppDbContext _context;

        public DriverService(
            IUserRepository userRepository,
            IDriverProfileRepository driverProfileRepository,
            IOrderRepository orderRepository,
            IDeliveryRequestRepository deliveryRequestRepository,
            IOrderService orderService,
            AppDbContext context)
        {
            _userRepository = userRepository;
            _driverProfileRepository = driverProfileRepository;
            _orderRepository = orderRepository;
            _deliveryRequestRepository = deliveryRequestRepository;
            _orderService = orderService;
            _context = context;
        }

        public async Task<string> ApplyAsync(string firebaseUid, DriverApplyRequestDto dto)
        {
            ValidateApplyRequest(dto);

            var user = await _userRepository.GetByFirebaseUidAsync(firebaseUid)
                ?? throw new KeyNotFoundException("User not found.");

            var existing = await _driverProfileRepository.GetByUserIdAsync(user.Id);
            if (existing != null)
                throw new InvalidOperationException("Driver profile already exists.");

            var now = DateTime.UtcNow;
            var profile = new DriverProfile
            {
                Id = Guid.NewGuid(),
                UserId = user.Id,
                VehicleType = dto.VehicleType,
                VehicleYear = dto.VehicleYear,
                VehicleImageUrl = dto.VehicleImageUrl.Trim(),
                LicenseNumber = dto.LicenseNumber.Trim(),
                NicFrontImageUrl = dto.NicFrontImageUrl.Trim(),
                NicBackImageUrl = dto.NicBackImageUrl.Trim(),
                VehicleRegistrationNumber = dto.VehicleRegistrationNumber.Trim(),
                IsApproved = false,
                Status = DriverApprovalStatus.Pending,
                RejectionReason = null,
                IsAvailable = false,
                CurrentLatitude = dto.CurrentLatitude ?? 0d,
                CurrentLongitude = dto.CurrentLongitude ?? 0d,
                MaxDeliveryRadiusKm = dto.MaxDeliveryRadiusKm ?? 5d,
                Rating = 0d,
                CompletedDeliveriesCount = 0,
                CreatedAt = now,
                UpdatedAt = now
            };

            await _driverProfileRepository.AddAsync(profile);
            return "Pending approval";
        }

        public async Task<DriverProfileResponseDto> ResubmitAsync(string firebaseUid, DriverApplyRequestDto dto)
        {
            ValidateApplyRequest(dto);

            var profile = await GetDriverProfileForUserAsync(firebaseUid);
            if (profile.Status == DriverApprovalStatus.Suspended)
                throw new InvalidOperationException("Suspended driver profiles cannot resubmit without contacting support.");

            profile.VehicleType = dto.VehicleType;
            profile.VehicleYear = dto.VehicleYear;
            profile.VehicleImageUrl = dto.VehicleImageUrl.Trim();
            profile.LicenseNumber = dto.LicenseNumber.Trim();
            profile.NicFrontImageUrl = dto.NicFrontImageUrl.Trim();
            profile.NicBackImageUrl = dto.NicBackImageUrl.Trim();
            profile.VehicleRegistrationNumber = dto.VehicleRegistrationNumber.Trim();
            if (dto.CurrentLatitude.HasValue)
                profile.CurrentLatitude = dto.CurrentLatitude.Value;
            if (dto.CurrentLongitude.HasValue)
                profile.CurrentLongitude = dto.CurrentLongitude.Value;
            if (dto.MaxDeliveryRadiusKm.HasValue)
                profile.MaxDeliveryRadiusKm = dto.MaxDeliveryRadiusKm.Value;

            profile.IsApproved = false;
            profile.IsAvailable = false;
            profile.Status = DriverApprovalStatus.Pending;
            profile.RejectionReason = null;
            profile.UpdatedAt = DateTime.UtcNow;

            await _driverProfileRepository.UpdateAsync(profile);
            return MapToDto(profile);
        }

        public async Task<DriverProfileResponseDto> UpdateProfileAsync(string firebaseUid, UpdateDriverProfileRequestDto dto)
        {
            if (dto == null)
                throw new ArgumentException("Profile update payload is required.");
            if (!Enum.IsDefined(dto.VehicleType))
                throw new ArgumentException("Vehicle type must be Bicycle, Bike, Car, or Van.");
            if (dto.VehicleYear < 1990 || dto.VehicleYear > DateTime.UtcNow.Year + 1)
                throw new ArgumentException($"Vehicle year must be between 1990 and {DateTime.UtcNow.Year + 1}.");
            if (string.IsNullOrWhiteSpace(dto.VehicleImageUrl))
                throw new ArgumentException("Vehicle image is required.");
            if (string.IsNullOrWhiteSpace(dto.LicenseNumber))
                throw new ArgumentException("License number is required.");
            if (string.IsNullOrWhiteSpace(dto.VehicleRegistrationNumber))
                throw new ArgumentException("Vehicle registration number is required.");
            if (dto.CurrentLatitude.HasValue && dto.CurrentLatitude.Value is < -90 or > 90)
                throw new ArgumentException("Latitude must be between -90 and 90.");
            if (dto.CurrentLongitude.HasValue && dto.CurrentLongitude.Value is < -180 or > 180)
                throw new ArgumentException("Longitude must be between -180 and 180.");
            if (dto.MaxDeliveryRadiusKm < 2 || dto.MaxDeliveryRadiusKm > 5)
                throw new ArgumentException("Max delivery radius must be between 2km and 5km.");

            var user = await _userRepository.GetByFirebaseUidAsync(firebaseUid)
                ?? throw new KeyNotFoundException("User not found.");

            var profile = await _driverProfileRepository.GetByUserIdAsync(user.Id)
                ?? throw new KeyNotFoundException("Driver profile not found.");

            if (profile.Status == DriverApprovalStatus.Suspended)
                throw new InvalidOperationException("Suspended driver profiles cannot be updated.");

            var trimmedVehicleImage = dto.VehicleImageUrl.Trim();
            var trimmedLicense = dto.LicenseNumber.Trim();
            var trimmedPlate = dto.VehicleRegistrationNumber.Trim();

            var existingVehicleImage = (profile.VehicleImageUrl ?? string.Empty).Trim();
            var existingLicense = (profile.LicenseNumber ?? string.Empty).Trim();
            var existingPlate = (profile.VehicleRegistrationNumber ?? string.Empty).Trim();

            var complianceFieldsChanged =
                profile.VehicleType != dto.VehicleType ||
                profile.VehicleYear != dto.VehicleYear ||
                !string.Equals(existingVehicleImage, trimmedVehicleImage, StringComparison.OrdinalIgnoreCase) ||
                !string.Equals(existingLicense, trimmedLicense, StringComparison.OrdinalIgnoreCase) ||
                !string.Equals(existingPlate, trimmedPlate, StringComparison.OrdinalIgnoreCase);

            var wasApproved = profile.IsApproved && profile.Status == DriverApprovalStatus.Approved;
            var requiresReverification = wasApproved && complianceFieldsChanged;

            if (requiresReverification && await _orderRepository.HasActiveDeliveryForDriverAsync(profile.Id))
            {
                throw new InvalidOperationException(
                    "Complete your active delivery before changing vehicle or driving licence details, as those changes require Admin re-verification.");
            }

            bool userModified = false;
            if (!string.IsNullOrWhiteSpace(dto.ApplicantName))
            {
                var trimmedName = dto.ApplicantName.Trim();
                if (!UserService.IsValidName(trimmedName))
                    throw new ArgumentException("Applicant name must be between 2 and 60 characters.");
                user.Name = trimmedName;
                userModified = true;
            }

            if (!string.IsNullOrWhiteSpace(dto.ApplicantPhone))
            {
                var trimmedPhone = dto.ApplicantPhone.Trim();
                if (!UserService.IsValidSriLankaPhone(trimmedPhone))
                    throw new ArgumentException("Enter a valid Sri Lankan phone number.");
                user.Phone = trimmedPhone;
                userModified = true;
            }

            if (!string.IsNullOrWhiteSpace(dto.ApplicantProfileImageUrl))
            {
                user.ProfileImageUrl = dto.ApplicantProfileImageUrl.Trim();
                userModified = true;
            }

            if (userModified)
            {
                await _userRepository.UpdateAsync(user);
            }

            profile.VehicleType = dto.VehicleType;
            profile.VehicleYear = dto.VehicleYear;
            profile.VehicleImageUrl = trimmedVehicleImage;
            profile.LicenseNumber = trimmedLicense;
            profile.VehicleRegistrationNumber = trimmedPlate;
            profile.MaxDeliveryRadiusKm = Math.Round(dto.MaxDeliveryRadiusKm, 1);

            if (dto.CurrentLatitude.HasValue)
                profile.CurrentLatitude = dto.CurrentLatitude.Value;
            if (dto.CurrentLongitude.HasValue)
                profile.CurrentLongitude = dto.CurrentLongitude.Value;

            if (requiresReverification)
            {
                profile.IsApproved = false;
                profile.IsAvailable = false;
                profile.Status = DriverApprovalStatus.Pending;
                profile.RejectionReason = null;
            }

            profile.UpdatedAt = DateTime.UtcNow;
            profile.User = user;

            await _driverProfileRepository.UpdateAsync(profile);
            var response = MapToDto(profile);
            response.RequiresReverification = requiresReverification;
            return response;
        }

        public async Task<DriverProfileResponseDto> GetMeAsync(string firebaseUid)
        {
            var profile = await GetDriverProfileForUserAsync(firebaseUid);
            return MapToDto(profile);
        }

        public async Task<DriverProfileResponseDto> UpdateLocationAsync(string firebaseUid, UpdateDriverLocationRequestDto dto)
        {
            if (dto.Latitude is < -90 or > 90)
                throw new ArgumentException("Latitude must be between -90 and 90.");
            if (dto.Longitude is < -180 or > 180)
                throw new ArgumentException("Longitude must be between -180 and 180.");

            var profile = await GetDriverProfileForUserAsync(firebaseUid);
            profile.CurrentLatitude = dto.Latitude;
            profile.CurrentLongitude = dto.Longitude;
            profile.UpdatedAt = DateTime.UtcNow;

            await _driverProfileRepository.UpdateAsync(profile);
            return MapToDto(profile);
        }

        public async Task<DriverProfileResponseDto> UpdateAvailabilityAsync(string firebaseUid, UpdateDriverAvailabilityRequestDto dto)
        {
            var profile = await GetDriverProfileForUserAsync(firebaseUid);

            if (dto.IsAvailable && (!profile.IsApproved || profile.Status == DriverApprovalStatus.Suspended || profile.Status == DriverApprovalStatus.Rejected))
                throw new InvalidOperationException("Only approved drivers can become available.");

            if (dto.IsAvailable && await _orderRepository.HasActiveDeliveryForDriverAsync(profile.Id))
                throw new InvalidOperationException("You already have an active assigned delivery.");

            profile.IsAvailable = dto.IsAvailable;
            profile.UpdatedAt = DateTime.UtcNow;
            await _driverProfileRepository.UpdateAsync(profile);
            return MapToDto(profile);
        }

        public async Task<IReadOnlyList<DeliveryRequestResponseDto>> GetPendingRequestsAsync(string firebaseUid)
        {
            var profile = await GetDriverProfileForUserAsync(firebaseUid);
            var now = DateTime.UtcNow;
            var requests = await _deliveryRequestRepository.GetPendingForDriverAsync(profile.Id, now);

            return requests.Select(r =>
            {
                var items = r.Order.Items?.ToList() ?? new List<OrderItem>();
                var itemCount = items.Sum(i => i.Quantity);
                var itemSummary = items.Count == 0
                    ? "Produce order"
                    : string.Join(", ", items.Take(3).Select(i => $"{i.Produce?.Title ?? "Item"} ×{i.Quantity}"))
                      + (items.Count > 3 ? $" +{items.Count - 3} more" : string.Empty);

                var (pickupLat, pickupLng) = OrderService.ResolvePickupCoordinates(r.Order);
                var produceSubtotal = OrderService.ResolveProduceSubtotal(r.Order);
                var isPrepaidOnline = OrderService.IsOrderPrepaidOnline(r.Order);
                var isCod = r.Order.PaymentMethod == PaymentMethod.CashOnDelivery;

                return new DeliveryRequestResponseDto
                {
                    Id = r.Id,
                    OrderId = r.OrderId,
                    Status = r.Status,
                    CreatedAt = r.CreatedAt,
                    ExpiresAt = r.ExpiresAt,
                    SellerStoreName = r.Order.SellerStore?.StoreName ?? string.Empty,
                    SellerStreetAddress = r.Order.SellerStore?.StreetAddress,
                    SellerCity = r.Order.SellerStore?.City,
                    SellerPhone = r.Order.SellerStore?.PhoneNumber,
                    BuyerName = r.Order.BuyerUser?.Name ?? string.Empty,
                    PickupLat = pickupLat,
                    PickupLng = pickupLng,
                    DeliveryLat = r.Order.DeliveryLat,
                    DeliveryLng = r.Order.DeliveryLng,
                    DeliveryDistanceKm = r.Order.DeliveryDistanceKm,
                    DeliveryStreet = r.Order.DeliveryStreet,
                    DeliveryCity = r.Order.DeliveryCity,
                    DeliveryDistrict = r.Order.DeliveryDistrict,
                    ContactPhone = r.Order.ContactPhone,
                    ProduceSubtotal = produceSubtotal,
                    DeliveryFee = r.Order.DeliveryFee,
                    TotalAmount = r.Order.TotalAmount,
                    CashRequiredAtPickupLkr = isCod ? produceSubtotal : 0m,
                    CashToCollectFromBuyerLkr = isCod ? r.Order.TotalAmount : 0m,
                    IsPrepaidOnline = isPrepaidOnline,
                    ItemCount = itemCount > 0 ? itemCount : 1,
                    ItemSummary = itemSummary,
                    PaymentMethod = r.Order.PaymentMethod,
                    PaymentStatus = r.Order.PaymentStatus
                };
            }).ToList();
        }

        public async Task<OrderResponseDto> AcceptDeliveryRequestAsync(string firebaseUid, Guid requestId)
        {
            var profile = await GetDriverProfileForUserAsync(firebaseUid);

            if (!profile.IsApproved || !profile.IsAvailable || profile.Status == DriverApprovalStatus.Suspended || profile.Status == DriverApprovalStatus.Rejected)
                throw new InvalidOperationException("Driver must be approved and available.");

            if (await _orderRepository.HasActiveDeliveryForDriverAsync(profile.Id))
                throw new InvalidOperationException("Driver already has an active delivery.");

            var request = await _deliveryRequestRepository.GetByIdAsync(requestId)
                ?? throw new KeyNotFoundException("Delivery request not found.");

            if (request.DriverId != profile.Id)
                throw new UnauthorizedAccessException("This request is not assigned to you.");

            if (request.Status != DeliveryRequestStatus.Pending || request.ExpiresAt <= DateTime.UtcNow)
                throw new InvalidOperationException("Delivery request is no longer pending.");

            var now = DateTime.UtcNow;
            await using var tx = await _context.Database.BeginTransactionAsync(IsolationLevel.Serializable);

            var requestRows = await _context.Database.ExecuteSqlInterpolatedAsync($@"
                UPDATE ""DeliveryRequests""
                SET ""Status"" = {"Accepted"}
                WHERE ""Id"" = {request.Id}
                  AND ""Status"" = {"Pending"}
                  AND ""ExpiresAt"" > {now};");

            if (requestRows == 0)
                throw new InvalidOperationException("Delivery request already handled.");

            var orderRows = await _context.Database.ExecuteSqlInterpolatedAsync($@"
                UPDATE ""Orders""
                SET ""AssignedDriverId"" = {profile.Id},
                    ""DeliveryStatus"" = {"Assigned"},
                    ""UpdatedAt"" = {now}
                WHERE ""Id"" = {request.OrderId}
                  AND ""AssignedDriverId"" IS NULL
                  AND ""DeliveryStatus"" = {"SearchingDriver"};");

            if (orderRows == 0)
                throw new InvalidOperationException("Order already assigned to another driver.");

            var expireOthers = await _context.DeliveryRequests
                .Where(r =>
                    r.OrderId == request.OrderId &&
                    r.Id != request.Id &&
                    r.Status == DeliveryRequestStatus.Pending)
                .ToListAsync();

            foreach (var item in expireOthers)
            {
                item.Status = DeliveryRequestStatus.Expired;
            }

            profile.IsAvailable = false;
            profile.UpdatedAt = now;
            _context.DriverProfiles.Update(profile);
            await _context.SaveChangesAsync();
            await tx.CommitAsync();

            // Detach the previously tracked order so GetByIdAsync loads fresh AssignedDriver, BuyerUser, and SellerStore.
            if (request.Order != null)
            {
                _context.Entry(request.Order).State = EntityState.Detached;
            }

            var order = await _orderRepository.GetByIdAsync(request.OrderId)
                ?? throw new KeyNotFoundException("Order not found.");

            if (order.PickupLat == 0d && order.PickupLng == 0d &&
                GeoUtils.TryParseLatLng(order.SellerStore?.GoogleMapsPin, out var resolvedLat, out var resolvedLng))
            {
                order.PickupLat = resolvedLat;
                order.PickupLng = resolvedLng;
                order.UpdatedAt = DateTime.UtcNow;
                await _orderRepository.UpdateAsync(order);
            }

            return OrderService.MapToDto(order);
        }

        public async Task<IReadOnlyList<OrderResponseDto>> GetMyOrdersAsync(string firebaseUid)
        {
            var profile = await GetDriverProfileForUserAsync(firebaseUid);
            var orders = await _orderRepository.GetByAssignedDriverIdAsync(profile.Id);
            return orders.Select(OrderService.MapToDto).ToList();
        }

        public async Task<DriverActiveDeliveryResponseDto> GetActiveDeliveryAsync(string firebaseUid)
        {
            var profile = await GetDriverProfileForUserAsync(firebaseUid);
            var orders = await _orderRepository.GetByAssignedDriverIdAsync(profile.Id);
            var activeOrder = orders.FirstOrDefault(o =>
                o.FulfillmentType == OrderFulfillmentType.Delivery &&
                (o.DeliveryStatus == DeliveryStatus.Assigned || o.DeliveryStatus == DeliveryStatus.PickedUp));

            var response = new DriverActiveDeliveryResponseDto
            {
                HasActiveDelivery = activeOrder != null,
                Phase = "Standby",
                CurrentStep = 0,
                TotalSteps = 2,
                DriverLat = profile.CurrentLatitude,
                DriverLng = profile.CurrentLongitude,
                DriverLocationUpdatedAt = profile.UpdatedAt,
            };

            if (activeOrder == null)
                return response;

            var dto = OrderService.MapToDto(activeOrder);
            var sellerAddress = string.Join(", ",
                new[] { dto.SellerStreetAddress, dto.SellerCity }
                    .Where(s => !string.IsNullOrWhiteSpace(s))
                    .Select(s => s!.Trim()));
            var buyerAddress = string.Join(", ",
                new[] { dto.DeliveryStreet, dto.DeliveryCity, dto.DeliveryDistrict }
                    .Where(s => !string.IsNullOrWhiteSpace(s))
                    .Select(s => s!.Trim()));

            var sellerTarget = BuildNavigationTarget(
                kind: "SellerPickup",
                label: "Pickup at Seller",
                name: string.IsNullOrWhiteSpace(dto.SellerStoreName) ? "Partner Store" : dto.SellerStoreName,
                address: string.IsNullOrWhiteSpace(sellerAddress) ? "Seller Store Location" : sellerAddress,
                phone: dto.SellerPhone,
                targetLat: dto.PickupLat,
                targetLng: dto.PickupLng,
                driverLat: profile.CurrentLatitude,
                driverLng: profile.CurrentLongitude);

            var buyerTarget = BuildNavigationTarget(
                kind: "BuyerDropoff",
                label: "Deliver to Buyer",
                name: string.IsNullOrWhiteSpace(dto.BuyerName) ? "Customer" : dto.BuyerName,
                address: string.IsNullOrWhiteSpace(buyerAddress) ? "Customer Delivery Address" : buyerAddress,
                phone: !string.IsNullOrWhiteSpace(dto.ContactPhone) ? dto.ContactPhone : dto.BuyerPhone,
                targetLat: dto.DeliveryLat,
                targetLng: dto.DeliveryLng,
                driverLat: profile.CurrentLatitude,
                driverLng: profile.CurrentLongitude);

            response.Order = dto;
            if (activeOrder.DeliveryStatus == DeliveryStatus.Assigned)
            {
                response.Phase = "PickupFromSeller";
                response.CurrentStep = 1;
                response.ActiveTarget = sellerTarget;
                response.NextTarget = buyerTarget;
            }
            else
            {
                response.Phase = "DeliverToBuyer";
                response.CurrentStep = 2;
                response.ActiveTarget = buyerTarget;
                response.NextTarget = null;
            }

            return response;
        }

        private static DriverNavigationTargetDto BuildNavigationTarget(
            string kind,
            string label,
            string name,
            string address,
            string? phone,
            double targetLat,
            double targetLng,
            double driverLat,
            double driverLng)
        {
            double? distanceKm = null;
            int? estimatedMinutes = null;

            var hasDriverCoords = driverLat != 0d || driverLng != 0d;
            var hasTargetCoords = targetLat != 0d || targetLng != 0d;
            if (hasDriverCoords && hasTargetCoords)
            {
                var km = GeoUtils.HaversineDistanceKm(driverLat, driverLng, targetLat, targetLng);
                distanceKm = Math.Round(km, 2);
                // Road-factor estimate (~1.25x Haversine at ~26 km/h urban speed, minimum 1 min)
                estimatedMinutes = Math.Max(1, (int)Math.Ceiling((km * 1.25d / 26d) * 60d));
            }

            return new DriverNavigationTargetDto
            {
                Kind = kind,
                Label = label,
                Name = name,
                Address = address,
                Phone = phone,
                Latitude = targetLat,
                Longitude = targetLng,
                DistanceFromDriverKm = distanceKm,
                EstimatedMinutes = estimatedMinutes
            };
        }

        public async Task<OrderResponseDto> UpdateOrderStatusAsync(string firebaseUid, Guid orderId, UpdateDriverOrderStatusRequestDto dto)
        {
            var profile = await GetDriverProfileForUserAsync(firebaseUid);
            var order = await _orderRepository.GetByIdAsync(orderId)
                ?? throw new KeyNotFoundException("Order not found.");

            if (order.AssignedDriverId != profile.Id)
                throw new UnauthorizedAccessException("You can only update orders assigned to you.");

            if (order.FulfillmentType != OrderFulfillmentType.Delivery)
                throw new InvalidOperationException("Only delivery orders can be updated by drivers.");

            var now = DateTime.UtcNow;

            switch (dto.DeliveryStatus)
            {
                case DeliveryStatus.PickedUp:
                    if (order.DeliveryStatus != DeliveryStatus.Assigned)
                        throw new InvalidOperationException("Order must be assigned before pickup.");
                    order.DeliveryStatus = DeliveryStatus.PickedUp;
                    if (order.PaymentMethod == PaymentMethod.CashOnDelivery)
                    {
                        order.CashPaidToSellerAtPickup = true;
                        order.CashPaidToSellerAt = now;
                    }
                    break;

                case DeliveryStatus.Delivered:
                    if (order.DeliveryStatus != DeliveryStatus.PickedUp && order.DeliveryStatus != DeliveryStatus.Assigned)
                        throw new InvalidOperationException("Order must be picked up before delivery.");
                    order.DeliveryStatus = DeliveryStatus.Delivered;
                    order.Status = OrderStatus.Delivered;
                    order.CompletedAt ??= now;
                    profile.IsAvailable = true;
                    profile.CompletedDeliveriesCount += 1;
                    profile.UpdatedAt = now;
                    _context.DriverProfiles.Update(profile);
                    break;

                case DeliveryStatus.Cancelled:
                    if (order.DeliveryStatus == DeliveryStatus.Assigned)
                    {
                        // Cancellation before pickup: re-broadcast to other drivers.
                        order.AssignedDriverId = null;
                        order.DeliveryStatus = DeliveryStatus.SearchingDriver;
                        order.Status = OrderStatus.SellerConfirmed;
                        profile.IsAvailable = true;
                        profile.UpdatedAt = now;
                        _context.DriverProfiles.Update(profile);
                        _context.Orders.Update(order);
                        await _context.SaveChangesAsync();
                        await _orderService.BroadcastDeliveryRequestsAsync(order.Id, profile.Id);

                        var refreshed = await _orderRepository.GetByIdAsync(orderId)
                            ?? throw new KeyNotFoundException("Order not found.");
                        return OrderService.MapToDto(refreshed);
                    }

                    if (order.DeliveryStatus == DeliveryStatus.PickedUp)
                    {
                        // Cancellation after pickup: flag for admin review.
                        order.DeliveryStatus = DeliveryStatus.Cancelled;
                        order.RequiresAdminReview = true;
                        order.AdminReviewReason = "Driver cancelled after pickup.";
                        order.AssignedDriverId = null;
                        order.Status = OrderStatus.SellerConfirmed;
                        profile.IsAvailable = true;
                        profile.UpdatedAt = now;
                        _context.DriverProfiles.Update(profile);
                    }
                    else
                    {
                        throw new InvalidOperationException("Only assigned or picked up deliveries can be cancelled.");
                    }
                    break;

                default:
                    throw new InvalidOperationException("Drivers can only set PickedUp, Delivered, or Cancelled.");
            }

            order.UpdatedAt = now;
            _context.Orders.Update(order);
            await _context.SaveChangesAsync();

            return OrderService.MapToDto(order);
        }

        private async Task<DriverProfile> GetDriverProfileForUserAsync(string firebaseUid)
        {
            var user = await _userRepository.GetByFirebaseUidAsync(firebaseUid)
                ?? throw new KeyNotFoundException("User not found.");

            return await _driverProfileRepository.GetByUserIdAsync(user.Id)
                ?? throw new KeyNotFoundException("Driver profile not found.");
        }

        public static DriverProfileResponseDto MapToDto(DriverProfile profile)
        {
            var effectiveStatus = profile.IsApproved && profile.Status == DriverApprovalStatus.Pending
                ? DriverApprovalStatus.Approved
                : profile.Status;

            return new DriverProfileResponseDto
            {
                Id = profile.Id,
                UserId = profile.UserId,
                ApplicantName = profile.User?.Name ?? string.Empty,
                ApplicantEmail = profile.User?.Email ?? string.Empty,
                ApplicantPhone = profile.User?.Phone ?? string.Empty,
                ApplicantProfileImageUrl = profile.User?.ProfileImageUrl,
                VehicleType = profile.VehicleType,
                VehicleYear = profile.VehicleYear,
                VehicleImageUrl = profile.VehicleImageUrl,
                LicenseNumber = profile.LicenseNumber,
                NicFrontImageUrl = profile.NicFrontImageUrl,
                NicBackImageUrl = profile.NicBackImageUrl,
                VehicleRegistrationNumber = profile.VehicleRegistrationNumber,
                IsApproved = profile.IsApproved,
                Status = effectiveStatus,
                RejectionReason = profile.RejectionReason,
                IsAvailable = profile.IsAvailable,
                CurrentLatitude = profile.CurrentLatitude,
                CurrentLongitude = profile.CurrentLongitude,
                MaxDeliveryRadiusKm = profile.MaxDeliveryRadiusKm,
                Rating = profile.Rating,
                CompletedDeliveriesCount = profile.CompletedDeliveriesCount,
                CreatedAt = profile.CreatedAt,
                UpdatedAt = profile.UpdatedAt
            };
        }

        private static void ValidateApplyRequest(DriverApplyRequestDto dto)
        {
            if (!Enum.IsDefined(dto.VehicleType))
                throw new ArgumentException("Vehicle type must be Bicycle, Bike, Car, or Van.");
            if (dto.VehicleYear < 1990 || dto.VehicleYear > DateTime.UtcNow.Year + 1)
                throw new ArgumentException($"Vehicle year must be between 1990 and {DateTime.UtcNow.Year + 1}.");
            if (string.IsNullOrWhiteSpace(dto.VehicleImageUrl))
                throw new ArgumentException("Vehicle image is required.");
            if (string.IsNullOrWhiteSpace(dto.LicenseNumber))
                throw new ArgumentException("License number is required.");
            if (string.IsNullOrWhiteSpace(dto.NicFrontImageUrl))
                throw new ArgumentException("NIC front image is required.");
            if (string.IsNullOrWhiteSpace(dto.NicBackImageUrl))
                throw new ArgumentException("NIC back image is required.");
            if (string.IsNullOrWhiteSpace(dto.VehicleRegistrationNumber))
                throw new ArgumentException("Vehicle registration number is required.");
            if (dto.CurrentLatitude.HasValue && dto.CurrentLatitude.Value is < -90 or > 90)
                throw new ArgumentException("Latitude must be between -90 and 90.");
            if (dto.CurrentLongitude.HasValue && dto.CurrentLongitude.Value is < -180 or > 180)
                throw new ArgumentException("Longitude must be between -180 and 180.");
            if (dto.MaxDeliveryRadiusKm.HasValue && (dto.MaxDeliveryRadiusKm.Value < 2 || dto.MaxDeliveryRadiusKm.Value > 5))
                throw new ArgumentException("Max delivery radius must be between 2km and 5km.");
        }
    }
}
