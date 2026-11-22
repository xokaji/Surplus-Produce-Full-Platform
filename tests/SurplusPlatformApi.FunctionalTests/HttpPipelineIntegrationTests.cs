using System.Net;
using System.Net.Http.Headers;
using System.Net.Http.Json;
using System.Text.Json;
using System.Text.Json.Serialization;
using Microsoft.AspNetCore.Hosting;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;
using SixLabors.ImageSharp;
using SixLabors.ImageSharp.PixelFormats;
using SurplusPlatformApi.src.Application.DTOs;
using SurplusPlatformApi.src.Domain.Entities;
using SurplusPlatformApi.src.Domain.Enums;
using SurplusPlatformApi.src.Infrastructure.Persistence;
using Xunit;

namespace SurplusPlatformApi.FunctionalTests
{
    [Collection("FunctionalDatabase")]
    public class HttpPipelineIntegrationTests : IAsyncLifetime
    {
        private static readonly JsonSerializerOptions JsonOptions = new(JsonSerializerDefaults.Web)
        {
            Converters = { new JsonStringEnumConverter() }
        };

        private readonly FunctionalTestSuiteFixture _dbFixture;
        private CustomWebApplicationFactory _factory = null!;

        public HttpPipelineIntegrationTests(FunctionalTestSuiteFixture dbFixture)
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

        private static User BuildUser(string uid, string name, string email, bool isSuspended = false)
            => new()
            {
                Id = Guid.NewGuid(),
                FirebaseUid = uid,
                Name = name,
                Email = email,
                Phone = "+94771234567",
                AddressLine1 = "42 Duplication Road",
                City = "Colombo",
                Country = "Sri Lanka",
                PostalCode = "00400",
                ProfileCompleted = true,
                IsSuspended = isSuspended,
                LastActiveMode = UserMode.Buyer,
                CreatedAt = DateTime.UtcNow
            };

        private static SellerStore BuildApprovedStore(Guid userId, string storeName, string brCode)
            => new()
            {
                Id = Guid.NewGuid(),
                UserId = userId,
                StoreName = storeName,
                StoreDescription = "Verified surplus store",
                OwnerFullName = "Store Owner",
                PhoneNumber = "+94771112222",
                Email = $"{brCode.ToLowerInvariant()}@surplus.lk",
                StreetAddress = "10 Galle Road",
                City = "Colombo",
                District = "Colombo",
                Country = "Sri Lanka",
                GoogleMapsPin = "6.9271,79.8612",
                BusinessRegistration = brCode,
                FoodSafetyAgreementAccepted = true,
                Status = SellerStatus.Approved,
                CreatedAt = DateTime.UtcNow,
                UpdatedAt = DateTime.UtcNow
            };

        private static byte[] BuildTestPngBytes()
        {
            using var image = new Image<Rgba32>(8, 8, new Rgba32(34, 139, 34, 255));
            using var ms = new MemoryStream();
            image.SaveAsPng(ms);
            return ms.ToArray();
        }

        // FT-033: Public [AllowAnonymous] endpoint succeeds without Bearer header and emits security headers
        [Fact]
        public async Task FT_033_AllowAnonymous_ProduceCatalog_Returns200WithoutBearerToken()
        {
            using var client = _factory.CreateClient();
            var response = await client.GetAsync("/api/produce/catalog");

            Assert.Equal(HttpStatusCode.OK, response.StatusCode);
            Assert.True(response.Headers.TryGetValues("X-Content-Type-Options", out var nosniff));
            Assert.Contains("nosniff", nosniff!);
        }

        // FT-034: Suspended user is globally blocked on protected APIs with 403 ACCOUNT_SUSPENDED
        [Fact]
        public async Task FT_034_SuspendedUser_ProtectedApi_Returns403WithAccountSuspendedCode()
        {
            using (var db = new AppDbContext(_dbFixture.DbOptions))
            {
                db.Users.Add(BuildUser("uid-suspended-34", "Suspended Buyer", "susp34@surplus.lk", isSuspended: true));
                await db.SaveChangesAsync();
            }

            using var client = CreateAuthenticatedClient("token:uid-suspended-34:susp34@surplus.lk:");
            var response = await client.GetAsync("/api/orders/my");

            Assert.Equal(HttpStatusCode.Forbidden, response.StatusCode);
            var json = await response.Content.ReadAsStringAsync();
            Assert.Contains("ACCOUNT_SUSPENDED", json);
        }

        // FT-035: Driver NIC uploads are locked down to owner & Admin while marketplace images stay public
        [Fact]
        public async Task FT_035_ProtectedDriverNicUpload_EnforcesOwnerOrAdminWhileProductImagesRemainPublic()
        {
            var owner = BuildUser("uid-driver-owner", "Driver Owner", "owner@surplus.lk");
            var stranger = BuildUser("uid-stranger", "Other Buyer", "other@surplus.lk");

            using (var db = new AppDbContext(_dbFixture.DbOptions))
            {
                db.Users.AddRange(owner, stranger);
                await db.SaveChangesAsync();
            }

            using var anonClient = _factory.CreateClient();
            var env = _factory.Services.GetRequiredService<IWebHostEnvironment>();

            var nicDir = Path.Combine(env.ContentRootPath, "uploads", "driver", "nic_front", owner.FirebaseUid);
            Directory.CreateDirectory(nicDir);
            var nicFile = Path.Combine(nicDir, "test-nic.webp");
            await File.WriteAllBytesAsync(nicFile, BuildTestPngBytes());

            var prodDir = Path.Combine(env.ContentRootPath, "uploads", "produce", "main", owner.FirebaseUid);
            Directory.CreateDirectory(prodDir);
            var prodFile = Path.Combine(prodDir, "test-carrot.webp");
            await File.WriteAllBytesAsync(prodFile, BuildTestPngBytes());

            try
            {
                var nicUrl = $"/uploads/driver/nic_front/{owner.FirebaseUid}/test-nic.webp";
                var prodUrl = $"/uploads/produce/main/{owner.FirebaseUid}/test-carrot.webp";

                // Public marketplace image works anonymously
                var publicRes = await anonClient.GetAsync(prodUrl);
                Assert.Equal(HttpStatusCode.OK, publicRes.StatusCode);

                // NIC scan blocks anonymous (401) and non-owner (403)
                var anonNicRes = await anonClient.GetAsync(nicUrl);
                Assert.Equal(HttpStatusCode.Unauthorized, anonNicRes.StatusCode);

                using var strangerClient = CreateAuthenticatedClient(TokenFor(stranger));
                var strangerNicRes = await strangerClient.GetAsync(nicUrl);
                Assert.Equal(HttpStatusCode.Forbidden, strangerNicRes.StatusCode);

                // NIC scan allows owner (200) and Admin (200)
                using var ownerClient = CreateAuthenticatedClient(TokenFor(owner));
                var ownerNicRes = await ownerClient.GetAsync(nicUrl);
                Assert.Equal(HttpStatusCode.OK, ownerNicRes.StatusCode);

                using var adminClient = CreateAuthenticatedClient("admin-token");
                var adminNicRes = await adminClient.GetAsync(nicUrl);
                Assert.Equal(HttpStatusCode.OK, adminNicRes.StatusCode);
            }
            finally
            {
                if (File.Exists(nicFile)) File.Delete(nicFile);
                if (File.Exists(prodFile)) File.Delete(prodFile);
            }
        }

        // FT-036: Cloudflare X-Forwarded-Proto: https produces https:// upload URLs and shopBanner requires Admin
        [Fact]
        public async Task FT_036_ForwardedHeaders_XForwardedProtoHttps_ReturnsHttpsUploadUrl_AndBlocksNonAdminShopBanner()
        {
            var seller = BuildUser("uid-upload-36", "Seller Upload", "upload36@surplus.lk");
            using (var db = new AppDbContext(_dbFixture.DbOptions))
            {
                db.Users.Add(seller);
                await db.SaveChangesAsync();
            }

            using var sellerClient = CreateAuthenticatedClient(TokenFor(seller));
            sellerClient.DefaultRequestHeaders.Add("X-Forwarded-Proto", "https");
            sellerClient.DefaultRequestHeaders.Add("X-Forwarded-Host", "api.surplify.dpdns.org");

            using var form = new MultipartFormDataContent();
            var bytes = new ByteArrayContent(BuildTestPngBytes());
            bytes.Headers.ContentType = new MediaTypeHeaderValue("image/png");
            form.Add(bytes, "file", "fresh.png");
            form.Add(new StringContent("product"), "purpose");

            var uploadRes = await sellerClient.PostAsync("/api/uploads/images", form);
            Assert.Equal(HttpStatusCode.OK, uploadRes.StatusCode);

            var dto = await uploadRes.Content.ReadFromJsonAsync<UploadImageResponseDto>(JsonOptions);
            Assert.NotNull(dto);
            Assert.StartsWith("https://api.surplify.dpdns.org/uploads/produce/main/", dto!.Url);

            // Non-admin attempting purpose=shopBanner gets 403 Forbidden
            using var bannerForm = new MultipartFormDataContent();
            var bannerBytes = new ByteArrayContent(BuildTestPngBytes());
            bannerBytes.Headers.ContentType = new MediaTypeHeaderValue("image/png");
            bannerForm.Add(bannerBytes, "file", "banner.png");
            bannerForm.Add(new StringContent("shopBanner"), "purpose");

            var forbiddenRes = await sellerClient.PostAsync("/api/uploads/images", bannerForm);
            Assert.Equal(HttpStatusCode.Forbidden, forbiddenRes.StatusCode);
        }

        // FT-037: Near-expiry (<=36h) produce charges 50% EffectivePrice at checkout
        [Fact]
        public async Task FT_037_Checkout_NearExpiryProduce_ChargesEffectiveDiscountedPrice()
        {
            var sellerUser = BuildUser("uid-seller-37", "Seller 37", "s37@surplus.lk");
            var buyerUser = BuildUser("uid-buyer-37", "Buyer 37", "b37@surplus.lk");
            var store = BuildApprovedStore(sellerUser.Id, "Green Rescue Farm", "BR-37");
            var produce = new Produce
            {
                Id = Guid.NewGuid(),
                SellerStoreId = store.Id,
                Title = "Organic Tomatoes",
                Category = ProduceCategory.Vegetables,
                Price = 400m,
                Unit = UnitType.Kg,
                StockQuantity = 10,
                HarvestDate = DateTime.UtcNow.AddDays(-2),
                ExpiryDate = DateTime.UtcNow.AddHours(20), // <= 36h => 50% off => EffectivePrice = 200
                VisibilityStatus = ProduceVisibilityStatus.Published,
                CreatedAt = DateTime.UtcNow
            };

            using (var db = new AppDbContext(_dbFixture.DbOptions))
            {
                db.Users.AddRange(sellerUser, buyerUser);
                db.SellerStores.Add(store);
                db.Produces.Add(produce);
                db.CartItems.Add(new CartItem
                {
                    Id = Guid.NewGuid(),
                    UserId = buyerUser.Id,
                    ProduceId = produce.Id,
                    Quantity = 2,
                    CreatedAt = DateTime.UtcNow,
                    UpdatedAt = DateTime.UtcNow
                });
                await db.SaveChangesAsync();
            }

            using var buyerClient = CreateAuthenticatedClient(TokenFor(buyerUser));
            var checkoutRes = await buyerClient.PostAsJsonAsync("/api/orders", new PlaceOrderRequestDto
            {
                FulfillmentType = OrderFulfillmentType.Pickup
            });

            Assert.Equal(HttpStatusCode.OK, checkoutRes.StatusCode);
            var createdOrder = await checkoutRes.Content.ReadFromJsonAsync<OrderResponseDto>(JsonOptions);
            Assert.NotNull(createdOrder);
            Assert.Equal(400m, createdOrder!.TotalAmount); // 2 * 200 LKR (50% off 400 LKR)
            Assert.Equal(200m, createdOrder.Items[0].UnitPrice);
        }

        // FT-038: Atomic SQL stock decrement prevents negative inventory under concurrent checkouts
        [Fact]
        public async Task FT_038_ConcurrentCheckouts_AtomicStockDecrement_PreventsNegativeInventory()
        {
            var sellerUser = BuildUser("uid-seller-38", "Seller 38", "s38@surplus.lk");
            var buyerA = BuildUser("uid-buyer-38a", "Buyer 38A", "b38a@surplus.lk");
            var buyerB = BuildUser("uid-buyer-38b", "Buyer 38B", "b38b@surplus.lk");

            var store = BuildApprovedStore(sellerUser.Id, "Atomic Farm", "BR-38");
            var produce = new Produce
            {
                Id = Guid.NewGuid(),
                SellerStoreId = store.Id,
                Title = "Limited Avocados",
                Category = ProduceCategory.Fruits,
                Price = 300m,
                Unit = UnitType.Kg,
                StockQuantity = 3, // Only 3 in stock, both buyers try to buy 2 simultaneously!
                HarvestDate = DateTime.UtcNow.AddDays(-1),
                ExpiryDate = DateTime.UtcNow.AddDays(5),
                VisibilityStatus = ProduceVisibilityStatus.Published,
                CreatedAt = DateTime.UtcNow
            };

            using (var db = new AppDbContext(_dbFixture.DbOptions))
            {
                db.Users.AddRange(sellerUser, buyerA, buyerB);
                db.SellerStores.Add(store);
                db.Produces.Add(produce);
                db.CartItems.AddRange(
                    new CartItem { Id = Guid.NewGuid(), UserId = buyerA.Id, ProduceId = produce.Id, Quantity = 2, CreatedAt = DateTime.UtcNow, UpdatedAt = DateTime.UtcNow },
                    new CartItem { Id = Guid.NewGuid(), UserId = buyerB.Id, ProduceId = produce.Id, Quantity = 2, CreatedAt = DateTime.UtcNow, UpdatedAt = DateTime.UtcNow }
                );
                await db.SaveChangesAsync();
            }

            using var clientA = CreateAuthenticatedClient(TokenFor(buyerA));
            using var clientB = CreateAuthenticatedClient(TokenFor(buyerB));

            var payload = new PlaceOrderRequestDto { FulfillmentType = OrderFulfillmentType.Pickup };
            var results = await Task.WhenAll(
                clientA.PostAsJsonAsync("/api/orders", payload),
                clientB.PostAsJsonAsync("/api/orders", payload)
            );

            var statusCodes = results.Select(r => r.StatusCode).ToList();
            Assert.Equal(1, statusCodes.Count(s => s == HttpStatusCode.OK));
            Assert.Equal(1, statusCodes.Count(s => s == HttpStatusCode.BadRequest));

            using (var verifyDb = new AppDbContext(_dbFixture.DbOptions))
            {
                var updatedProduce = await verifyDb.Produces.FindAsync(produce.Id);
                Assert.NotNull(updatedProduce);
                Assert.Equal(1, updatedProduce!.StockQuantity); // 3 - 2 = 1, never -1
            }
        }

        // FT-039: Soft-deleting produce referenced by an order succeeds (no FK 500) and preserves order history
        [Fact]
        public async Task FT_039_SoftDeleteOrderedProduce_SucceedsAndPreservesHistoricalOrderItems()
        {
            var sellerUser = BuildUser("uid-seller-39", "Seller 39", "s39@surplus.lk");
            var buyerUser = BuildUser("uid-buyer-39", "Buyer 39", "b39@surplus.lk");
            var store = BuildApprovedStore(sellerUser.Id, "History Safe Farm", "BR-39");
            var produce = new Produce
            {
                Id = Guid.NewGuid(),
                SellerStoreId = store.Id,
                Title = "Red Onions",
                Category = ProduceCategory.Vegetables,
                Price = 250m,
                Unit = UnitType.Kg,
                StockQuantity = 8,
                HarvestDate = DateTime.UtcNow.AddDays(-1),
                ExpiryDate = DateTime.UtcNow.AddDays(6),
                VisibilityStatus = ProduceVisibilityStatus.Published,
                CreatedAt = DateTime.UtcNow
            };
            var order = new Order
            {
                Id = Guid.NewGuid(),
                BuyerUserId = buyerUser.Id,
                SellerStoreId = store.Id,
                Status = OrderStatus.Completed,
                FulfillmentType = OrderFulfillmentType.Pickup,
                DeliveryStatus = DeliveryStatus.None,
                TotalAmount = 500m,
                CreatedAt = DateTime.UtcNow,
                UpdatedAt = DateTime.UtcNow
            };
            var orderItem = new OrderItem
            {
                Id = Guid.NewGuid(),
                OrderId = order.Id,
                ProduceId = produce.Id,
                Quantity = 2,
                UnitPrice = 250m
            };

            using (var db = new AppDbContext(_dbFixture.DbOptions))
            {
                db.Users.AddRange(sellerUser, buyerUser);
                db.SellerStores.Add(store);
                db.Produces.Add(produce);
                db.Orders.Add(order);
                db.OrderItems.Add(orderItem);
                await db.SaveChangesAsync();
            }

            using var sellerClient = CreateAuthenticatedClient(TokenFor(sellerUser));
            var deleteRes = await sellerClient.DeleteAsync($"/api/produce/{produce.Id}");
            Assert.Equal(HttpStatusCode.OK, deleteRes.StatusCode);

            // Hidden from nearby marketplace
            using var anonClient = _factory.CreateClient();
            var nearby = await anonClient.GetFromJsonAsync<List<NearbyProduceResponseDto>>(
                "/api/produce/nearby?lat=6.9271&lng=79.8612&radiusKm=5", JsonOptions);
            Assert.DoesNotContain(nearby!, p => p.Id == produce.Id);

            // Historical buyer order still renders item title cleanly
            using var buyerClient = CreateAuthenticatedClient(TokenFor(buyerUser));
            var myOrders = await buyerClient.GetFromJsonAsync<List<OrderResponseDto>>("/api/orders/my", JsonOptions);
            Assert.Single(myOrders!);
            Assert.Equal("Red Onions", myOrders![0].Items[0].Title);
        }

        // FT-040: Buyer cancelling a pending order restores stock and marks order Cancelled
        [Fact]
        public async Task FT_040_BuyerCancelPendingOrder_RestoresProduceStock()
        {
            var sellerUser = BuildUser("uid-seller-40", "Seller 40", "s40@surplus.lk");
            var buyerUser = BuildUser("uid-buyer-40", "Buyer 40", "b40@surplus.lk");
            var store = BuildApprovedStore(sellerUser.Id, "Cancel Test Store", "BR-40");
            var produce = new Produce
            {
                Id = Guid.NewGuid(),
                SellerStoreId = store.Id,
                Title = "Sweet Papaya",
                Category = ProduceCategory.Fruits,
                Price = 180m,
                Unit = UnitType.Kg,
                StockQuantity = 4,
                HarvestDate = DateTime.UtcNow.AddDays(-1),
                ExpiryDate = DateTime.UtcNow.AddDays(5),
                VisibilityStatus = ProduceVisibilityStatus.Published,
                CreatedAt = DateTime.UtcNow
            };
            var order = new Order
            {
                Id = Guid.NewGuid(),
                BuyerUserId = buyerUser.Id,
                SellerStoreId = store.Id,
                Status = OrderStatus.Pending,
                FulfillmentType = OrderFulfillmentType.Pickup,
                DeliveryStatus = DeliveryStatus.None,
                TotalAmount = 540m,
                CreatedAt = DateTime.UtcNow,
                UpdatedAt = DateTime.UtcNow
            };
            var orderItem = new OrderItem
            {
                Id = Guid.NewGuid(),
                OrderId = order.Id,
                ProduceId = produce.Id,
                Quantity = 3,
                UnitPrice = 180m
            };

            using (var db = new AppDbContext(_dbFixture.DbOptions))
            {
                db.Users.AddRange(sellerUser, buyerUser);
                db.SellerStores.Add(store);
                db.Produces.Add(produce);
                db.Orders.Add(order);
                db.OrderItems.Add(orderItem);
                await db.SaveChangesAsync();
            }

            using var buyerClient = CreateAuthenticatedClient(TokenFor(buyerUser));
            var cancelRes = await buyerClient.PutAsync($"/api/orders/{order.Id}/cancel", content: null);
            Assert.Equal(HttpStatusCode.OK, cancelRes.StatusCode);

            var cancelled = await cancelRes.Content.ReadFromJsonAsync<OrderResponseDto>(JsonOptions);
            Assert.NotNull(cancelled);
            Assert.Equal(OrderStatus.Cancelled, cancelled!.Status);

            using (var verifyDb = new AppDbContext(_dbFixture.DbOptions))
            {
                var refreshedProduce = await verifyDb.Produces.FindAsync(produce.Id);
                Assert.Equal(7, refreshedProduce!.StockQuantity); // 4 + 3 restored
            }
        }

        // FT-041: Admin driver rejection records reason/status and driver resubmit transitions back to Pending
        [Fact]
        public async Task FT_041_DriverKycRejectWithReason_AndDriverResubmit_TransitionsBackToPending()
        {
            var driverUser = BuildUser("uid-driver-41", "Driver 41", "d41@surplus.lk");
            var driverProfile = new DriverProfile
            {
                Id = Guid.NewGuid(),
                UserId = driverUser.Id,
                LicenseNumber = "B1234567",
                VehicleType = VehicleType.Bike,
                VehicleYear = 2021,
                VehicleRegistrationNumber = "WP ABC-1234",
                VehicleImageUrl = "/uploads/driver/vehicle/uid-driver-41/bike.webp",
                NicFrontImageUrl = "/uploads/driver/nic_front/uid-driver-41/blurry-front.webp",
                NicBackImageUrl = "/uploads/driver/nic_back/uid-driver-41/blurry-back.webp",
                IsApproved = false,
                Status = DriverApprovalStatus.Pending,
                CreatedAt = DateTime.UtcNow,
                UpdatedAt = DateTime.UtcNow
            };

            using (var db = new AppDbContext(_dbFixture.DbOptions))
            {
                db.Users.Add(driverUser);
                db.DriverProfiles.Add(driverProfile);
                await db.SaveChangesAsync();
            }

            using var adminClient = CreateAuthenticatedClient("admin-token");
            var rejectRes = await adminClient.PutAsJsonAsync(
                $"/api/admin/drivers/{driverProfile.Id}/reject",
                new AdminModerationReasonDto { Reason = "NIC back photo is blurry" });
            Assert.Equal(HttpStatusCode.OK, rejectRes.StatusCode);

            using var driverClient = CreateAuthenticatedClient(TokenFor(driverUser));
            var meRejected = await driverClient.GetFromJsonAsync<DriverProfileResponseDto>("/api/driver/me", JsonOptions);
            Assert.NotNull(meRejected);
            Assert.Equal(DriverApprovalStatus.Rejected, meRejected!.Status);
            Assert.Equal("NIC back photo is blurry", meRejected.RejectionReason);

            var resubmitRes = await driverClient.PutAsJsonAsync("/api/driver/resubmit", new DriverApplyRequestDto
            {
                LicenseNumber = "B1234567",
                VehicleType = VehicleType.Bike,
                VehicleYear = 2021,
                VehicleRegistrationNumber = "WP ABC-1234",
                VehicleImageUrl = "/uploads/driver/vehicle/uid-driver-41/bike.webp",
                NicFrontImageUrl = "/uploads/driver/nic_front/uid-driver-41/clear-front.webp",
                NicBackImageUrl = "/uploads/driver/nic_back/uid-driver-41/clear-back.webp"
            });
            Assert.Equal(HttpStatusCode.OK, resubmitRes.StatusCode);

            var mePending = await resubmitRes.Content.ReadFromJsonAsync<DriverProfileResponseDto>(JsonOptions);
            Assert.NotNull(mePending);
            Assert.Equal(DriverApprovalStatus.Pending, mePending!.Status);
            Assert.Null(mePending.RejectionReason);
        }

        // FT-042: Admin dashboard summary & dispute resolution restore stock cleanly
        [Fact]
        public async Task FT_042_AdminDashboardSummary_AndOrderDisputeResolution_RestoreStock()
        {
            var sellerUser = BuildUser("uid-seller-42", "Seller 42", "s42@surplus.lk");
            var buyerUser = BuildUser("uid-buyer-42", "Buyer 42", "b42@surplus.lk");
            var store = BuildApprovedStore(sellerUser.Id, "Dispute Test Store", "BR-42");
            var produce = new Produce
            {
                Id = Guid.NewGuid(),
                SellerStoreId = store.Id,
                Title = "Green Beans",
                Category = ProduceCategory.Vegetables,
                Price = 200m,
                Unit = UnitType.Kg,
                StockQuantity = 5,
                HarvestDate = DateTime.UtcNow.AddDays(-1),
                ExpiryDate = DateTime.UtcNow.AddDays(4),
                VisibilityStatus = ProduceVisibilityStatus.Published,
                CreatedAt = DateTime.UtcNow
            };
            var disputedOrder = new Order
            {
                Id = Guid.NewGuid(),
                BuyerUserId = buyerUser.Id,
                SellerStoreId = store.Id,
                Status = OrderStatus.SellerConfirmed,
                FulfillmentType = OrderFulfillmentType.Delivery,
                DeliveryStatus = DeliveryStatus.Assigned,
                RequiresAdminReview = true,
                AdminReviewReason = "Motorbike flat tire",
                DeliveryFee = 180m,
                TotalAmount = 580m,
                CreatedAt = DateTime.UtcNow,
                UpdatedAt = DateTime.UtcNow
            };
            var orderItem = new OrderItem
            {
                Id = Guid.NewGuid(),
                OrderId = disputedOrder.Id,
                ProduceId = produce.Id,
                Quantity = 2,
                UnitPrice = 200m
            };

            using (var db = new AppDbContext(_dbFixture.DbOptions))
            {
                db.Users.AddRange(sellerUser, buyerUser);
                db.SellerStores.Add(store);
                db.Produces.Add(produce);
                db.Orders.Add(disputedOrder);
                db.OrderItems.Add(orderItem);
                await db.SaveChangesAsync();
            }

            using var adminClient = CreateAuthenticatedClient("admin-token");
            var summary = await adminClient.GetFromJsonAsync<AdminDashboardSummaryDto>(
                "/api/admin/dashboard-summary?days=30", JsonOptions);
            Assert.NotNull(summary);
            Assert.Equal(1, summary!.DisputedOrders);
            Assert.True(summary.RescuedProduceKg >= 2.0);

            var resolveRes = await adminClient.PutAsJsonAsync(
                $"/api/admin/orders/{disputedOrder.Id}/resolve-dispute",
                new ResolveOrderDisputeRequestDto
                {
                    Action = AdminDisputeResolutionAction.CancelAndRestoreStock,
                    ResolutionNote = "Cancelled per buyer request after bike breakdown"
                });
            Assert.Equal(HttpStatusCode.OK, resolveRes.StatusCode);

            var resolved = await resolveRes.Content.ReadFromJsonAsync<OrderResponseDto>(JsonOptions);
            Assert.NotNull(resolved);
            Assert.False(resolved!.RequiresAdminReview);
            Assert.Equal(OrderStatus.Cancelled, resolved.Status);

            using (var verifyDb = new AppDbContext(_dbFixture.DbOptions))
            {
                var refreshedProduce = await verifyDb.Produces.FindAsync(produce.Id);
                Assert.Equal(7, refreshedProduce!.StockQuantity); // 5 + 2 restored
            }
        }

        // FT-043: Admin can inspect, validate, and update the distance-based delivery fee tariff
        [Fact]
        public async Task FT_043_AdminDeliveryFeeConfig_ValidatesGuardrails_AndUpdatesRuntimeTariff()
        {
            using var adminClient = CreateAuthenticatedClient("admin-token");

            var initial = await adminClient.GetFromJsonAsync<DeliveryFeeConfig>(
                "/api/admin/delivery-fee-config", JsonOptions);
            Assert.NotNull(initial);
            Assert.Equal(40m, initial!.BaseFee);
            Assert.Equal(30m, initial.PerKmRate);
            Assert.Equal(60m, initial.MinimumFee);
            Assert.Equal(500m, initial.MaximumFee);

            // Reject invalid policy where MinimumFee < BaseFee
            var invalidRes = await adminClient.PutAsJsonAsync(
                "/api/admin/delivery-fee-config",
                new DeliveryFeeConfig
                {
                    BaseFee = 100m,
                    PerKmRate = 30m,
                    MinimumFee = 60m,
                    MaximumFee = 500m
                });
            Assert.Equal(HttpStatusCode.BadRequest, invalidRes.StatusCode);

            try
            {
                // Apply Rider Fuel Boost Tariff (60 + 40/km, min 90, max 500)
                var boostRes = await adminClient.PutAsJsonAsync(
                    "/api/admin/delivery-fee-config",
                    new DeliveryFeeConfig
                    {
                        BaseFee = 60m,
                        PerKmRate = 40m,
                        MinimumFee = 90m,
                        MaximumFee = 500m
                    });
                Assert.Equal(HttpStatusCode.OK, boostRes.StatusCode);

                var updated = await boostRes.Content.ReadFromJsonAsync<DeliveryFeeConfig>(JsonOptions);
                Assert.NotNull(updated);
                Assert.Equal(60m, updated!.BaseFee);
                Assert.Equal(40m, updated.PerKmRate);
                Assert.Equal(90m, updated.MinimumFee);
                Assert.Equal("fuel_boost", updated.ActivePreset);
            }
            finally
            {
                // Restore standard thesis defaults (40 / 30 / 60 / 500)
                await adminClient.PutAsJsonAsync(
                    "/api/admin/delivery-fee-config",
                    new DeliveryFeeConfig
                    {
                        BaseFee = 40m,
                        PerKmRate = 30m,
                        MinimumFee = 60m,
                        MaximumFee = 500m
                    });
            }
        }

        // FT-044: Tiered Re-Verification - Operational edits preserve Approved status while compliance edits trigger Pending review
        [Fact]
        public async Task FT_044_ApprovedSellerAndDriver_UpdateOperationalProfile_PreservesApprovedStatus()
        {
            var sellerUser = BuildUser("uid-seller-44", "Nimal Perera", "nimal44@surplus.lk");
            var driverUser = BuildUser("uid-driver-44", "Saman Kumara", "saman44@surplus.lk");
            var adminUser = BuildUser("uid-admin-44", "Governance Admin", "admin44@surplus.lk");
            var store = BuildApprovedStore(sellerUser.Id, "Thorayaya Home Garden", "BR-44");
            store.NicNumber = "199912345678";

            var driverProfile = new DriverProfile
            {
                Id = Guid.NewGuid(),
                UserId = driverUser.Id,
                VehicleType = VehicleType.Bike,
                VehicleYear = 2020,
                VehicleImageUrl = "/uploads/driver/vehicle/uid-driver-44/bike.webp",
                LicenseNumber = "B1122334",
                NicFrontImageUrl = "/uploads/driver/nic_front/uid-driver-44/front.webp",
                NicBackImageUrl = "/uploads/driver/nic_back/uid-driver-44/back.webp",
                VehicleRegistrationNumber = "NWP-AB-1234",
                IsApproved = true,
                Status = DriverApprovalStatus.Approved,
                IsAvailable = true,
                CurrentLatitude = 7.5135,
                CurrentLongitude = 80.4174,
                MaxDeliveryRadiusKm = 5.0,
                CreatedAt = DateTime.UtcNow,
                UpdatedAt = DateTime.UtcNow
            };

            using (var db = new AppDbContext(_dbFixture.DbOptions))
            {
                db.Users.AddRange(sellerUser, driverUser, adminUser);
                db.SellerStores.Add(store);
                db.DriverProfiles.Add(driverProfile);
                await db.SaveChangesAsync();
            }

            // 1. Tier-1 Seller operational edit (description, phone, address, GPS) keeps Status == Approved & NIC locked
            using var sellerClient = CreateAuthenticatedClient(TokenFor(sellerUser));
            var sellerOperationalRes = await sellerClient.PutAsJsonAsync(
                "/api/seller/my-store",
                new UpdateSellerStoreDto
                {
                    StoreName = "Thorayaya Home Garden",
                    StoreDescription = "Fresh organic surplus tomatoes and leafy greens from Thorayaya.",
                    PhoneNumber = "+94712345678",
                    StreetAddress = "Lake Round Road, Thorayaya",
                    City = "Kurunegala",
                    District = "Kurunegala",
                    Country = "Sri Lanka",
                    GoogleMapsPin = "7.5140,80.4180",
                    BusinessType = BusinessType.HomeFarmer,
                    BusinessRegistration = "BR-44",
                    NicNumber = "000000000000", // Should be ignored while Approved
                    FoodSafetyAgreementAccepted = true
                });
            Assert.Equal(HttpStatusCode.OK, sellerOperationalRes.StatusCode);

            var updatedStore = await sellerOperationalRes.Content.ReadFromJsonAsync<SellerStoreResponseDto>(JsonOptions);
            Assert.NotNull(updatedStore);
            Assert.Equal("Thorayaya Home Garden", updatedStore!.StoreName);
            Assert.Equal(SellerStatus.Approved, updatedStore.Status);
            Assert.False(updatedStore.RequiresReverification);
            Assert.Equal("199912345678", updatedStore.NicNumber);

            // 2. Tier-1 Driver operational edit (name, phone, radius, GPS) keeps IsApproved & IsAvailable true
            using var driverClient = CreateAuthenticatedClient(TokenFor(driverUser));
            var driverOperationalRes = await driverClient.PutAsJsonAsync(
                "/api/driver/profile",
                new UpdateDriverProfileRequestDto
                {
                    ApplicantName = "Saman K. Perera",
                    ApplicantPhone = "+94769876543",
                    VehicleType = VehicleType.Bike,
                    VehicleYear = 2020,
                    VehicleImageUrl = "/uploads/driver/vehicle/uid-driver-44/bike.webp",
                    LicenseNumber = "B1122334",
                    VehicleRegistrationNumber = "NWP-AB-1234",
                    CurrentLatitude = 7.5150,
                    CurrentLongitude = 80.4190,
                    MaxDeliveryRadiusKm = 4.0
                });
            Assert.Equal(HttpStatusCode.OK, driverOperationalRes.StatusCode);

            var updatedDriver = await driverOperationalRes.Content.ReadFromJsonAsync<DriverProfileResponseDto>(JsonOptions);
            Assert.NotNull(updatedDriver);
            Assert.True(updatedDriver!.IsApproved);
            Assert.Equal(DriverApprovalStatus.Approved, updatedDriver.Status);
            Assert.False(updatedDriver.RequiresReverification);
            Assert.True(updatedDriver.IsAvailable);
            Assert.Equal("Saman K. Perera", updatedDriver.ApplicantName);
            Assert.Equal("+94769876543", updatedDriver.ApplicantPhone);
            Assert.Equal(4.0, updatedDriver.MaxDeliveryRadiusKm);

            // 3. Tier-2 Seller compliance edit (StoreName + BusinessRegistration) resets Status to Pending while keeping NIC locked
            var sellerComplianceRes = await sellerClient.PutAsJsonAsync(
                "/api/seller/my-store",
                new UpdateSellerStoreDto
                {
                    StoreName = "Thorayaya Organic Farm",
                    StoreDescription = "Fresh organic surplus tomatoes and leafy greens from Thorayaya.",
                    PhoneNumber = "+94712345678",
                    StreetAddress = "Lake Round Road, Thorayaya",
                    City = "Kurunegala",
                    District = "Kurunegala",
                    Country = "Sri Lanka",
                    GoogleMapsPin = "7.5140,80.4180",
                    BusinessType = BusinessType.GroceryReseller,
                    BusinessRegistration = "BR-KUR-44",
                    NicNumber = "999999999999", // Must still remain locked even during Tier-2 re-verification
                    FoodSafetyAgreementAccepted = true
                });
            Assert.Equal(HttpStatusCode.OK, sellerComplianceRes.StatusCode);

            var pendingStore = await sellerComplianceRes.Content.ReadFromJsonAsync<SellerStoreResponseDto>(JsonOptions);
            Assert.NotNull(pendingStore);
            Assert.Equal("Thorayaya Organic Farm", pendingStore!.StoreName);
            Assert.Equal(SellerStatus.Pending, pendingStore.Status);
            Assert.True(pendingStore.RequiresReverification);
            Assert.Equal("199912345678", pendingStore.NicNumber);

            // 4. Tier-2 Driver compliance edit (VehicleType, LicenseNumber, Plate) resets to Pending & sets Offline
            var driverComplianceRes = await driverClient.PutAsJsonAsync(
                "/api/driver/profile",
                new UpdateDriverProfileRequestDto
                {
                    ApplicantName = "Saman K. Perera",
                    ApplicantPhone = "+94769876543",
                    VehicleType = VehicleType.Car,
                    VehicleYear = 2022,
                    VehicleImageUrl = "/uploads/driver/vehicle/uid-driver-44/car.webp",
                    LicenseNumber = "B9988776",
                    VehicleRegistrationNumber = "NWP-CA-5566",
                    CurrentLatitude = 7.5150,
                    CurrentLongitude = 80.4190,
                    MaxDeliveryRadiusKm = 4.0
                });
            Assert.Equal(HttpStatusCode.OK, driverComplianceRes.StatusCode);

            var pendingDriver = await driverComplianceRes.Content.ReadFromJsonAsync<DriverProfileResponseDto>(JsonOptions);
            Assert.NotNull(pendingDriver);
            Assert.False(pendingDriver!.IsApproved);
            Assert.False(pendingDriver.IsAvailable);
            Assert.Equal(DriverApprovalStatus.Pending, pendingDriver.Status);
            Assert.True(pendingDriver.RequiresReverification);
            Assert.Equal(VehicleType.Car, pendingDriver.VehicleType);

            // 5. Both re-submitted entities automatically appear in Admin pending queues
            using var adminClient = CreateAuthenticatedClient(TokenFor(adminUser, "Admin"));
            var pendingStores = await adminClient.GetFromJsonAsync<List<SellerStoreResponseDto>>(
                "/api/seller/stores?status=Pending", JsonOptions);
            Assert.Contains(pendingStores!, s => s.Id == store.Id);

            var pendingDrivers = await adminClient.GetFromJsonAsync<List<DriverProfileResponseDto>>(
                "/api/admin/drivers/pending", JsonOptions);
            Assert.Contains(pendingDrivers!, d => d.Id == driverProfile.Id);
        }

        [Fact]
        public async Task FT_045_OrderQrVerification_PickupAndDeliveryHandoffs_EnforcesSecurityAndCompletesLifecycle()
        {
            var buyerUser = BuildUser("uid-qr-buyer-45", "Nadeesha Buyer", "qr.buyer45@surplify.lk");
            var sellerUser = BuildUser("uid-qr-seller-45", "Kamal Seller", "qr.seller45@surplify.lk");
            var driverUser = BuildUser("uid-qr-driver-45", "Roshan Driver", "qr.driver45@surplify.lk");
            var store = BuildApprovedStore(sellerUser.Id, "Green Harvest Kurunegala", "BR-QR-45");

            var driverProfile = new DriverProfile
            {
                Id = Guid.NewGuid(),
                UserId = driverUser.Id,
                NicFrontImageUrl = "/uploads/driver/nic_front/uid-qr-driver-45/front.webp",
                NicBackImageUrl = "/uploads/driver/nic_back/uid-qr-driver-45/back.webp",
                VehicleType = VehicleType.Bike,
                VehicleYear = 2020,
                VehicleImageUrl = "/uploads/driver/vehicle/uid-qr-driver-45/veh.webp",
                LicenseNumber = "B4545454",
                VehicleRegistrationNumber = "NWP-QR-4545",
                IsApproved = true,
                Status = DriverApprovalStatus.Approved,
                IsAvailable = false,
                CurrentLatitude = 7.5135,
                CurrentLongitude = 80.4174,
                MaxDeliveryRadiusKm = 5.0,
                CreatedAt = DateTime.UtcNow,
                UpdatedAt = DateTime.UtcNow
            };

            var pickupOrder = new Order
            {
                Id = Guid.NewGuid(),
                BuyerUserId = buyerUser.Id,
                SellerStoreId = store.Id,
                FulfillmentType = OrderFulfillmentType.Pickup,
                PaymentMethod = PaymentMethod.CashOnDelivery,
                Status = OrderStatus.ReadyForPickup,
                DeliveryStatus = DeliveryStatus.None,
                TotalAmount = 480m,
                CreatedAt = DateTime.UtcNow,
                UpdatedAt = DateTime.UtcNow
            };

            var deliveryOrder = new Order
            {
                Id = Guid.NewGuid(),
                BuyerUserId = buyerUser.Id,
                SellerStoreId = store.Id,
                AssignedDriverId = driverProfile.Id,
                FulfillmentType = OrderFulfillmentType.Delivery,
                PaymentMethod = PaymentMethod.CashOnDelivery,
                Status = OrderStatus.SellerConfirmed,
                DeliveryStatus = DeliveryStatus.Assigned,
                DeliveryFee = 120m,
                TotalAmount = 720m,
                CreatedAt = DateTime.UtcNow,
                UpdatedAt = DateTime.UtcNow
            };

            using (var db = new AppDbContext(_dbFixture.DbOptions))
            {
                db.Users.AddRange(buyerUser, sellerUser, driverUser);
                db.SellerStores.Add(store);
                db.DriverProfiles.Add(driverProfile);
                db.Orders.AddRange(pickupOrder, deliveryOrder);
                await db.SaveChangesAsync();
            }

            using var buyerClient = CreateAuthenticatedClient(TokenFor(buyerUser));
            using var sellerClient = CreateAuthenticatedClient(TokenFor(sellerUser));
            using var driverClient = CreateAuthenticatedClient(TokenFor(driverUser));

            // 1. Self-Pickup QR Handoff (Buyer displays QR -> Seller scans)
            var pickupQrRes = await buyerClient.GetAsync($"/api/orders/{pickupOrder.Id}/qr-token?stage=PickupHandoff");
            Assert.Equal(HttpStatusCode.OK, pickupQrRes.StatusCode);
            var pickupQrToken = await pickupQrRes.Content.ReadFromJsonAsync<OrderQrTokenResponseDto>(JsonOptions);
            Assert.NotNull(pickupQrToken);
            Assert.NotEmpty(pickupQrToken!.QrPayload);
            Assert.Equal(7, pickupQrToken.ManualPinCode.Length); // e.g. "8F4-K92"

            // Tampered PIN is rejected
            var badPickupVerify = await sellerClient.PostAsJsonAsync(
                "/api/orders/verify-qr",
                new VerifyOrderQrRequestDto
                {
                    OrderId = pickupOrder.Id,
                    Stage = OrderQrStage.PickupHandoff,
                    PinCode = "000-000"
                });
            Assert.Equal(HttpStatusCode.BadRequest, badPickupVerify.StatusCode);

            // Seller scans Buyer's valid Pickup QR payload -> completes order
            var goodPickupVerify = await sellerClient.PostAsJsonAsync(
                "/api/orders/verify-qr",
                new VerifyOrderQrRequestDto
                {
                    Stage = OrderQrStage.PickupHandoff,
                    QrPayload = pickupQrToken.QrPayload
                });
            Assert.Equal(HttpStatusCode.OK, goodPickupVerify.StatusCode);
            var completedPickup = await goodPickupVerify.Content.ReadFromJsonAsync<OrderResponseDto>(JsonOptions);
            Assert.NotNull(completedPickup);
            Assert.Equal(OrderStatus.Completed, completedPickup!.Status);
            Assert.NotNull(completedPickup.CompletedAt);

            // Duplicate scan is rejected
            var replayPickupVerify = await sellerClient.PostAsJsonAsync(
                "/api/orders/verify-qr",
                new VerifyOrderQrRequestDto
                {
                    Stage = OrderQrStage.PickupHandoff,
                    QrPayload = pickupQrToken.QrPayload
                });
            Assert.Equal(HttpStatusCode.BadRequest, replayPickupVerify.StatusCode);

            // 2. Delivery Store Handover QR (Seller displays QR -> Driver scans)
            var driverPickupQrRes = await sellerClient.GetAsync($"/api/orders/{deliveryOrder.Id}/qr-token?stage=DriverPickup");
            Assert.Equal(HttpStatusCode.OK, driverPickupQrRes.StatusCode);
            var driverPickupToken = await driverPickupQrRes.Content.ReadFromJsonAsync<OrderQrTokenResponseDto>(JsonOptions);
            Assert.NotNull(driverPickupToken);

            // Stage isolation check: Driver cannot use Store Handover QR for BuyerDelivery stage
            var wrongStageVerify = await driverClient.PostAsJsonAsync(
                "/api/orders/verify-qr",
                new VerifyOrderQrRequestDto
                {
                    Stage = OrderQrStage.BuyerDelivery,
                    QrPayload = driverPickupToken!.QrPayload
                });
            Assert.Equal(HttpStatusCode.BadRequest, wrongStageVerify.StatusCode);

            // Driver scans Seller's Handover QR -> transitions DeliveryStatus to PickedUp
            var driverPickupVerify = await driverClient.PostAsJsonAsync(
                "/api/orders/verify-qr",
                new VerifyOrderQrRequestDto
                {
                    Stage = OrderQrStage.DriverPickup,
                    QrPayload = driverPickupToken.QrPayload
                });
            Assert.Equal(HttpStatusCode.OK, driverPickupVerify.StatusCode);
            var pickedUpDelivery = await driverPickupVerify.Content.ReadFromJsonAsync<OrderResponseDto>(JsonOptions);
            Assert.NotNull(pickedUpDelivery);
            Assert.Equal(DeliveryStatus.PickedUp, pickedUpDelivery!.DeliveryStatus);
            Assert.Equal(OrderStatus.SellerConfirmed, pickedUpDelivery.Status);

            // 3. Doorstep Buyer Delivery QR / 6-Char PIN (Buyer displays -> Driver verifies -> Completed in 1 step)
            var buyerDeliveryQrRes = await buyerClient.GetAsync($"/api/orders/{deliveryOrder.Id}/qr-token?stage=BuyerDelivery");
            Assert.Equal(HttpStatusCode.OK, buyerDeliveryQrRes.StatusCode);
            var buyerDeliveryToken = await buyerDeliveryQrRes.Content.ReadFromJsonAsync<OrderQrTokenResponseDto>(JsonOptions);
            Assert.NotNull(buyerDeliveryToken);

            var buyerDeliveryVerify = await driverClient.PostAsJsonAsync(
                "/api/orders/verify-qr",
                new VerifyOrderQrRequestDto
                {
                    OrderId = deliveryOrder.Id,
                    Stage = OrderQrStage.BuyerDelivery,
                    PinCode = buyerDeliveryToken!.ManualPinCode
                });
            Assert.Equal(HttpStatusCode.OK, buyerDeliveryVerify.StatusCode);
            var completedDelivery = await buyerDeliveryVerify.Content.ReadFromJsonAsync<OrderResponseDto>(JsonOptions);
            Assert.NotNull(completedDelivery);
            Assert.Equal(DeliveryStatus.Delivered, completedDelivery!.DeliveryStatus);
            Assert.Equal(OrderStatus.Completed, completedDelivery.Status);
            Assert.NotNull(completedDelivery.CompletedAt);
        }

        // FT-046: Overview dashboard periods filter rescued volume and community analytics emit dynamic supply signals
        [Fact]
        public async Task FT_046_AdminAnalytics_FiltersByPeriod_AndGeneratesDynamicSupplyInsights()
        {
            var kandySeller = BuildUser("uid-seller-46a", "Kandy Seller", "s46a@surplus.lk");
            var colomboSeller = BuildUser("uid-seller-46b", "Colombo Seller", "s46b@surplus.lk");
            var buyerUser = BuildUser("uid-buyer-46", "Buyer 46", "b46@surplus.lk");

            var kandyStore = BuildApprovedStore(kandySeller.Id, "Kandy Fresh", "BR-46A");
            kandyStore.City = "Kandy";
            var colomboStore = BuildApprovedStore(colomboSeller.Id, "Colombo Surplus", "BR-46B");
            colomboStore.City = "Colombo";

            var scarceTomatoes = new Produce
            {
                Id = Guid.NewGuid(),
                SellerStoreId = kandyStore.Id,
                Title = "Organic Tomatoes",
                Category = ProduceCategory.Vegetables,
                Price = 300m,
                Unit = UnitType.Kg,
                StockQuantity = 2,
                HarvestDate = DateTime.UtcNow.AddDays(-1),
                ExpiryDate = DateTime.UtcNow.AddDays(4),
                VisibilityStatus = ProduceVisibilityStatus.Published,
                CreatedAt = DateTime.UtcNow
            };

            var surplusTomatoes = new Produce
            {
                Id = Guid.NewGuid(),
                SellerStoreId = colomboStore.Id,
                Title = "Organic Tomatoes",
                Category = ProduceCategory.Vegetables,
                Price = 280m,
                Unit = UnitType.Kg,
                StockQuantity = 30,
                HarvestDate = DateTime.UtcNow.AddDays(-1),
                ExpiryDate = DateTime.UtcNow.AddDays(5),
                VisibilityStatus = ProduceVisibilityStatus.Published,
                CreatedAt = DateTime.UtcNow
            };

            var recentOrder = new Order
            {
                Id = Guid.NewGuid(),
                BuyerUserId = buyerUser.Id,
                SellerStoreId = kandyStore.Id,
                DeliveryCity = "Kandy",
                Status = OrderStatus.Completed,
                FulfillmentType = OrderFulfillmentType.Delivery,
                DeliveryStatus = DeliveryStatus.DriverNotAvailable,
                DeliveryFee = 150m,
                TotalAmount = 3150m,
                CreatedAt = DateTime.UtcNow.AddDays(-1),
                UpdatedAt = DateTime.UtcNow.AddDays(-1)
            };

            var historicalOrder = new Order
            {
                Id = Guid.NewGuid(),
                BuyerUserId = buyerUser.Id,
                SellerStoreId = kandyStore.Id,
                DeliveryCity = "Kandy",
                Status = OrderStatus.Completed,
                FulfillmentType = OrderFulfillmentType.Pickup,
                DeliveryStatus = DeliveryStatus.None,
                DeliveryFee = 0m,
                TotalAmount = 4500m,
                CreatedAt = DateTime.UtcNow.AddDays(-40),
                UpdatedAt = DateTime.UtcNow.AddDays(-40)
            };

            var recentItem = new OrderItem
            {
                Id = Guid.NewGuid(),
                OrderId = recentOrder.Id,
                ProduceId = scarceTomatoes.Id,
                Quantity = 10,
                UnitPrice = 300m
            };

            var historicalItem = new OrderItem
            {
                Id = Guid.NewGuid(),
                OrderId = historicalOrder.Id,
                ProduceId = scarceTomatoes.Id,
                Quantity = 15,
                UnitPrice = 300m
            };

            using (var db = new AppDbContext(_dbFixture.DbOptions))
            {
                db.Users.AddRange(kandySeller, colomboSeller, buyerUser);
                db.SellerStores.AddRange(kandyStore, colomboStore);
                db.Produces.AddRange(scarceTomatoes, surplusTomatoes);
                db.Orders.AddRange(recentOrder, historicalOrder);
                db.OrderItems.AddRange(recentItem, historicalItem);
                await db.SaveChangesAsync();
            }

            using var adminClient = CreateAuthenticatedClient("admin-token");

            var summary7d = await adminClient.GetFromJsonAsync<AdminDashboardSummaryDto>(
                "/api/admin/dashboard-summary?days=7", JsonOptions);
            var summary90d = await adminClient.GetFromJsonAsync<AdminDashboardSummaryDto>(
                "/api/admin/dashboard-summary?days=90", JsonOptions);

            Assert.NotNull(summary7d);
            Assert.NotNull(summary90d);
            Assert.Equal(10.0, summary7d!.RescuedProduceKg);
            Assert.Equal(25.0, summary90d!.RescuedProduceKg);

            var analytics = await adminClient.GetFromJsonAsync<AdminCommunityAnalyticsDto>(
                "/api/admin/community-analytics?days=30", JsonOptions);

            Assert.NotNull(analytics);
            var tomatoSignal = Assert.Single(
                analytics!.ProductionRecommendations,
                r => r.Area == "Kandy" && r.ProduceName == "Organic Tomatoes");
            Assert.Equal("Reallocate Surplus", tomatoSignal.Recommendation);
            Assert.Contains("Colombo", tomatoSignal.Reason);
            Assert.Contains("gap", tomatoSignal.Reason);

            var kandyPriority = Assert.Single(analytics.SupportPriorities, p => p.Area == "Kandy");
            Assert.Equal(1, kandyPriority.DeliveryProblemCount);
            Assert.NotEqual("Normal", kandyPriority.Priority);
        }

        // FT-047: Driver delivery navigation lifecycle resolves Seller pickup -> switches to Buyer drop-off after pickup -> Standby after delivery
        [Fact]
        public async Task FT_047_DriverActiveDeliveryLifecycle_SwitchesTargetFromSellerPickupToBuyerDropoff()
        {
            var buyerUser = BuildUser("uid-nav-buyer-47", "Kasun Buyer", "nav.buyer47@surplify.lk");
            buyerUser.Phone = "+94771112233";
            var sellerUser = BuildUser("uid-nav-seller-47", "Nimali Seller", "nav.seller47@surplify.lk");
            var driverUser = BuildUser("uid-nav-driver-47", "Saman Driver", "nav.driver47@surplify.lk");

            var store = BuildApprovedStore(sellerUser.Id, "Lotus Organic Farm", "BR-NAV-47");
            store.StreetAddress = "42 Galle Road";
            store.City = "Colombo 03";
            store.PhoneNumber = "+94779998877";
            store.GoogleMapsPin = "6.9271, 79.8612";

            var driverProfile = new DriverProfile
            {
                Id = Guid.NewGuid(),
                UserId = driverUser.Id,
                NicFrontImageUrl = "/uploads/driver/nic_front/uid-nav-driver-47/front.webp",
                NicBackImageUrl = "/uploads/driver/nic_back/uid-nav-driver-47/back.webp",
                VehicleType = VehicleType.Bike,
                VehicleYear = 2022,
                VehicleImageUrl = "/uploads/driver/vehicle/uid-nav-driver-47/veh.webp",
                LicenseNumber = "B4747474",
                VehicleRegistrationNumber = "WP-NAV-4747",
                IsApproved = true,
                Status = DriverApprovalStatus.Approved,
                IsAvailable = true,
                CurrentLatitude = 6.9310,
                CurrentLongitude = 79.8550,
                MaxDeliveryRadiusKm = 5.0,
                CreatedAt = DateTime.UtcNow,
                UpdatedAt = DateTime.UtcNow
            };

            // Intentionally leave PickupLat/PickupLng at 0 to verify SellerStore.GoogleMapsPin fallback resolution & backfill
            var deliveryOrder = new Order
            {
                Id = Guid.NewGuid(),
                BuyerUserId = buyerUser.Id,
                SellerStoreId = store.Id,
                FulfillmentType = OrderFulfillmentType.Delivery,
                PaymentMethod = PaymentMethod.CashOnDelivery,
                Status = OrderStatus.SellerConfirmed,
                DeliveryStatus = DeliveryStatus.SearchingDriver,
                ContactPhone = "+94771112233",
                DeliveryStreet = "18 Horton Place",
                DeliveryCity = "Colombo 07",
                DeliveryDistrict = "Colombo",
                PickupLat = 0d,
                PickupLng = 0d,
                DeliveryLat = 6.9147,
                DeliveryLng = 79.8778,
                DeliveryDistanceKm = 2.3,
                DeliveryFee = 180m,
                TotalAmount = 1480m,
                CreatedAt = DateTime.UtcNow,
                UpdatedAt = DateTime.UtcNow
            };

            var pendingRequest = new DeliveryRequest
            {
                Id = Guid.NewGuid(),
                OrderId = deliveryOrder.Id,
                DriverId = driverProfile.Id,
                Status = DeliveryRequestStatus.Pending,
                CreatedAt = DateTime.UtcNow,
                ExpiresAt = DateTime.UtcNow.AddMinutes(5)
            };

            using (var db = new AppDbContext(_dbFixture.DbOptions))
            {
                db.Users.AddRange(buyerUser, sellerUser, driverUser);
                db.SellerStores.Add(store);
                db.DriverProfiles.Add(driverProfile);
                db.Orders.Add(deliveryOrder);
                db.DeliveryRequests.Add(pendingRequest);
                await db.SaveChangesAsync();
            }

            using var buyerClient = CreateAuthenticatedClient(TokenFor(buyerUser));
            using var sellerClient = CreateAuthenticatedClient(TokenFor(sellerUser));
            using var driverClient = CreateAuthenticatedClient(TokenFor(driverUser));

            // 1. Before accept: standby mode and pending request resolves fallback seller coordinates
            var standby = await driverClient.GetFromJsonAsync<DriverActiveDeliveryResponseDto>(
                "/api/driver/active-delivery", JsonOptions);
            Assert.NotNull(standby);
            Assert.False(standby!.HasActiveDelivery);
            Assert.Equal("Standby", standby.Phase);

            var pendingList = await driverClient.GetFromJsonAsync<List<DeliveryRequestResponseDto>>(
                "/api/driver/requests/pending", JsonOptions);
            Assert.NotNull(pendingList);
            var reqDto = Assert.Single(pendingList!);
            Assert.Equal(6.9271, reqDto.PickupLat, 4);
            Assert.Equal(79.8612, reqDto.PickupLng, 4);
            Assert.Equal(6.9147, reqDto.DeliveryLat, 4);
            Assert.Equal(79.8778, reqDto.DeliveryLng, 4);
            Assert.Equal("Kasun Buyer", reqDto.BuyerName);

            // 2. Driver accepts request -> Assigned phase returns complete Seller + Buyer + Driver coordinates
            var acceptRes = await driverClient.PutAsync($"/api/driver/requests/{pendingRequest.Id}/accept", null);
            Assert.Equal(HttpStatusCode.OK, acceptRes.StatusCode);
            var acceptedOrder = await acceptRes.Content.ReadFromJsonAsync<OrderResponseDto>(JsonOptions);
            Assert.NotNull(acceptedOrder);
            Assert.Equal(DeliveryStatus.Assigned, acceptedOrder!.DeliveryStatus);
            Assert.Equal("Lotus Organic Farm", acceptedOrder.SellerStoreName);
            Assert.Equal("Kasun Buyer", acceptedOrder.BuyerName);
            Assert.Equal(6.9271, acceptedOrder.PickupLat, 4);
            Assert.Equal(79.8612, acceptedOrder.PickupLng, 4);
            Assert.Equal(6.9147, acceptedOrder.DeliveryLat, 4);
            Assert.Equal(79.8778, acceptedOrder.DeliveryLng, 4);
            Assert.Equal(6.9310, acceptedOrder.AssignedDriverLat!.Value, 4);
            Assert.Equal(79.8550, acceptedOrder.AssignedDriverLng!.Value, 4);

            // 3. Active delivery endpoint immediately targets Seller Pickup (Step 1 of 2) with Buyer preview
            var phase1 = await driverClient.GetFromJsonAsync<DriverActiveDeliveryResponseDto>(
                "/api/driver/active-delivery", JsonOptions);
            Assert.NotNull(phase1);
            Assert.True(phase1!.HasActiveDelivery);
            Assert.Equal("PickupFromSeller", phase1.Phase);
            Assert.Equal(1, phase1.CurrentStep);
            Assert.NotNull(phase1.ActiveTarget);
            Assert.Equal("SellerPickup", phase1.ActiveTarget!.Kind);
            Assert.Equal("Lotus Organic Farm", phase1.ActiveTarget.Name);
            Assert.Equal(6.9271, phase1.ActiveTarget.Latitude, 4);
            Assert.Equal(79.8612, phase1.ActiveTarget.Longitude, 4);
            Assert.True(phase1.ActiveTarget.DistanceFromDriverKm > 0);
            Assert.NotNull(phase1.NextTarget);
            Assert.Equal("BuyerDropoff", phase1.NextTarget!.Kind);
            Assert.Equal(6.9147, phase1.NextTarget.Latitude, 4);

            // 4. Live GPS update moves driver closer to seller
            var locRes = await driverClient.PutAsJsonAsync(
                "/api/driver/location",
                new UpdateDriverLocationRequestDto { Latitude = 6.9275, Longitude = 79.8610 });
            Assert.Equal(HttpStatusCode.OK, locRes.StatusCode);

            var phase1Moved = await driverClient.GetFromJsonAsync<DriverActiveDeliveryResponseDto>(
                "/api/driver/active-delivery", JsonOptions);
            Assert.Equal(6.9275, phase1Moved!.DriverLat, 4);
            Assert.Equal(79.8610, phase1Moved.DriverLng, 4);
            Assert.True(phase1Moved.ActiveTarget!.DistanceFromDriverKm < phase1.ActiveTarget.DistanceFromDriverKm);

            // 5. Driver scans Seller Handover QR -> immediately transitions to Phase 2: DeliverToBuyer!
            var pickupQrRes = await sellerClient.GetAsync($"/api/orders/{deliveryOrder.Id}/qr-token?stage=DriverPickup");
            Assert.Equal(HttpStatusCode.OK, pickupQrRes.StatusCode);
            var pickupToken = await pickupQrRes.Content.ReadFromJsonAsync<OrderQrTokenResponseDto>(JsonOptions);

            var pickupVerify = await driverClient.PostAsJsonAsync(
                "/api/orders/verify-qr",
                new VerifyOrderQrRequestDto { Stage = OrderQrStage.DriverPickup, QrPayload = pickupToken!.QrPayload });
            Assert.Equal(HttpStatusCode.OK, pickupVerify.StatusCode);

            var phase2 = await driverClient.GetFromJsonAsync<DriverActiveDeliveryResponseDto>(
                "/api/driver/active-delivery", JsonOptions);
            Assert.NotNull(phase2);
            Assert.True(phase2!.HasActiveDelivery);
            Assert.Equal("DeliverToBuyer", phase2.Phase);
            Assert.Equal(2, phase2.CurrentStep);
            Assert.NotNull(phase2.ActiveTarget);
            Assert.Equal("BuyerDropoff", phase2.ActiveTarget!.Kind);
            Assert.Equal("Kasun Buyer", phase2.ActiveTarget.Name);
            Assert.Contains("18 Horton Place", phase2.ActiveTarget.Address);
            Assert.Equal("+94771112233", phase2.ActiveTarget.Phone);
            Assert.Equal(6.9147, phase2.ActiveTarget.Latitude, 4);
            Assert.Equal(79.8778, phase2.ActiveTarget.Longitude, 4);
            Assert.Null(phase2.NextTarget);

            // 6. Driver completes delivery via Buyer Delivery QR -> returns to Standby
            var deliveryQrRes = await buyerClient.GetAsync($"/api/orders/{deliveryOrder.Id}/qr-token?stage=BuyerDelivery");
            Assert.Equal(HttpStatusCode.OK, deliveryQrRes.StatusCode);
            var deliveryToken = await deliveryQrRes.Content.ReadFromJsonAsync<OrderQrTokenResponseDto>(JsonOptions);

            var deliveryVerify = await driverClient.PostAsJsonAsync(
                "/api/orders/verify-qr",
                new VerifyOrderQrRequestDto
                {
                    OrderId = deliveryOrder.Id,
                    Stage = OrderQrStage.BuyerDelivery,
                    PinCode = deliveryToken!.ManualPinCode
                });
            Assert.Equal(HttpStatusCode.OK, deliveryVerify.StatusCode);

            var completedState = await driverClient.GetFromJsonAsync<DriverActiveDeliveryResponseDto>(
                "/api/driver/active-delivery", JsonOptions);
            Assert.NotNull(completedState);
            Assert.False(completedState!.HasActiveDelivery);
            Assert.Equal("Standby", completedState.Phase);
            Assert.Null(completedState.ActiveTarget);
        }

        // FT-048: Driver with active delivery is blocked from Tier-2 compliance edits but can still save Tier-1 operational edits
        [Fact]
        public async Task FT_048_DriverWithActiveDelivery_BlocksComplianceReverificationEdit_AllowsOperationalEdit()
        {
            var buyerUser = BuildUser("uid-buyer-48", "Ruwan Buyer", "buyer48@surplus.lk");
            var sellerUser = BuildUser("uid-seller-48", "Lakshmi Seller", "seller48@surplus.lk");
            var driverUser = BuildUser("uid-driver-48", "Nuwan Driver", "driver48@surplus.lk");
            var store = BuildApprovedStore(sellerUser.Id, "Kandy Fresh Mart", "BR-48");

            var driverProfile = new DriverProfile
            {
                Id = Guid.NewGuid(),
                UserId = driverUser.Id,
                VehicleType = VehicleType.Bike,
                VehicleYear = 2021,
                VehicleImageUrl = "/uploads/driver/vehicle/uid-driver-48/bike.webp",
                LicenseNumber = "B4848484",
                NicFrontImageUrl = "/uploads/driver/nic_front/uid-driver-48/front.webp",
                NicBackImageUrl = "/uploads/driver/nic_back/uid-driver-48/back.webp",
                VehicleRegistrationNumber = "CP-AB-4848",
                IsApproved = true,
                Status = DriverApprovalStatus.Approved,
                IsAvailable = false,
                CurrentLatitude = 7.2906,
                CurrentLongitude = 80.6337,
                MaxDeliveryRadiusKm = 5.0,
                CreatedAt = DateTime.UtcNow,
                UpdatedAt = DateTime.UtcNow
            };

            var activeOrder = new Order
            {
                Id = Guid.NewGuid(),
                BuyerUserId = buyerUser.Id,
                SellerStoreId = store.Id,
                AssignedDriverId = driverProfile.Id,
                FulfillmentType = OrderFulfillmentType.Delivery,
                Status = OrderStatus.ReadyForPickup,
                DeliveryStatus = DeliveryStatus.Assigned,
                PaymentMethod = PaymentMethod.CashOnDelivery,
                DeliveryFee = 120m,
                TotalAmount = 920m,
                DeliveryStreet = "Peradeniya Rd",
                DeliveryCity = "Kandy",
                DeliveryDistrict = "Kandy",
                ContactPhone = "+94771234567",
                CreatedAt = DateTime.UtcNow,
                UpdatedAt = DateTime.UtcNow
            };

            using (var db = new AppDbContext(_dbFixture.DbOptions))
            {
                db.Users.AddRange(buyerUser, sellerUser, driverUser);
                db.SellerStores.Add(store);
                db.DriverProfiles.Add(driverProfile);
                db.Orders.Add(activeOrder);
                await db.SaveChangesAsync();
            }

            using var driverClient = CreateAuthenticatedClient(TokenFor(driverUser));

            // 1. Tier-2 compliance edit (changing plate/licence) is blocked while an active delivery is assigned
            var blockedRes = await driverClient.PutAsJsonAsync(
                "/api/driver/profile",
                new UpdateDriverProfileRequestDto
                {
                    ApplicantName = "Nuwan Driver",
                    ApplicantPhone = "+94775551122",
                    VehicleType = VehicleType.Bike,
                    VehicleYear = 2021,
                    VehicleImageUrl = "/uploads/driver/vehicle/uid-driver-48/bike.webp",
                    LicenseNumber = "B9999999",
                    VehicleRegistrationNumber = "CP-ZZ-9999",
                    CurrentLatitude = 7.2906,
                    CurrentLongitude = 80.6337,
                    MaxDeliveryRadiusKm = 5.0
                });
            Assert.Equal(HttpStatusCode.BadRequest, blockedRes.StatusCode);
            var errorBody = await blockedRes.Content.ReadAsStringAsync();
            Assert.Contains("active delivery", errorBody, StringComparison.OrdinalIgnoreCase);

            // 2. Tier-1 operational edit (updating phone & delivery radius) still succeeds cleanly
            var allowedRes = await driverClient.PutAsJsonAsync(
                "/api/driver/profile",
                new UpdateDriverProfileRequestDto
                {
                    ApplicantName = "Nuwan Driver",
                    ApplicantPhone = "+94775551122",
                    VehicleType = VehicleType.Bike,
                    VehicleYear = 2021,
                    VehicleImageUrl = "/uploads/driver/vehicle/uid-driver-48/bike.webp",
                    LicenseNumber = "B4848484",
                    VehicleRegistrationNumber = "CP-AB-4848",
                    CurrentLatitude = 7.2906,
                    CurrentLongitude = 80.6337,
                    MaxDeliveryRadiusKm = 3.5
                });
            Assert.Equal(HttpStatusCode.OK, allowedRes.StatusCode);
            var updated = await allowedRes.Content.ReadFromJsonAsync<DriverProfileResponseDto>(JsonOptions);
            Assert.NotNull(updated);
            Assert.True(updated!.IsApproved);
            Assert.False(updated.RequiresReverification);
            Assert.Equal(3.5, updated.MaxDeliveryRadiusKm);
        }
    }
}
