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
    }
}
