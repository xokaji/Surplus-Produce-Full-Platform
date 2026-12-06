using System.Globalization;
using System.Net;
using System.Net.Http.Headers;
using System.Net.Http.Json;
using System.Security.Cryptography;
using System.Text;
using System.Text.Json;
using System.Text.Json.Serialization;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Options;
using SurplusPlatformApi.src.Application.DTOs;
using SurplusPlatformApi.src.Application.Interfaces;
using SurplusPlatformApi.src.Domain.Entities;
using SurplusPlatformApi.src.Domain.Enums;
using SurplusPlatformApi.src.Infrastructure.Persistence;
using Xunit;

namespace SurplusPlatformApi.FunctionalTests
{
    [Collection("FunctionalDatabase")]
    public class HybridPaymentTests : IAsyncLifetime
    {
        private static readonly JsonSerializerOptions JsonOptions = new(JsonSerializerDefaults.Web)
        {
            Converters = { new JsonStringEnumConverter() }
        };

        private readonly FunctionalTestSuiteFixture _dbFixture;
        private CustomWebApplicationFactory _factory = null!;

        public HybridPaymentTests(FunctionalTestSuiteFixture dbFixture)
        {
            _dbFixture = dbFixture;
        }

        public async Task InitializeAsync()
        {
            _factory = new CustomWebApplicationFactory();
            await _dbFixture.ResetDatabaseAsync();
        }

        public async Task DisposeAsync()
        {
            await _factory.DisposeAsync();
        }

        private HttpClient CreateAuthenticatedClient(string token)
        {
            var client = _factory.CreateClient();
            client.DefaultRequestHeaders.Authorization = new AuthenticationHeaderValue("Bearer", token);
            return client;
        }

        private static string TokenFor(User user, string? role = null)
            => $"token:{user.FirebaseUid}:{user.Email}:{role ?? string.Empty}";

        private async Task<(User Buyer, User Seller, User Driver, User Admin, SellerStore Store, Produce Produce)> SeedMarketplaceAsync(
            decimal producePrice = 500m,
            double stock = 50d,
            bool seedDriver = true)
        {
            using var scope = _factory.Services.CreateScope();
            var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
            var now = DateTime.UtcNow;

            var buyer = new User
            {
                Id = Guid.NewGuid(),
                FirebaseUid = $"uid-buyer-{Guid.NewGuid():N}",
                Name = "Nimali Buyer",
                Email = $"buyer-{Guid.NewGuid():N}@surplify.lk",
                Phone = "+94771234567",
                AddressLine1 = "15 High Level Road",
                City = "Nugegoda",
                Country = "Sri Lanka",
                PostalCode = "10250",
                ProfileCompleted = true,
                LastActiveMode = UserMode.Buyer,
                CreatedAt = now
            };

            var seller = new User
            {
                Id = Guid.NewGuid(),
                FirebaseUid = $"uid-seller-{Guid.NewGuid():N}",
                Name = "Kamal Seller",
                Email = $"seller-{Guid.NewGuid():N}@surplify.lk",
                Phone = "+94772345678",
                AddressLine1 = "22 Nawala Road",
                City = "Colombo",
                Country = "Sri Lanka",
                PostalCode = "00500",
                ProfileCompleted = true,
                LastActiveMode = UserMode.Seller,
                CreatedAt = now
            };

            var driver = new User
            {
                Id = Guid.NewGuid(),
                FirebaseUid = $"uid-driver-{Guid.NewGuid():N}",
                Name = "Kasun Driver",
                Email = $"driver-{Guid.NewGuid():N}@surplify.lk",
                Phone = "+94773456789",
                AddressLine1 = "88 Galle Road",
                City = "Colombo",
                Country = "Sri Lanka",
                PostalCode = "00400",
                ProfileCompleted = true,
                LastActiveMode = UserMode.Driver,
                CreatedAt = now
            };

            var admin = new User
            {
                Id = Guid.NewGuid(),
                FirebaseUid = $"uid-admin-{Guid.NewGuid():N}",
                Name = "Admin User",
                Email = $"admin-{Guid.NewGuid():N}@surplify.lk",
                Phone = "+94774567890",
                AddressLine1 = "1 Admin Plaza",
                City = "Colombo",
                Country = "Sri Lanka",
                PostalCode = "00100",
                ProfileCompleted = true,
                LastActiveMode = UserMode.Buyer,
                CreatedAt = now
            };

            var store = new SellerStore
            {
                Id = Guid.NewGuid(),
                UserId = seller.Id,
                StoreName = "Green Valley Surplus",
                StoreDescription = "Fresh local surplus produce",
                OwnerFullName = "Kamal Seller",
                PhoneNumber = "+94772345678",
                Email = seller.Email,
                StreetAddress = "22 Nawala Road",
                City = "Colombo",
                District = "Colombo",
                GoogleMapsPin = "6.8850,79.8850",
                BusinessType = BusinessType.HomeFarmer,
                BusinessRegistration = $"BR-{Guid.NewGuid():N}"[..12],
                FoodSafetyAgreementAccepted = true,
                Status = SellerStatus.Approved,
                CreatedAt = now
            };

            var produce = new Produce
            {
                Id = Guid.NewGuid(),
                SellerStoreId = store.Id,
                Title = "Organic Surplus Carrots",
                Description = "Fresh harvest carrots",
                Category = ProduceCategory.Vegetables,
                SubType = "Root",
                Price = producePrice,
                Unit = UnitType.Kg,
                StockQuantity = stock,
                ExpiryDate = now.AddDays(10),
                HarvestDate = now.AddHours(-6),
                IsOrganic = true,
                MainImageUrl = "/uploads/sample.jpg",
                VisibilityStatus = ProduceVisibilityStatus.Published,
                CreatedAt = now,
                UpdatedAt = now
            };

            db.Users.AddRange(buyer, seller, driver, admin);
            db.SellerStores.Add(store);
            db.Produces.Add(produce);

            if (seedDriver)
            {
                db.DriverProfiles.Add(new DriverProfile
                {
                    Id = Guid.NewGuid(),
                    UserId = driver.Id,
                    VehicleType = VehicleType.Bike,
                    VehicleYear = 2022,
                    VehicleImageUrl = "/uploads/bike.jpg",
                    LicenseNumber = "DL-998877",
                    NicFrontImageUrl = "/uploads/nic-f.jpg",
                    NicBackImageUrl = "/uploads/nic-b.jpg",
                    VehicleRegistrationNumber = "WP-ABC-1234",
                    IsApproved = true,
                    Status = DriverApprovalStatus.Approved,
                    IsAvailable = true,
                    CurrentLatitude = 6.8860,
                    CurrentLongitude = 79.8860,
                    MaxDeliveryRadiusKm = 5d,
                    CreatedAt = now,
                    UpdatedAt = now
                });
            }

            await db.SaveChangesAsync();
            return (buyer, seller, driver, admin, store, produce);
        }

        [Fact]
        public async Task Hybrid_01_CodMethod1_EnforcesCap_And_ComputesExactSubtotalAtPickupAndTotalAtDoorstep()
        {
            var (buyer, seller, driver, _, _, produce) = await SeedMarketplaceAsync(producePrice: 1000m, stock: 20);
            var buyerClient = CreateAuthenticatedClient(TokenFor(buyer));
            var sellerClient = CreateAuthenticatedClient(TokenFor(seller));
            var driverClient = CreateAuthenticatedClient(TokenFor(driver));

            // 1. Over-cap COD delivery (6 x 1000 = 6000 > 5000 cap) must be rejected
            var addOverRes = await buyerClient.PutAsJsonAsync($"/api/cart/items/{produce.Id}", new { quantity = 6 });
            Assert.Equal(HttpStatusCode.OK, addOverRes.StatusCode);
            var overCapRes = await buyerClient.PostAsJsonAsync("/api/orders", new PlaceOrderRequestDto
            {
                FulfillmentType = OrderFulfillmentType.Delivery,
                PaymentMethod = PaymentMethod.CashOnDelivery,
                DeliveryStreet = "15 High Level Rd",
                DeliveryCity = "Nugegoda",
                ContactPhone = "+94771234567",
                DeliveryLat = 6.8750,
                DeliveryLng = 79.8900
            });
            Assert.Equal(HttpStatusCode.BadRequest, overCapRes.StatusCode);

            // 2. Replace cart with valid COD delivery (2 x 1000 = LKR 2,000 <= 5,000 cap)
            var setValidRes = await buyerClient.PutAsJsonAsync($"/api/cart/items/{produce.Id}", new { quantity = 2 });
            Assert.Equal(HttpStatusCode.OK, setValidRes.StatusCode);

            var orderRes = await buyerClient.PostAsJsonAsync("/api/orders", new PlaceOrderRequestDto
            {
                FulfillmentType = OrderFulfillmentType.Delivery,
                PaymentMethod = PaymentMethod.CashOnDelivery,
                DeliveryStreet = "15 High Level Rd",
                DeliveryCity = "Nugegoda",
                ContactPhone = "+94771234567",
                DeliveryLat = 6.8750,
                DeliveryLng = 79.8900
            });
            Assert.Equal(HttpStatusCode.OK, orderRes.StatusCode);
            var order = await orderRes.Content.ReadFromJsonAsync<OrderResponseDto>(JsonOptions);
            Assert.NotNull(order);
            Assert.Equal(PaymentMethod.CashOnDelivery, order!.PaymentMethod);
            Assert.Equal(PaymentStatus.NotRequired, order.PaymentStatus);
            Assert.Equal(2000m, order.ProduceSubtotal);
            Assert.True(order.DeliveryFee >= 60m);
            Assert.Equal(2000m + order.DeliveryFee, order.TotalAmount);
            Assert.Equal(2000m, order.CashRequiredAtPickupLkr);
            Assert.Equal(order.TotalAmount, order.CashToCollectFromBuyerLkr);
            Assert.False(order.IsPrepaidOnline);

            // 3. Seller accepts -> Driver broadcast shows exact Method 1 cash float
            var acceptRes = await sellerClient.PutAsync($"/api/orders/{order.Id}/accept", null);
            Assert.Equal(HttpStatusCode.OK, acceptRes.StatusCode);

            var pendingReqs = await driverClient.GetFromJsonAsync<List<DeliveryRequestResponseDto>>(
                "/api/driver/requests/pending", JsonOptions);
            Assert.NotNull(pendingReqs);
            Assert.Single(pendingReqs!);
            Assert.Equal(2000m, pendingReqs[0].CashRequiredAtPickupLkr);
            Assert.Equal(order.TotalAmount, pendingReqs[0].CashToCollectFromBuyerLkr);
            Assert.False(pendingReqs[0].IsPrepaidOnline);

            var driverAcceptRes = await driverClient.PutAsync($"/api/driver/requests/{pendingReqs[0].Id}/accept", null);
            Assert.Equal(HttpStatusCode.OK, driverAcceptRes.StatusCode);

            // 4. Seller DriverPickup QR MUST show ProduceSubtotal (LKR 2,000), NOT TotalAmount!
            var pickupQr = await sellerClient.GetFromJsonAsync<OrderQrTokenResponseDto>(
                $"/api/orders/{order.Id}/qr-token?stage=DriverPickup", JsonOptions);
            Assert.NotNull(pickupQr);
            Assert.Equal(2000m, pickupQr!.AmountToCollectLkr);

            var pickupScanRes = await driverClient.PostAsJsonAsync("/api/orders/verify-qr", new VerifyOrderQrRequestDto
            {
                Stage = OrderQrStage.DriverPickup,
                QrPayload = pickupQr.QrPayload
            });
            Assert.Equal(HttpStatusCode.OK, pickupScanRes.StatusCode);
            var afterPickup = await pickupScanRes.Content.ReadFromJsonAsync<OrderResponseDto>(JsonOptions);
            Assert.True(afterPickup!.CashPaidToSellerAtPickup);

            // 5. Buyer Delivery QR MUST show TotalAmount (Subtotal + DeliveryFee)
            var deliveryQr = await buyerClient.GetFromJsonAsync<OrderQrTokenResponseDto>(
                $"/api/orders/{order.Id}/qr-token?stage=BuyerDelivery", JsonOptions);
            Assert.NotNull(deliveryQr);
            Assert.Equal(order.TotalAmount, deliveryQr!.AmountToCollectLkr);

            var deliveryScanRes = await driverClient.PostAsJsonAsync("/api/orders/verify-qr", new VerifyOrderQrRequestDto
            {
                Stage = OrderQrStage.BuyerDelivery,
                QrPayload = deliveryQr.QrPayload
            });
            Assert.Equal(HttpStatusCode.OK, deliveryScanRes.StatusCode);

            // 6. COD orders stay out of online withdrawable wallet, but appear in COD stats!
            var sellerWallet = await sellerClient.GetFromJsonAsync<WalletSummaryDto>("/api/wallet/me?role=Seller", JsonOptions);
            var driverWallet = await driverClient.GetFromJsonAsync<WalletSummaryDto>("/api/wallet/me?role=Driver", JsonOptions);
            Assert.Equal(0m, sellerWallet!.AvailableBalance);
            Assert.Equal(2000m, sellerWallet.LifetimeCodEarned);
            Assert.Equal(0m, driverWallet!.AvailableBalance);
            Assert.Equal(order.DeliveryFee, driverWallet.LifetimeCodEarned);
        }

        [Fact]
        public async Task Hybrid_02_OnlinePayHereMethod2_Webhook_IdempotentSettlement_And_AdminPayoutLifecycle()
        {
            var (buyer, seller, driver, admin, _, produce) = await SeedMarketplaceAsync(producePrice: 1200m, stock: 20);
            var buyerClient = CreateAuthenticatedClient(TokenFor(buyer));
            var sellerClient = CreateAuthenticatedClient(TokenFor(seller));
            var driverClient = CreateAuthenticatedClient(TokenFor(driver));
            var adminClient = CreateAuthenticatedClient(TokenFor(admin, "Admin"));
            var anonClient = _factory.CreateClient();

            // 1. Place OnlinePayHere delivery order above COD cap (5 x 1200 = LKR 6,000) -> allowed!
            var addRes = await buyerClient.PutAsJsonAsync($"/api/cart/items/{produce.Id}", new { quantity = 5 });
            Assert.Equal(HttpStatusCode.OK, addRes.StatusCode);
            var orderRes = await buyerClient.PostAsJsonAsync("/api/orders", new PlaceOrderRequestDto
            {
                FulfillmentType = OrderFulfillmentType.Delivery,
                PaymentMethod = PaymentMethod.OnlinePayHere,
                DeliveryStreet = "15 High Level Rd",
                DeliveryCity = "Nugegoda",
                ContactPhone = "+94771234567",
                DeliveryLat = 6.8750,
                DeliveryLng = 79.8900
            });
            Assert.Equal(HttpStatusCode.OK, orderRes.StatusCode);
            var order = await orderRes.Content.ReadFromJsonAsync<OrderResponseDto>(JsonOptions);
            Assert.NotNull(order);
            Assert.Equal(PaymentMethod.OnlinePayHere, order!.PaymentMethod);
            Assert.Equal(PaymentStatus.Pending, order.PaymentStatus);

            // 2. Unpaid online order is hidden from seller queue & blocked from accept
            var sellerQueueBeforePay = await sellerClient.GetFromJsonAsync<List<OrderResponseDto>>("/api/orders/store", JsonOptions);
            Assert.Empty(sellerQueueBeforePay!);

            var blockedAccept = await sellerClient.PutAsync($"/api/orders/{order.Id}/accept", null);
            Assert.Equal(HttpStatusCode.BadRequest, blockedAccept.StatusCode);

            // 3. Initiate PayHere checkout
            var initRes = await buyerClient.PostAsync($"/api/payments/payhere/initiate/{order.Id}", null);
            Assert.Equal(HttpStatusCode.OK, initRes.StatusCode);
            var session = await initRes.Content.ReadFromJsonAsync<PayHereInitiateResponseDto>(JsonOptions);
            Assert.NotNull(session);
            Assert.False(string.IsNullOrWhiteSpace(session!.Hash));

            // 4. Anonymous PayHere notify webhook rejects invalid MD5 signature
            var badForm = new FormUrlEncodedContent(new Dictionary<string, string>
            {
                ["merchant_id"] = session.MerchantId,
                ["order_id"] = order.Id.ToString("D"),
                ["payment_id"] = "PH-TEST-001",
                ["payhere_amount"] = session.AmountFormatted,
                ["payhere_currency"] = "LKR",
                ["status_code"] = "2",
                ["md5sig"] = "INVALID_SIGNATURE"
            });
            var badNotifyRes = await anonClient.PostAsync("/api/payments/payhere/notify", badForm);
            Assert.Equal(HttpStatusCode.BadRequest, badNotifyRes.StatusCode);

            // 5. Valid MD5 signature transitions order to Paid (idempotently)
            string secret;
            using (var scope = _factory.Services.CreateScope())
            {
                secret = scope.ServiceProvider.GetRequiredService<IOptions<PayHereConfig>>().Value.MerchantSecret;
            }
            var validSig = ComputePayHereNotifySig(session.MerchantId, order.Id.ToString("D"), session.AmountFormatted, "LKR", "2", secret);
            var validPayload = new Dictionary<string, string>
            {
                ["merchant_id"] = session.MerchantId,
                ["order_id"] = order.Id.ToString("D"),
                ["payment_id"] = "PH-TEST-999",
                ["payhere_amount"] = session.AmountFormatted,
                ["payhere_currency"] = "LKR",
                ["status_code"] = "2",
                ["md5sig"] = validSig
            };
            var okNotify1 = await anonClient.PostAsync("/api/payments/payhere/notify", new FormUrlEncodedContent(validPayload));
            var okNotify2 = await anonClient.PostAsync("/api/payments/payhere/notify", new FormUrlEncodedContent(validPayload));
            Assert.Equal(HttpStatusCode.OK, okNotify1.StatusCode);
            Assert.Equal(HttpStatusCode.OK, okNotify2.StatusCode);

            // 6. Seller accepts -> Driver broadcast shows LKR 0 cash needed
            var acceptRes = await sellerClient.PutAsync($"/api/orders/{order.Id}/accept", null);
            Assert.Equal(HttpStatusCode.OK, acceptRes.StatusCode);

            var pendingReqs = await driverClient.GetFromJsonAsync<List<DeliveryRequestResponseDto>>("/api/driver/requests/pending", JsonOptions);
            Assert.Single(pendingReqs!);
            Assert.True(pendingReqs![0].IsPrepaidOnline);
            Assert.Equal(0m, pendingReqs[0].CashRequiredAtPickupLkr);
            Assert.Equal(0m, pendingReqs[0].CashToCollectFromBuyerLkr);

            await driverClient.PutAsync($"/api/driver/requests/{pendingReqs[0].Id}/accept", null);

            // 7. Both QR stages show LKR 0 due
            var pickupQr = await sellerClient.GetFromJsonAsync<OrderQrTokenResponseDto>($"/api/orders/{order.Id}/qr-token?stage=DriverPickup", JsonOptions);
            Assert.Equal(0m, pickupQr!.AmountToCollectLkr);
            await driverClient.PostAsJsonAsync("/api/orders/verify-qr", new VerifyOrderQrRequestDto { Stage = OrderQrStage.DriverPickup, QrPayload = pickupQr.QrPayload });

            var deliveryQr = await buyerClient.GetFromJsonAsync<OrderQrTokenResponseDto>($"/api/orders/{order.Id}/qr-token?stage=BuyerDelivery", JsonOptions);
            Assert.Equal(0m, deliveryQr!.AmountToCollectLkr);
            var completeRes = await driverClient.PostAsJsonAsync("/api/orders/verify-qr", new VerifyOrderQrRequestDto { Stage = OrderQrStage.BuyerDelivery, QrPayload = deliveryQr.QrPayload });
            Assert.Equal(HttpStatusCode.OK, completeRes.StatusCode);
            var completedOrder = await completeRes.Content.ReadFromJsonAsync<OrderResponseDto>(JsonOptions);
            Assert.True(completedOrder!.IsSettled);

            // 8. Verify idempotency: second SettleCompletedOrderAsync call returns false and does not double-credit
            using (var scope = _factory.Services.CreateScope())
            {
                var settlement = scope.ServiceProvider.GetRequiredService<ISettlementService>();
                var secondSettled = await settlement.SettleCompletedOrderAsync(order.Id);
                Assert.False(secondSettled);
            }

            var sellerWallet = await sellerClient.GetFromJsonAsync<WalletSummaryDto>("/api/wallet/me?role=Seller", JsonOptions);
            var driverWallet = await driverClient.GetFromJsonAsync<WalletSummaryDto>("/api/wallet/me?role=Driver", JsonOptions);
            Assert.Equal(6000m, sellerWallet!.AvailableBalance);
            Assert.Equal(order.DeliveryFee, driverWallet!.AvailableBalance);

            // 9. Bank details + Payout request + Admin Reject (balance restored) + Re-request + Admin Mark Paid
            var bankRes = await sellerClient.PutAsJsonAsync("/api/wallet/bank-details", new UpdateWalletBankDetailsDto
            {
                Role = WalletRole.Seller,
                BankName = "Commercial Bank",
                BankBranch = "Nugegoda",
                AccountHolderName = "Kamal Seller",
                AccountNumber = "8001234567"
            });
            Assert.Equal(HttpStatusCode.OK, bankRes.StatusCode);

            var payout1Res = await sellerClient.PostAsJsonAsync("/api/wallet/payout-requests", new CreatePayoutRequestDto
            {
                Role = WalletRole.Seller,
                Amount = 2000m
            });
            Assert.Equal(HttpStatusCode.OK, payout1Res.StatusCode);
            var payout1 = await payout1Res.Content.ReadFromJsonAsync<PayoutRequestDto>(JsonOptions);

            // Reject -> restores balance to 6000
            var rejectRes = await adminClient.PutAsJsonAsync($"/api/admin/finance/payouts/{payout1!.Id}/reject", new ProcessFinanceActionDto
            {
                Note = "Invalid branch code"
            });
            Assert.Equal(HttpStatusCode.OK, rejectRes.StatusCode);
            var sellerAfterReject = await sellerClient.GetFromJsonAsync<WalletSummaryDto>("/api/wallet/me?role=Seller", JsonOptions);
            Assert.Equal(6000m, sellerAfterReject!.AvailableBalance);
            Assert.Equal(0m, sellerAfterReject.PendingPayoutBalance);

            // Re-submit & Mark Paid
            var payout2Res = await sellerClient.PostAsJsonAsync("/api/wallet/payout-requests", new CreatePayoutRequestDto
            {
                Role = WalletRole.Seller,
                Amount = 3500m
            });
            var payout2 = await payout2Res.Content.ReadFromJsonAsync<PayoutRequestDto>(JsonOptions);
            var paidRes = await adminClient.PutAsJsonAsync($"/api/admin/finance/payouts/{payout2!.Id}/mark-paid", new ProcessFinanceActionDto
            {
                ReferenceNumber = "CEFT-2026-0091",
                Note = "Transferred via CEFT"
            });
            Assert.Equal(HttpStatusCode.OK, paidRes.StatusCode);

            var sellerAfterPaid = await sellerClient.GetFromJsonAsync<WalletSummaryDto>("/api/wallet/me?role=Seller", JsonOptions);
            Assert.Equal(2500m, sellerAfterPaid!.AvailableBalance);
            Assert.Equal(0m, sellerAfterPaid.PendingPayoutBalance);
        }

        [Fact]
        public async Task Hybrid_03_OnlineRefundFlows_SellerRejectFullRefund_And_SwitchToPickupPartialFeeRefund()
        {
            // Seed WITHOUT drivers so Seller accept triggers DriverNotAvailable -> SwitchToPickup!
            var (buyer, seller, _, admin, _, produce) = await SeedMarketplaceAsync(producePrice: 800m, stock: 20, seedDriver: false);
            var buyerClient = CreateAuthenticatedClient(TokenFor(buyer));
            var sellerClient = CreateAuthenticatedClient(TokenFor(seller));
            var adminClient = CreateAuthenticatedClient(TokenFor(admin, "Admin"));

            // Case A: Seller rejects paid online order -> full refund queued
            await buyerClient.PutAsJsonAsync($"/api/cart/items/{produce.Id}", new { quantity = 1 });
            var orderARes = await buyerClient.PostAsJsonAsync("/api/orders", new PlaceOrderRequestDto
            {
                FulfillmentType = OrderFulfillmentType.Pickup,
                PaymentMethod = PaymentMethod.OnlinePayHere
            });
            var orderA = await orderARes.Content.ReadFromJsonAsync<OrderResponseDto>(JsonOptions);
            await buyerClient.PostAsync($"/api/payments/payhere/sandbox-complete/{orderA!.Id}", null);

            var rejectA = await sellerClient.PutAsJsonAsync($"/api/orders/{orderA.Id}/reject", new RejectOrderRequestDto { Reason = "Damaged batch" });
            Assert.Equal(HttpStatusCode.OK, rejectA.StatusCode);
            var rejectedDto = await rejectA.Content.ReadFromJsonAsync<OrderResponseDto>(JsonOptions);
            Assert.Equal(PaymentStatus.RefundPending, rejectedDto!.PaymentStatus);

            // Case B: Paid online delivery -> no driver available -> SwitchToPickup -> partial DeliveryFee refund queued
            await buyerClient.PutAsJsonAsync($"/api/cart/items/{produce.Id}", new { quantity = 2 });
            var orderBRes = await buyerClient.PostAsJsonAsync("/api/orders", new PlaceOrderRequestDto
            {
                FulfillmentType = OrderFulfillmentType.Delivery,
                PaymentMethod = PaymentMethod.OnlinePayHere,
                DeliveryStreet = "15 High Level Rd",
                DeliveryCity = "Nugegoda",
                ContactPhone = "+94771234567",
                DeliveryLat = 6.8750,
                DeliveryLng = 79.8900
            });
            var orderB = await orderBRes.Content.ReadFromJsonAsync<OrderResponseDto>(JsonOptions);
            var expectedRefundFee = orderB!.DeliveryFee;
            Assert.True(expectedRefundFee >= 60m);

            await buyerClient.PostAsync($"/api/payments/payhere/sandbox-complete/{orderB.Id}", null);
            await sellerClient.PutAsync($"/api/orders/{orderB.Id}/accept", null);

            var switchRes = await buyerClient.PutAsync($"/api/orders/{orderB.Id}/switch-to-pickup", null);
            Assert.Equal(HttpStatusCode.OK, switchRes.StatusCode);
            var switchedDto = await switchRes.Content.ReadFromJsonAsync<OrderResponseDto>(JsonOptions);
            Assert.Equal(PaymentStatus.PartialRefundPending, switchedDto!.PaymentStatus);

            // Admin Finance Queue sees both refunds and processes them
            var refunds = await adminClient.GetFromJsonAsync<List<OnlineRefundRequestDto>>("/api/admin/finance/refunds?status=Pending", JsonOptions);
            Assert.NotNull(refunds);
            Assert.Equal(2, refunds!.Count);

            var fullRefund = refunds.Single(r => r.OrderId == orderA.Id);
            var partialRefund = refunds.Single(r => r.OrderId == orderB.Id);
            Assert.Equal(800m, fullRefund.Amount);
            Assert.Equal(expectedRefundFee, partialRefund.Amount);

            var doneFull = await adminClient.PutAsJsonAsync($"/api/admin/finance/refunds/{fullRefund.Id}/mark-refunded", new ProcessFinanceActionDto { ReferenceNumber = "RF-1001" });
            var donePartial = await adminClient.PutAsJsonAsync($"/api/admin/finance/refunds/{partialRefund.Id}/mark-refunded", new ProcessFinanceActionDto { ReferenceNumber = "RF-1002" });
            Assert.Equal(HttpStatusCode.OK, doneFull.StatusCode);
            Assert.Equal(HttpStatusCode.OK, donePartial.StatusCode);

            var statusA = await buyerClient.GetFromJsonAsync<OrderPaymentStatusDto>($"/api/payments/orders/{orderA.Id}/status", JsonOptions);
            var statusB = await buyerClient.GetFromJsonAsync<OrderPaymentStatusDto>($"/api/payments/orders/{orderB.Id}/status", JsonOptions);
            Assert.Equal(PaymentStatus.Refunded, statusA!.PaymentStatus);
            Assert.Equal(PaymentStatus.PartiallyRefunded, statusB!.PaymentStatus);
        }

        [Fact]
        public async Task Hybrid_04_PayHereNotify_AcceptsMobileSecretFirst_AndFallsBackToWebSecret()
        {
            const string mobileSecret = "TEST_MOBILE_APP_SECRET_999";
            const string webSecret = "TEST_WEB_DOMAIN_SECRET_111";

            await using var dualSecretFactory = _factory.WithWebHostBuilder(builder =>
            {
                builder.ConfigureServices(services =>
                {
                    services.PostConfigure<PayHereConfig>(cfg =>
                    {
                        cfg.MerchantId = "1239790";
                        cfg.MerchantSecret = webSecret;
                        cfg.MobileMerchantSecret = mobileSecret;
                        cfg.Sandbox = true;
                    });
                });
            });

            var (buyer, _, _, _, _, produce) = await SeedMarketplaceAsync(producePrice: 750m, stock: 20);
            var buyerClient = dualSecretFactory.CreateClient();
            buyerClient.DefaultRequestHeaders.Authorization = new AuthenticationHeaderValue("Bearer", TokenFor(buyer));
            var anonClient = dualSecretFactory.CreateClient();

            // Order 1 -> verified with MobileMerchantSecret
            await buyerClient.PutAsJsonAsync($"/api/cart/items/{produce.Id}", new { quantity = 2 });
            var order1Res = await buyerClient.PostAsJsonAsync("/api/orders", new PlaceOrderRequestDto
            {
                FulfillmentType = OrderFulfillmentType.Pickup,
                PaymentMethod = PaymentMethod.OnlinePayHere
            });
            Assert.Equal(HttpStatusCode.OK, order1Res.StatusCode);
            var order1 = await order1Res.Content.ReadFromJsonAsync<OrderResponseDto>(JsonOptions);
            Assert.NotNull(order1);

            // Initiate response must expose MobileMerchantSecret and Items additively
            var init1Res = await buyerClient.PostAsync($"/api/payments/payhere/initiate/{order1!.Id}", null);
            Assert.Equal(HttpStatusCode.OK, init1Res.StatusCode);
            var session1 = await init1Res.Content.ReadFromJsonAsync<PayHereInitiateResponseDto>(JsonOptions);
            Assert.NotNull(session1);
            Assert.Equal(mobileSecret, session1!.MobileMerchantSecret);
            Assert.False(string.IsNullOrWhiteSpace(session1.Items));
            Assert.Equal(session1.ItemsSummary, session1.Items);

            var mobileSig = ComputePayHereNotifySig(
                session1.MerchantId,
                order1.Id.ToString("D"),
                session1.AmountFormatted,
                "LKR",
                "2",
                mobileSecret);
            var mobileNotifyRes = await anonClient.PostAsync("/api/payments/payhere/notify", new FormUrlEncodedContent(new Dictionary<string, string>
            {
                ["merchant_id"] = session1.MerchantId,
                ["order_id"] = order1.Id.ToString("D"),
                ["payment_id"] = "PH-MOB-001",
                ["payhere_amount"] = session1.AmountFormatted,
                ["payhere_currency"] = "LKR",
                ["status_code"] = "2",
                ["md5sig"] = mobileSig
            }));
            Assert.Equal(HttpStatusCode.OK, mobileNotifyRes.StatusCode);

            var status1 = await buyerClient.GetFromJsonAsync<OrderPaymentStatusDto>(
                $"/api/payments/orders/{order1.Id}/status", JsonOptions);
            Assert.Equal(PaymentStatus.Paid, status1!.PaymentStatus);
            Assert.Equal("PH-MOB-001", status1.PayHerePaymentId);

            // Order 2 -> verified with fallback web MerchantSecret
            await buyerClient.PutAsJsonAsync($"/api/cart/items/{produce.Id}", new { quantity = 1 });
            var order2Res = await buyerClient.PostAsJsonAsync("/api/orders", new PlaceOrderRequestDto
            {
                FulfillmentType = OrderFulfillmentType.Pickup,
                PaymentMethod = PaymentMethod.OnlinePayHere
            });
            Assert.Equal(HttpStatusCode.OK, order2Res.StatusCode);
            var order2 = await order2Res.Content.ReadFromJsonAsync<OrderResponseDto>(JsonOptions);
            Assert.NotNull(order2);

            var init2Res = await buyerClient.PostAsync($"/api/payments/payhere/initiate/{order2!.Id}", null);
            var session2 = await init2Res.Content.ReadFromJsonAsync<PayHereInitiateResponseDto>(JsonOptions);

            var webSig = ComputePayHereNotifySig(
                session2!.MerchantId,
                order2.Id.ToString("D"),
                session2.AmountFormatted,
                "LKR",
                "2",
                webSecret);
            var webNotifyRes = await anonClient.PostAsync("/api/payments/payhere/notify", new FormUrlEncodedContent(new Dictionary<string, string>
            {
                ["merchant_id"] = session2.MerchantId,
                ["order_id"] = order2.Id.ToString("D"),
                ["payment_id"] = "PH-WEB-002",
                ["payhere_amount"] = session2.AmountFormatted,
                ["payhere_currency"] = "LKR",
                ["status_code"] = "2",
                ["md5sig"] = webSig
            }));
            Assert.Equal(HttpStatusCode.OK, webNotifyRes.StatusCode);

            var status2 = await buyerClient.GetFromJsonAsync<OrderPaymentStatusDto>(
                $"/api/payments/orders/{order2.Id}/status", JsonOptions);
            Assert.Equal(PaymentStatus.Paid, status2!.PaymentStatus);
            Assert.Equal("PH-WEB-002", status2.PayHerePaymentId);

            // Invalid secret must still be rejected
            var badSig = ComputePayHereNotifySig(
                session2.MerchantId,
                order2.Id.ToString("D"),
                session2.AmountFormatted,
                "LKR",
                "2",
                "WRONG_SECRET");
            var badNotifyRes = await anonClient.PostAsync("/api/payments/payhere/notify", new FormUrlEncodedContent(new Dictionary<string, string>
            {
                ["merchant_id"] = session2.MerchantId,
                ["order_id"] = order2.Id.ToString("D"),
                ["payment_id"] = "PH-BAD-003",
                ["payhere_amount"] = session2.AmountFormatted,
                ["payhere_currency"] = "LKR",
                ["status_code"] = "2",
                ["md5sig"] = badSig
            }));
            Assert.Equal(HttpStatusCode.BadRequest, badNotifyRes.StatusCode);
        }

        private static string ComputePayHereNotifySig(
            string merchantId,
            string orderId,
            string amount,
            string currency,
            string statusCode,
            string merchantSecret)
        {
            static string UpperMd5(string s) => Convert.ToHexString(MD5.HashData(Encoding.UTF8.GetBytes(s))).ToUpperInvariant();
            return UpperMd5($"{merchantId}{orderId}{amount}{currency}{statusCode}{UpperMd5(merchantSecret)}");
        }
    }
}
