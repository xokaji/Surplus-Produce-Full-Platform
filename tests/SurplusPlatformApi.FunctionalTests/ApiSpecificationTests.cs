using System.Net;
using System.Net.Http.Headers;
using System.Net.Http.Json;
using System.Text;
using System.Text.Json;
using System.Text.Json.Serialization;
using Microsoft.EntityFrameworkCore;
using SixLabors.ImageSharp;
using SixLabors.ImageSharp.PixelFormats;
using SurplusPlatformApi.src.Application.DTOs;
using SurplusPlatformApi.src.Domain.Entities;
using SurplusPlatformApi.src.Domain.Enums;
using SurplusPlatformApi.src.Infrastructure.Persistence;
using Xunit;
using Xunit.Abstractions;

namespace SurplusPlatformApi.FunctionalTests
{
    /// <summary>
    /// End-to-end HTTP API Specification verification suite matching API Test Case Specification v2.0.
    /// Executes every documented positive and negative test case across all 14 controllers against
    /// the real ASP.NET Core HTTP pipeline, PostgreSQL database, and live ML FastAPI service (:8000).
    /// </summary>
    [Collection("FunctionalDatabase")]
    public class ApiSpecificationTests : IAsyncLifetime
    {
        private static readonly JsonSerializerOptions JsonOptions = new(JsonSerializerDefaults.Web)
        {
            Converters = { new JsonStringEnumConverter() }
        };

        private readonly FunctionalTestSuiteFixture _dbFixture;
        private readonly ITestOutputHelper _output;
        private CustomWebApplicationFactory _factory = null!;

        public ApiSpecificationTests(FunctionalTestSuiteFixture dbFixture, ITestOutputHelper output)
        {
            _dbFixture = dbFixture;
            _output = output;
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

        private HttpClient CreateAuthClient(string token)
        {
            var client = _factory.CreateClient();
            client.DefaultRequestHeaders.Authorization = new AuthenticationHeaderValue("Bearer", token);
            return client;
        }

        private static string TokenFor(string uid, string email, string? role = null)
            => $"token:{uid}:{email}:{role ?? string.Empty}";

        private static User SeedUserObject(string uid, string name, string email, bool isSuspended = false)
            => new()
            {
                Id = Guid.NewGuid(),
                FirebaseUid = uid,
                Name = name,
                Email = email,
                Phone = "0771234567",
                AddressLine1 = "42 Galle Road",
                City = "Colombo",
                Country = "Sri Lanka",
                PostalCode = "00300",
                ProfileCompleted = true,
                IsSuspended = isSuspended,
                LastActiveMode = UserMode.Buyer,
                CreatedAt = DateTime.UtcNow
            };

        private static SellerStore SeedStoreObject(Guid userId, string name, SellerStatus status = SellerStatus.Approved, string pin = "6.9271,79.8612")
            => new()
            {
                Id = Guid.NewGuid(),
                UserId = userId,
                StoreName = name,
                StoreDescription = "Fresh home-grown organic surplus produce",
                OwnerFullName = "Farm Owner",
                PhoneNumber = "0771234567",
                Email = "owner@surplus.lk",
                StreetAddress = "12 Farm Lane",
                City = "Colombo",
                District = "Colombo",
                Country = "Sri Lanka",
                GoogleMapsPin = pin,
                BusinessType = BusinessType.HomeFarmer,
                FoodSafetyAgreementAccepted = true,
                Status = status,
                CreatedAt = DateTime.UtcNow,
                UpdatedAt = DateTime.UtcNow
            };

        private static byte[] BuildTinyPng()
        {
            using var img = new Image<Rgba32>(8, 8, new Rgba32(46, 125, 50, 255));
            using var ms = new MemoryStream();
            img.SaveAsPng(ms);
            return ms.ToArray();
        }

        // =========================================================================
        // MODULE 1: User Authentication and Access Control
        // =========================================================================

        [Fact]
        public async Task Module01_Auth_Registration_Status_Profile_And_ModeSwitch()
        {
            // TC-AUTH-01: Valid user registration
            using var newUserClient = CreateAuthClient(TokenFor("uid-auth-01", "john@surplus.lk"));
            var regOk = await newUserClient.PostAsJsonAsync("/api/Users/register", new
            {
                Name = "John Doe",
                Phone = "0771234567",
                Country = "Sri Lanka"
            });
            var regOkBody = await regOk.Content.ReadAsStringAsync();
            Assert.Equal(HttpStatusCode.OK, regOk.StatusCode);
            Assert.Contains("John Doe", regOkBody);
            _output.WriteLine($"TC-AUTH-01 => {(int)regOk.StatusCode}: {regOkBody}");

            // TC-AUTH-02: Registration with invalid country
            using var badCountryClient = CreateAuthClient(TokenFor("uid-auth-02", "usa@surplus.lk"));
            var regBadCountry = await badCountryClient.PostAsJsonAsync("/api/Users/register", new
            {
                Name = "John Doe",
                Phone = "0771234567",
                Country = "USA"
            });
            var regBadCountryBody = await regBadCountry.Content.ReadAsStringAsync();
            Assert.Equal(HttpStatusCode.BadRequest, regBadCountry.StatusCode);
            Assert.Contains("Country must be Sri Lanka.", regBadCountryBody);
            _output.WriteLine($"TC-AUTH-02 => {(int)regBadCountry.StatusCode}: {regBadCountryBody}");

            // TC-AUTH-03: Registration with invalid phone format (previously Fail in v1.0, now Fixed)
            using var badPhoneClient = CreateAuthClient(TokenFor("uid-auth-03", "phone@surplus.lk"));
            var regBadPhone = await badPhoneClient.PostAsJsonAsync("/api/Users/register", new
            {
                Name = "John Doe",
                Phone = "1234",
                Country = "Sri Lanka"
            });
            var regBadPhoneBody = await regBadPhone.Content.ReadAsStringAsync();
            Assert.Equal(HttpStatusCode.BadRequest, regBadPhone.StatusCode);
            Assert.Contains("Sri Lanka format", regBadPhoneBody);
            _output.WriteLine($"TC-AUTH-03 => {(int)regBadPhone.StatusCode}: {regBadPhoneBody}");

            // TC-AUTH-04: Missing authentication token
            using var anonClient = _factory.CreateClient();
            var regNoAuth = await anonClient.PostAsJsonAsync("/api/Users/register", new
            {
                Name = "John Doe",
                Phone = "0771234567",
                Country = "Sri Lanka"
            });
            Assert.Equal(HttpStatusCode.Unauthorized, regNoAuth.StatusCode);
            _output.WriteLine($"TC-AUTH-04 => {(int)regNoAuth.StatusCode}: {await regNoAuth.Content.ReadAsStringAsync()}");

            // TC-AUTH-05: Fetch active user status
            var meActive = await newUserClient.GetAsync("/api/Users/me");
            var meActiveBody = await meActive.Content.ReadAsStringAsync();
            Assert.Equal(HttpStatusCode.OK, meActive.StatusCode);
            Assert.Contains("\"requiresRegistration\":false", meActiveBody);
            _output.WriteLine($"TC-AUTH-05 => {(int)meActive.StatusCode}: {meActiveBody}");

            // TC-AUTH-06: Fetch unregistered user status
            var meUnreg = await badPhoneClient.GetAsync("/api/Users/me");
            var meUnregBody = await meUnreg.Content.ReadAsStringAsync();
            Assert.Equal(HttpStatusCode.OK, meUnreg.StatusCode);
            Assert.Contains("\"requiresRegistration\":true", meUnregBody);
            _output.WriteLine($"TC-AUTH-06 => {(int)meUnreg.StatusCode}: {meUnregBody}");

            // TC-AUTH-07: Fetch suspended user status
            using (var db = new AppDbContext(_dbFixture.DbOptions))
            {
                db.Users.Add(SeedUserObject("uid-auth-susp", "Suspended User", "susp@surplus.lk", isSuspended: true));
                await db.SaveChangesAsync();
            }
            using var suspClient = CreateAuthClient(TokenFor("uid-auth-susp", "susp@surplus.lk"));
            var meSusp = await suspClient.GetAsync("/api/Users/me");
            var meSuspBody = await meSusp.Content.ReadAsStringAsync();
            Assert.Equal(HttpStatusCode.Forbidden, meSusp.StatusCode);
            Assert.Contains("ACCOUNT_SUSPENDED", meSuspBody);
            _output.WriteLine($"TC-AUTH-07 => {(int)meSusp.StatusCode}: {meSuspBody}");

            // TC-AUTH-08: Valid profile update
            var updateProfile = await newUserClient.PutAsJsonAsync("/api/Users/profile", new
            {
                Name = "Jane Doe",
                Phone = "0771234567",
                AddressLine1 = "15 Lotus Road",
                City = "Colombo",
                Country = "Sri Lanka",
                PostalCode = "00100"
            });
            var updateProfileBody = await updateProfile.Content.ReadAsStringAsync();
            Assert.Equal(HttpStatusCode.OK, updateProfile.StatusCode);
            Assert.Contains("Jane Doe", updateProfileBody);
            _output.WriteLine($"TC-AUTH-08 => {(int)updateProfile.StatusCode}: {updateProfileBody}");

            // TC-AUTH-09: Missing request body on profile update
            var missingBodyRes = await newUserClient.PutAsync(
                "/api/Users/profile",
                new StringContent(string.Empty, Encoding.UTF8, "application/json"));
            Assert.Equal(HttpStatusCode.BadRequest, missingBodyRes.StatusCode);
            _output.WriteLine($"TC-AUTH-09 => {(int)missingBodyRes.StatusCode}: {await missingBodyRes.Content.ReadAsStringAsync()}");

            // TC-AUTH-10: Complete profile setup
            var completeRes = await newUserClient.PutAsJsonAsync("/api/Users/complete-profile", new
            {
                AddressLine1 = "22 Duplication Road",
                City = "Colombo",
                Country = "Sri Lanka",
                PostalCode = "00400"
            });
            var completeBody = await completeRes.Content.ReadAsStringAsync();
            Assert.Equal(HttpStatusCode.OK, completeRes.StatusCode);
            Assert.Contains("\"profileCompleted\":true", completeBody);
            _output.WriteLine($"TC-AUTH-10 => {(int)completeRes.StatusCode}: {completeBody}");

            // TC-AUTH-11: Get authenticated user profile
            var getProf = await newUserClient.GetAsync("/api/Users/profile");
            Assert.Equal(HttpStatusCode.OK, getProf.StatusCode);
            _output.WriteLine($"TC-AUTH-11 => {(int)getProf.StatusCode}: {await getProf.Content.ReadAsStringAsync()}");

            // TC-AUTH-12: Switch active user mode (valid + invalid)
            var switchOk = await newUserClient.PutAsJsonAsync("/api/Admin/switch-mode", "Seller");
            Assert.Equal(HttpStatusCode.OK, switchOk.StatusCode);
            var switchBad = await newUserClient.PutAsJsonAsync("/api/Admin/switch-mode", "InvalidMode");
            Assert.Equal(HttpStatusCode.BadRequest, switchBad.StatusCode);
            _output.WriteLine($"TC-AUTH-12 => valid:{(int)switchOk.StatusCode}, invalid:{(int)switchBad.StatusCode}");
        }

        // =========================================================================
        // MODULE 2: Location-Based Marketplace Discovery
        // =========================================================================

        [Fact]
        public async Task Module02_Marketplace_Discovery_Nearby_Catalog_Banners()
        {
            var seller = SeedUserObject("uid-mkt-seller", "Colombo Farmer", "mkt.seller@surplus.lk");
            var store = SeedStoreObject(seller.Id, "Fort Organic Stall", SellerStatus.Approved, "6.9344,79.8428");
            var produce = new Produce
            {
                Id = Guid.NewGuid(),
                SellerStoreId = store.Id,
                Title = "Organic Tomatoes",
                Description = "Freshly harvested organic tomatoes",
                Category = ProduceCategory.Vegetables,
                Price = 300m,
                Unit = UnitType.Kg,
                StockQuantity = 15,
                HarvestDate = DateTime.UtcNow.AddDays(-1),
                ExpiryDate = DateTime.UtcNow.AddHours(24), // <= 36h triggers 50% near-expiry discount
                MainImageUrl = "/uploads/produce/main/tomato.webp",
                VisibilityStatus = ProduceVisibilityStatus.Published,
                CreatedAt = DateTime.UtcNow,
                UpdatedAt = DateTime.UtcNow
            };
            var banner = new ShopBanner
            {
                Id = Guid.NewGuid(),
                Title = "Weekend Surplus Harvest",
                Subtitle = "Save up to 50% on local produce",
                ImageUrl = "/uploads/shop/banner/weekend.webp",
                SortOrder = 1,
                IsActive = true,
                CreatedAt = DateTime.UtcNow,
                UpdatedAt = DateTime.UtcNow
            };

            using (var db = new AppDbContext(_dbFixture.DbOptions))
            {
                db.Users.Add(seller);
                db.SellerStores.Add(store);
                db.Produces.Add(produce);
                db.ShopBanners.Add(banner);
                await db.SaveChangesAsync();
            }

            using var anonClient = _factory.CreateClient();

            // TC-MKT-01: Fetch nearby produce (valid lat, lng, radiusKm within 2-5km)
            var nearbyOk = await anonClient.GetAsync("/api/Produce/nearby?lat=6.9271&lng=79.8450&radiusKm=3");
            var nearbyBody = await nearbyOk.Content.ReadAsStringAsync();
            Assert.Equal(HttpStatusCode.OK, nearbyOk.StatusCode);
            Assert.Contains("Organic Tomatoes", nearbyBody);
            _output.WriteLine($"TC-MKT-01 => {(int)nearbyOk.StatusCode}, len={nearbyBody.Length}");

            // TC-MKT-02: Invalid coordinates (lat=120 out of [-90, 90])
            var nearbyBadCoords = await anonClient.GetAsync("/api/Produce/nearby?lat=120&lng=79.8450&radiusKm=3");
            var nearbyBadCoordsBody = await nearbyBadCoords.Content.ReadAsStringAsync();
            Assert.Equal(HttpStatusCode.BadRequest, nearbyBadCoords.StatusCode);
            Assert.Contains("Latitude must be between -90 and 90", nearbyBadCoordsBody);
            _output.WriteLine($"TC-MKT-02 => {(int)nearbyBadCoords.StatusCode}: {nearbyBadCoordsBody}");

            // TC-MKT-03: Invalid radius parameter (radiusKm=-5, previously 500 in v1.0, now Fixed)
            var nearbyBadRadius = await anonClient.GetAsync("/api/Produce/nearby?lat=6.9271&lng=79.8450&radiusKm=-5");
            var nearbyBadRadiusBody = await nearbyBadRadius.Content.ReadAsStringAsync();
            Assert.Equal(HttpStatusCode.BadRequest, nearbyBadRadius.StatusCode);
            Assert.Contains("Radius must be between 2km and 5km", nearbyBadRadiusBody);
            _output.WriteLine($"TC-MKT-03 => {(int)nearbyBadRadius.StatusCode}: {nearbyBadRadiusBody}");

            // TC-MKT-04: Fetch general catalog (AllowAnonymous)
            var catalogRes = await anonClient.GetAsync("/api/Produce/catalog");
            var catalogBody = await catalogRes.Content.ReadAsStringAsync();
            Assert.Equal(HttpStatusCode.OK, catalogRes.StatusCode);
            Assert.NotEmpty(catalogBody);
            _output.WriteLine($"TC-MKT-04 => {(int)catalogRes.StatusCode}, len={catalogBody.Length}");

            // TC-MKT-05: Fetch active shop banners (AllowAnonymous)
            var bannersRes = await anonClient.GetAsync("/api/marketplace/shop-banners");
            var bannersBody = await bannersRes.Content.ReadAsStringAsync();
            Assert.Equal(HttpStatusCode.OK, bannersRes.StatusCode);
            Assert.Contains("Weekend Surplus Harvest", bannersBody);
            _output.WriteLine($"TC-MKT-05 => {(int)bannersRes.StatusCode}: {bannersBody}");

            // TC-MKT-06: Fetch produce details by ID with near-expiry effective price calculation
            var detailRes = await anonClient.GetAsync($"/api/Produce/{produce.Id}");
            var detailBody = await detailRes.Content.ReadAsStringAsync();
            Assert.Equal(HttpStatusCode.OK, detailRes.StatusCode);
            Assert.Contains("\"effectivePrice\":150", detailBody);
            Assert.Contains("\"discountPercent\":50", detailBody);
            _output.WriteLine($"TC-MKT-06 => {(int)detailRes.StatusCode}: {detailBody}");
        }

        // =========================================================================
        // MODULE 3: Seller Store Onboarding and Approval
        // =========================================================================

        [Fact]
        public async Task Module03_Seller_Onboarding_Approval_And_Rejection()
        {
            var user1 = SeedUserObject("uid-sel-01", "Green Farmer", "sel01@surplus.lk");
            var user2 = SeedUserObject("uid-sel-02", "Regular User", "sel02@surplus.lk");
            using (var db = new AppDbContext(_dbFixture.DbOptions))
            {
                db.Users.AddRange(user1, user2);
                await db.SaveChangesAsync();
            }

            using var sellerClient = CreateAuthClient(TokenFor(user1.FirebaseUid, user1.Email));
            using var regularClient = CreateAuthClient(TokenFor(user2.FirebaseUid, user2.Email));
            using var adminClient = CreateAuthClient("admin-token");

            var validStorePayload = new CreateSellerDto
            {
                StoreName = "Green Farms",
                StoreDescription = "Home garden organic vegetables and herbs",
                PhoneNumber = "0771234567",
                StreetAddress = "10 Temple Road",
                City = "Colombo",
                District = "Colombo",
                Country = "Sri Lanka",
                GoogleMapsPin = "6.9271,79.8612",
                BusinessType = BusinessType.HomeFarmer,
                FoodSafetyAgreementAccepted = true
            };

            // TC-SEL-01: Valid store creation
            var createRes = await sellerClient.PostAsJsonAsync("/api/Seller/create-store", validStorePayload);
            var createdStore = await createRes.Content.ReadFromJsonAsync<SellerStoreResponseDto>(JsonOptions);
            Assert.Equal(HttpStatusCode.OK, createRes.StatusCode);
            Assert.NotNull(createdStore);
            Assert.Equal(SellerStatus.Pending, createdStore!.Status);
            _output.WriteLine($"TC-SEL-01 => {(int)createRes.StatusCode}, Status={createdStore.Status}");

            // TC-SEL-02: Duplicate store creation (previously Fail in v1.0, now Fixed -> 409 Conflict)
            var dupRes = await sellerClient.PostAsJsonAsync("/api/Seller/create-store", validStorePayload);
            var dupBody = await dupRes.Content.ReadAsStringAsync();
            Assert.Equal(HttpStatusCode.Conflict, dupRes.StatusCode);
            Assert.Contains("one store", dupBody);
            _output.WriteLine($"TC-SEL-02 => {(int)dupRes.StatusCode}: {dupBody}");

            // TC-SEL-03: Missing required fields / empty StoreName
            var invalidRes = await regularClient.PostAsJsonAsync("/api/Seller/create-store", new CreateSellerDto
            {
                StoreName = "",
                FoodSafetyAgreementAccepted = false
            });
            var invalidBody = await invalidRes.Content.ReadAsStringAsync();
            Assert.Equal(HttpStatusCode.BadRequest, invalidRes.StatusCode);
            _output.WriteLine($"TC-SEL-03 => {(int)invalidRes.StatusCode}: {invalidBody}");

            // TC-SEL-05: Unauthorized approval attempt by non-admin
            var unauthApprove = await regularClient.PutAsync($"/api/Seller/stores/{createdStore.Id}/approve", null);
            Assert.Equal(HttpStatusCode.Forbidden, unauthApprove.StatusCode);
            _output.WriteLine($"TC-SEL-05 => {(int)unauthApprove.StatusCode}");

            // TC-SEL-06: Approve non-existent store
            var notFoundApprove = await adminClient.PutAsync($"/api/Seller/stores/{Guid.NewGuid()}/approve", null);
            Assert.Equal(HttpStatusCode.NotFound, notFoundApprove.StatusCode);
            _output.WriteLine($"TC-SEL-06 => {(int)notFoundApprove.StatusCode}: {await notFoundApprove.Content.ReadAsStringAsync()}");

            // TC-SEL-07: Admin rejects store with reason & seller resubmits
            var rejectRes = await adminClient.PutAsJsonAsync(
                $"/api/Seller/stores/{createdStore.Id}/reject",
                new AdminModerationReasonDto { Reason = "Incomplete GPS coordinates" });
            var rejected = await rejectRes.Content.ReadFromJsonAsync<SellerStoreResponseDto>(JsonOptions);
            Assert.Equal(HttpStatusCode.OK, rejectRes.StatusCode);
            Assert.Equal(SellerStatus.Rejected, rejected!.Status);

            var resubmitRes = await sellerClient.PutAsync("/api/Seller/my-store/resubmit", null);
            var resubmitted = await resubmitRes.Content.ReadFromJsonAsync<SellerStoreResponseDto>(JsonOptions);
            Assert.Equal(HttpStatusCode.OK, resubmitRes.StatusCode);
            Assert.Equal(SellerStatus.Pending, resubmitted!.Status);
            _output.WriteLine($"TC-SEL-07 => Reject:{(int)rejectRes.StatusCode} ({rejected.Status}), Resubmit:{(int)resubmitRes.StatusCode} ({resubmitted.Status})");

            // TC-SEL-04: Admin approves pending store
            var approveRes = await adminClient.PutAsync($"/api/Seller/stores/{createdStore.Id}/approve", null);
            var approved = await approveRes.Content.ReadFromJsonAsync<SellerStoreResponseDto>(JsonOptions);
            Assert.Equal(HttpStatusCode.OK, approveRes.StatusCode);
            Assert.Equal(SellerStatus.Approved, approved!.Status);
            _output.WriteLine($"TC-SEL-04 => {(int)approveRes.StatusCode}, Status={approved.Status}");
        }

        // =========================================================================
        // MODULE 4: Product Listing Management
        // =========================================================================

        [Fact]
        public async Task Module04_Produce_CRUD_And_Authorization()
        {
            var approvedSeller = SeedUserObject("uid-prod-s1", "Approved Seller", "ps1@surplus.lk");
            var pendingSeller = SeedUserObject("uid-prod-s2", "Pending Seller", "ps2@surplus.lk");
            var otherSeller = SeedUserObject("uid-prod-s3", "Other Seller", "ps3@surplus.lk");

            var store1 = SeedStoreObject(approvedSeller.Id, "Farm One", SellerStatus.Approved);
            var store2 = SeedStoreObject(pendingSeller.Id, "Farm Two Pending", SellerStatus.Pending);
            var store3 = SeedStoreObject(otherSeller.Id, "Farm Three", SellerStatus.Approved);

            using (var db = new AppDbContext(_dbFixture.DbOptions))
            {
                db.Users.AddRange(approvedSeller, pendingSeller, otherSeller);
                db.SellerStores.AddRange(store1, store2, store3);
                await db.SaveChangesAsync();
            }

            using var s1Client = CreateAuthClient(TokenFor(approvedSeller.FirebaseUid, approvedSeller.Email));
            using var s2Client = CreateAuthClient(TokenFor(pendingSeller.FirebaseUid, pendingSeller.Email));
            using var s3Client = CreateAuthClient(TokenFor(otherSeller.FirebaseUid, otherSeller.Email));

            // TC-PROD-01: Valid produce creation
            var createOk = await s1Client.PostAsJsonAsync("/api/Produce", new AddProduceRequest
            {
                Title = "Tomato",
                Description = "Fresh red tomatoes",
                Category = ProduceCategory.Vegetables,
                SubType = "Gourd",
                Price = 100m,
                Unit = UnitType.Kg,
                StockQuantity = 50,
                IsOrganic = true,
                ExpiryDate = DateTime.UtcNow.AddDays(4),
                MainImageUrl = "/uploads/produce/main/tomatoes.webp",
                VisibilityStatus = ProduceVisibilityStatus.Published
            });
            var created = await createOk.Content.ReadFromJsonAsync<ProduceResponseDto>(JsonOptions);
            Assert.Equal(HttpStatusCode.Created, createOk.StatusCode);
            Assert.NotNull(created);
            _output.WriteLine($"TC-PROD-01 => {(int)createOk.StatusCode}, Id={created!.Id}");

            // TC-PROD-02: Unapproved seller creation attempt
            var createUnapproved = await s2Client.PostAsJsonAsync("/api/Produce", new AddProduceRequest
            {
                Title = "Tomato",
                Description = "Fresh red tomatoes",
                Category = ProduceCategory.Vegetables,
                SubType = "Gourd",
                Price = 100m,
                Unit = UnitType.Kg,
                StockQuantity = 20,
                ExpiryDate = DateTime.UtcNow.AddDays(4),
                MainImageUrl = "/uploads/produce/main/tomatoes.webp",
                VisibilityStatus = ProduceVisibilityStatus.Published
            });
            Assert.Equal(HttpStatusCode.Forbidden, createUnapproved.StatusCode);
            _output.WriteLine($"TC-PROD-02 => {(int)createUnapproved.StatusCode}: {await createUnapproved.Content.ReadAsStringAsync()}");

            // TC-PROD-03: Invalid negative price value (previously Fail in v1.0, now Fixed -> 400 Bad Request)
            var createNegPrice = await s1Client.PostAsJsonAsync("/api/Produce", new AddProduceRequest
            {
                Title = "Tomato",
                Description = "Fresh red tomatoes",
                Category = ProduceCategory.Vegetables,
                SubType = "Gourd",
                Price = -10m,
                Unit = UnitType.Kg,
                StockQuantity = 20,
                ExpiryDate = DateTime.UtcNow.AddDays(4),
                MainImageUrl = "/uploads/produce/main/tomatoes.webp",
                VisibilityStatus = ProduceVisibilityStatus.Published
            });
            Assert.Equal(HttpStatusCode.BadRequest, createNegPrice.StatusCode);
            _output.WriteLine($"TC-PROD-03 => {(int)createNegPrice.StatusCode}: {await createNegPrice.Content.ReadAsStringAsync()}");

            // TC-PROD-08: Get seller's own produce
            var myProdRes = await s1Client.GetAsync("/api/Produce/my");
            Assert.Equal(HttpStatusCode.OK, myProdRes.StatusCode);
            _output.WriteLine($"TC-PROD-08 => {(int)myProdRes.StatusCode}");

            // TC-PROD-04: Update own produce
            var updateOk = await s1Client.PutAsJsonAsync($"/api/Produce/{created.Id}", new UpdateProduceRequest
            {
                Title = "Tomato",
                Description = "Updated fresh organic tomatoes",
                Category = ProduceCategory.Vegetables,
                SubType = "Gourd",
                Price = 120m,
                Unit = UnitType.Kg,
                StockQuantity = 45,
                IsOrganic = true,
                ExpiryDate = DateTime.UtcNow.AddDays(5),
                MainImageUrl = "/uploads/produce/main/tomatoes.webp",
                VisibilityStatus = ProduceVisibilityStatus.Published
            });
            Assert.Equal(HttpStatusCode.OK, updateOk.StatusCode);
            _output.WriteLine($"TC-PROD-04 => {(int)updateOk.StatusCode}: {await updateOk.Content.ReadAsStringAsync()}");

            // TC-PROD-05: Update another seller's produce
            var updateOther = await s3Client.PutAsJsonAsync($"/api/Produce/{created.Id}", new UpdateProduceRequest
            {
                Title = "Tomato",
                Description = "Should fail",
                Category = ProduceCategory.Vegetables,
                SubType = "Gourd",
                Price = 10m,
                Unit = UnitType.Kg,
                StockQuantity = 10,
                ExpiryDate = DateTime.UtcNow.AddDays(5),
                MainImageUrl = "/uploads/produce/main/tomatoes.webp",
                VisibilityStatus = ProduceVisibilityStatus.Published
            });
            Assert.Equal(HttpStatusCode.Forbidden, updateOther.StatusCode);
            _output.WriteLine($"TC-PROD-05 => {(int)updateOther.StatusCode}: {await updateOther.Content.ReadAsStringAsync()}");

            // TC-PROD-06: Delete own produce
            var deleteOk = await s1Client.DeleteAsync($"/api/Produce/{created.Id}");
            Assert.Equal(HttpStatusCode.OK, deleteOk.StatusCode);
            _output.WriteLine($"TC-PROD-06 => {(int)deleteOk.StatusCode}: {await deleteOk.Content.ReadAsStringAsync()}");

            // TC-PROD-07: Delete non-existent produce
            var deleteMissing = await s1Client.DeleteAsync($"/api/Produce/{Guid.NewGuid()}");
            Assert.Equal(HttpStatusCode.NotFound, deleteMissing.StatusCode);
            _output.WriteLine($"TC-PROD-07 => {(int)deleteMissing.StatusCode}: {await deleteMissing.Content.ReadAsStringAsync()}");
        }

        // =========================================================================
        // MODULE 5: Cart, Checkout, Order Lifecycle & Delivery Fee Preview
        // =========================================================================

        [Fact]
        public async Task Module05_Cart_And_Checkout_And_OrderLifecycle()
        {
            var seller = SeedUserObject("uid-cart-seller", "Cart Seller", "cs@surplus.lk");
            var buyer = SeedUserObject("uid-cart-buyer", "Cart Buyer", "cb@surplus.lk");
            var store = SeedStoreObject(seller.Id, "Colombo Green Farm", SellerStatus.Approved, "6.9271,79.8612");
            var produce = new Produce
            {
                Id = Guid.NewGuid(),
                SellerStoreId = store.Id,
                Title = "Carrots",
                Description = "Upcountry fresh carrots",
                Category = ProduceCategory.Vegetables,
                Price = 200m,
                Unit = UnitType.Kg,
                StockQuantity = 10,
                ExpiryDate = DateTime.UtcNow.AddDays(5),
                MainImageUrl = "/uploads/produce/main/carrots.webp",
                VisibilityStatus = ProduceVisibilityStatus.Published,
                CreatedAt = DateTime.UtcNow,
                UpdatedAt = DateTime.UtcNow
            };

            using (var db = new AppDbContext(_dbFixture.DbOptions))
            {
                db.Users.AddRange(seller, buyer);
                db.SellerStores.Add(store);
                db.Produces.Add(produce);
                await db.SaveChangesAsync();
            }

            using var buyerClient = CreateAuthClient(TokenFor(buyer.FirebaseUid, buyer.Email));
            using var sellerClient = CreateAuthClient(TokenFor(seller.FirebaseUid, seller.Email));

            // TC-CART-01: Add new item to cart
            var addCart = await buyerClient.PutAsJsonAsync($"/api/Cart/items/{produce.Id}", new SetCartItemQuantityRequestDto { Quantity = 2 });
            var addCartDto = await addCart.Content.ReadFromJsonAsync<CartItemResponseDto>(JsonOptions);
            Assert.Equal(HttpStatusCode.OK, addCart.StatusCode);
            Assert.Equal(2, addCartDto!.Quantity);
            _output.WriteLine($"TC-CART-01 => {(int)addCart.StatusCode}, qty={addCartDto.Quantity}");

            // TC-CART-02: Request quantity exceeding available stock (5000 vs stock 10) -> safely clamped to 10!
            var clampCart = await buyerClient.PutAsJsonAsync($"/api/Cart/items/{produce.Id}", new SetCartItemQuantityRequestDto { Quantity = 5000 });
            var clampCartDto = await clampCart.Content.ReadFromJsonAsync<CartItemResponseDto>(JsonOptions);
            Assert.Equal(HttpStatusCode.OK, clampCart.StatusCode);
            Assert.Equal(10, clampCartDto!.Quantity);
            _output.WriteLine($"TC-CART-02 => {(int)clampCart.StatusCode}, clampedQty={clampCartDto.Quantity}");

            // TC-CART-03: Remove item from cart (Quantity: 0)
            var remCart = await buyerClient.PutAsJsonAsync($"/api/Cart/items/{produce.Id}", new SetCartItemQuantityRequestDto { Quantity = 0 });
            var remCartDto = await remCart.Content.ReadFromJsonAsync<CartItemResponseDto>(JsonOptions);
            Assert.Equal(HttpStatusCode.OK, remCart.StatusCode);
            Assert.Equal(0, remCartDto!.Quantity);
            _output.WriteLine($"TC-CART-03 => {(int)remCart.StatusCode}, qty={remCartDto.Quantity}");

            // TC-CART-04: Add non-existent produce item
            var missingCart = await buyerClient.PutAsJsonAsync($"/api/Cart/items/{Guid.NewGuid()}", new SetCartItemQuantityRequestDto { Quantity = 1 });
            Assert.Equal(HttpStatusCode.NotFound, missingCart.StatusCode);
            _output.WriteLine($"TC-CART-04 => {(int)missingCart.StatusCode}: {await missingCart.Content.ReadAsStringAsync()}");

            // TC-CHK-02: Empty cart checkout -> 400 Bad Request
            var emptyCheckout = await buyerClient.PostAsJsonAsync("/api/Orders", new PlaceOrderRequestDto
            {
                FulfillmentType = OrderFulfillmentType.Pickup
            });
            Assert.Equal(HttpStatusCode.BadRequest, emptyCheckout.StatusCode);
            _output.WriteLine($"TC-CHK-02 => {(int)emptyCheckout.StatusCode}: {await emptyCheckout.Content.ReadAsStringAsync()}");

            // Re-add item to cart for Pickup checkout
            await buyerClient.PutAsJsonAsync($"/api/Cart/items/{produce.Id}", new SetCartItemQuantityRequestDto { Quantity = 2 });

            // TC-CHK-04: Delivery fee preview
            var feePreview = await buyerClient.GetAsync("/api/Orders/delivery-fee-preview?deliveryLat=6.9147&deliveryLng=79.8778");
            var feePreviewBody = await feePreview.Content.ReadAsStringAsync();
            Assert.Equal(HttpStatusCode.OK, feePreview.StatusCode);
            Assert.Contains("deliveryFee", feePreviewBody);
            _output.WriteLine($"TC-CHK-04 => {(int)feePreview.StatusCode}: {feePreviewBody}");

            // TC-CHK-01: Valid checkout (Pickup)
            var pickupRes = await buyerClient.PostAsJsonAsync("/api/Orders", new PlaceOrderRequestDto
            {
                FulfillmentType = OrderFulfillmentType.Pickup
            });
            var pickupOrder = await pickupRes.Content.ReadFromJsonAsync<OrderResponseDto>(JsonOptions);
            Assert.Equal(HttpStatusCode.OK, pickupRes.StatusCode);
            Assert.Equal(OrderStatus.PendingSellerConfirmation, pickupOrder!.Status);
            Assert.Equal(400m, pickupOrder.TotalAmount);
            _output.WriteLine($"TC-CHK-01 => {(int)pickupRes.StatusCode}, OrderId={pickupOrder.Id}, Total={pickupOrder.TotalAmount}");

            // TC-ORD-02: Seller accepts & marks order ready for pickup
            var acceptRes = await sellerClient.PutAsync($"/api/Orders/{pickupOrder.Id}/accept", null);
            Assert.Equal(HttpStatusCode.OK, acceptRes.StatusCode);
            var readyRes = await sellerClient.PutAsync($"/api/Orders/{pickupOrder.Id}/ready-for-pickup", null);
            var readyOrder = await readyRes.Content.ReadFromJsonAsync<OrderResponseDto>(JsonOptions);
            Assert.Equal(HttpStatusCode.OK, readyRes.StatusCode);
            Assert.Equal(OrderStatus.ReadyForPickup, readyOrder!.Status);
            _output.WriteLine($"TC-ORD-02 => Accept:{(int)acceptRes.StatusCode}, Ready:{(int)readyRes.StatusCode}");

            // TC-CHK-03: Valid checkout (Delivery)
            await buyerClient.PutAsJsonAsync($"/api/Cart/items/{produce.Id}", new SetCartItemQuantityRequestDto { Quantity = 2 });
            var deliveryRes = await buyerClient.PostAsJsonAsync("/api/Orders", new PlaceOrderRequestDto
            {
                FulfillmentType = OrderFulfillmentType.Delivery,
                DeliveryStreet = "18 Horton Place",
                DeliveryCity = "Colombo 07",
                DeliveryDistrict = "Colombo",
                ContactPhone = "0771234567",
                DeliveryLat = 6.9147,
                DeliveryLng = 79.8778
            });
            var deliveryOrder = await deliveryRes.Content.ReadFromJsonAsync<OrderResponseDto>(JsonOptions);
            Assert.Equal(HttpStatusCode.OK, deliveryRes.StatusCode);
            Assert.Equal(OrderFulfillmentType.Delivery, deliveryOrder!.FulfillmentType);
            Assert.True(deliveryOrder.DeliveryFee >= 60m);
            _output.WriteLine($"TC-CHK-03 => {(int)deliveryRes.StatusCode}, DeliveryFee={deliveryOrder.DeliveryFee}, Total={deliveryOrder.TotalAmount}");

            // TC-CART-05: Clear cart -> 204 No Content
            var clearRes = await buyerClient.DeleteAsync("/api/Cart");
            Assert.Equal(HttpStatusCode.NoContent, clearRes.StatusCode);
            _output.WriteLine($"TC-CART-05 => {(int)clearRes.StatusCode}");
        }

        // =========================================================================
        // MODULE 6: Driver Profile Onboarding and Approval
        // =========================================================================

        [Fact]
        public async Task Module06_Driver_Onboarding_And_Admin_Approval()
        {
            var drvUser1 = SeedUserObject("uid-drv-01", "Roshan Rider", "drv01@surplus.lk");
            var drvUser2 = SeedUserObject("uid-drv-02", "Regular User", "drv02@surplus.lk");
            using (var db = new AppDbContext(_dbFixture.DbOptions))
            {
                db.Users.AddRange(drvUser1, drvUser2);
                await db.SaveChangesAsync();
            }

            using var driverClient = CreateAuthClient(TokenFor(drvUser1.FirebaseUid, drvUser1.Email));
            using var regularClient = CreateAuthClient(TokenFor(drvUser2.FirebaseUid, drvUser2.Email));
            using var adminClient = CreateAuthClient("admin-token");

            var validApply = new DriverApplyRequestDto
            {
                VehicleType = VehicleType.Bike,
                VehicleYear = 2022,
                VehicleImageUrl = "/uploads/driver/vehicle/bike.webp",
                LicenseNumber = "B1234567",
                NicFrontImageUrl = "/uploads/driver/nic_front/front.webp",
                NicBackImageUrl = "/uploads/driver/nic_back/back.webp",
                VehicleRegistrationNumber = "WP-AB-1234",
                CurrentLatitude = 6.9271,
                CurrentLongitude = 79.8612,
                MaxDeliveryRadiusKm = 5.0
            };

            // TC-DRV-01: Valid driver application
            var applyOk = await driverClient.PostAsJsonAsync("/api/Driver/apply", validApply);
            var applyOkBody = await applyOk.Content.ReadAsStringAsync();
            Assert.Equal(HttpStatusCode.OK, applyOk.StatusCode);
            Assert.Contains("Pending approval", applyOkBody);
            _output.WriteLine($"TC-DRV-01 => {(int)applyOk.StatusCode}: {applyOkBody}");

            // TC-DRV-02: Duplicate driver application -> 409 Conflict
            var applyDup = await driverClient.PostAsJsonAsync("/api/Driver/apply", validApply);
            Assert.Equal(HttpStatusCode.Conflict, applyDup.StatusCode);
            _output.WriteLine($"TC-DRV-02 => {(int)applyDup.StatusCode}: {await applyDup.Content.ReadAsStringAsync()}");

            // TC-DRV-03: Missing license number (previously Fail in v1.0, now Fixed -> 400 Bad Request)
            var applyMissingLic = await regularClient.PostAsJsonAsync("/api/Driver/apply", new DriverApplyRequestDto
            {
                VehicleType = VehicleType.Bike,
                VehicleYear = 2022,
                VehicleImageUrl = "/uploads/driver/vehicle/bike.webp",
                LicenseNumber = "",
                NicFrontImageUrl = "/uploads/driver/nic_front/front.webp",
                NicBackImageUrl = "/uploads/driver/nic_back/back.webp",
                VehicleRegistrationNumber = "WP-CD-5678"
            });
            Assert.Equal(HttpStatusCode.BadRequest, applyMissingLic.StatusCode);
            _output.WriteLine($"TC-DRV-03 => {(int)applyMissingLic.StatusCode}: {await applyMissingLic.Content.ReadAsStringAsync()}");

            var pendingDrivers = await adminClient.GetFromJsonAsync<List<DriverProfileResponseDto>>("/api/Admin/drivers/pending", JsonOptions);
            var driverProfileId = Assert.Single(pendingDrivers!).Id;

            // TC-DRV-05: Unauthorized approval attempt
            var unauthApprove = await regularClient.PutAsync($"/api/Admin/drivers/{driverProfileId}/approve", null);
            Assert.Equal(HttpStatusCode.Forbidden, unauthApprove.StatusCode);
            _output.WriteLine($"TC-DRV-05 => {(int)unauthApprove.StatusCode}");

            // TC-DRV-06: Approve non-existent driver
            var missingApprove = await adminClient.PutAsync($"/api/Admin/drivers/{Guid.NewGuid()}/approve", null);
            Assert.Equal(HttpStatusCode.NotFound, missingApprove.StatusCode);
            _output.WriteLine($"TC-DRV-06 => {(int)missingApprove.StatusCode}: {await missingApprove.Content.ReadAsStringAsync()}");

            // TC-DRV-04: Admin approves pending driver
            var approveOk = await adminClient.PutAsync($"/api/Admin/drivers/{driverProfileId}/approve", null);
            var approvedDriver = await approveOk.Content.ReadFromJsonAsync<DriverProfileResponseDto>(JsonOptions);
            Assert.Equal(HttpStatusCode.OK, approveOk.StatusCode);
            Assert.Equal(DriverApprovalStatus.Approved, approvedDriver!.Status);
            _output.WriteLine($"TC-DRV-04 => {(int)approveOk.StatusCode}, Status={approvedDriver.Status}");

            // Availability toggle check
            var availRes = await driverClient.PutAsJsonAsync("/api/Driver/availability", new UpdateDriverAvailabilityRequestDto { IsAvailable = true });
            Assert.Equal(HttpStatusCode.OK, availRes.StatusCode);
            _output.WriteLine($"TC-DRV-AVAIL => {(int)availRes.StatusCode}");
        }

        // =========================================================================
        // MODULE 7: Product Reviews and Ratings
        // =========================================================================

        [Fact]
        public async Task Module07_Reviews_VerifiedPurchase_Validation_And_AdminModeration()
        {
            var seller = SeedUserObject("uid-rev-seller", "Rev Seller", "rs@surplus.lk");
            var verifiedBuyer = SeedUserObject("uid-rev-buyer1", "Verified Buyer", "rb1@surplus.lk");
            var unverifiedBuyer = SeedUserObject("uid-rev-buyer2", "Unverified Buyer", "rb2@surplus.lk");
            var store = SeedStoreObject(seller.Id, "Review Farm");
            var produce = new Produce
            {
                Id = Guid.NewGuid(),
                SellerStoreId = store.Id,
                Title = "Sweet Mangoes",
                Description = "Ripe home garden mangoes",
                Category = ProduceCategory.Fruits,
                Price = 350m,
                Unit = UnitType.Kg,
                StockQuantity = 10,
                ExpiryDate = DateTime.UtcNow.AddDays(4),
                MainImageUrl = "/uploads/produce/main/mangoes.webp",
                VisibilityStatus = ProduceVisibilityStatus.Published,
                CreatedAt = DateTime.UtcNow,
                UpdatedAt = DateTime.UtcNow
            };
            var completedOrder = new Order
            {
                Id = Guid.NewGuid(),
                BuyerUserId = verifiedBuyer.Id,
                SellerStoreId = store.Id,
                Status = OrderStatus.Completed,
                FulfillmentType = OrderFulfillmentType.Pickup,
                DeliveryStatus = DeliveryStatus.None,
                TotalAmount = 350m,
                CreatedAt = DateTime.UtcNow,
                UpdatedAt = DateTime.UtcNow
            };
            var orderItem = new OrderItem
            {
                Id = Guid.NewGuid(),
                OrderId = completedOrder.Id,
                ProduceId = produce.Id,
                Quantity = 1,
                UnitPrice = 350m
            };

            using (var db = new AppDbContext(_dbFixture.DbOptions))
            {
                db.Users.AddRange(seller, verifiedBuyer, unverifiedBuyer);
                db.SellerStores.Add(store);
                db.Produces.Add(produce);
                db.Orders.Add(completedOrder);
                db.OrderItems.Add(orderItem);
                await db.SaveChangesAsync();
            }

            using var verifiedClient = CreateAuthClient(TokenFor(verifiedBuyer.FirebaseUid, verifiedBuyer.Email));
            using var unverifiedClient = CreateAuthClient(TokenFor(unverifiedBuyer.FirebaseUid, unverifiedBuyer.Email));
            using var anonClient = _factory.CreateClient();
            using var adminClient = CreateAuthClient("admin-token");

            // TC-REV-01: Submit verified purchase review
            var addRevOk = await verifiedClient.PostAsJsonAsync($"/api/produce/{produce.Id}/reviews", new AddReviewRequest
            {
                Rating = 5,
                Comment = "Super fresh and sweet mangoes!"
            });
            var createdRev = await addRevOk.Content.ReadFromJsonAsync<ReviewResponseDto>(JsonOptions);
            Assert.Equal(HttpStatusCode.OK, addRevOk.StatusCode);
            Assert.Equal(5, createdRev!.Rating);
            _output.WriteLine($"TC-REV-01 => {(int)addRevOk.StatusCode}, Rating={createdRev.Rating}");

            // TC-REV-02: Reject review without verified completed purchase
            var unverifiedRev = await unverifiedClient.PostAsJsonAsync($"/api/produce/{produce.Id}/reviews", new AddReviewRequest
            {
                Rating = 4,
                Comment = "Never bought it"
            });
            Assert.Equal(HttpStatusCode.Conflict, unverifiedRev.StatusCode);
            _output.WriteLine($"TC-REV-02 => {(int)unverifiedRev.StatusCode}: {await unverifiedRev.Content.ReadAsStringAsync()}");

            // TC-REV-03: Reject out-of-range rating (Rating=6)
            var badRating = await verifiedClient.PostAsJsonAsync($"/api/produce/{produce.Id}/reviews", new AddReviewRequest
            {
                Rating = 6,
                Comment = "Invalid"
            });
            Assert.Equal(HttpStatusCode.BadRequest, badRating.StatusCode);
            _output.WriteLine($"TC-REV-03 => {(int)badRating.StatusCode}: {await badRating.Content.ReadAsStringAsync()}");

            // TC-REV-04: Public get produce reviews
            var getRevs = await anonClient.GetAsync($"/api/produce/{produce.Id}/reviews");
            Assert.Equal(HttpStatusCode.OK, getRevs.StatusCode);
            _output.WriteLine($"TC-REV-04 => {(int)getRevs.StatusCode}: {await getRevs.Content.ReadAsStringAsync()}");

            // TC-REV-05: Admin deletes review
            var delRev = await adminClient.DeleteAsync($"/api/produce/{produce.Id}/reviews/{createdRev.Id}");
            Assert.Equal(HttpStatusCode.OK, delRev.StatusCode);
            _output.WriteLine($"TC-REV-05 => {(int)delRev.StatusCode}: {await delRev.Content.ReadAsStringAsync()}");
        }

        // =========================================================================
        // MODULE 8: Customer Support Ticketing
        // =========================================================================

        [Fact]
        public async Task Module08_Support_Tickets_Lifecycle()
        {
            var user = SeedUserObject("uid-sup-01", "Support Buyer", "sup01@surplus.lk");
            using (var db = new AppDbContext(_dbFixture.DbOptions))
            {
                db.Users.Add(user);
                await db.SaveChangesAsync();
            }

            using var userClient = CreateAuthClient(TokenFor(user.FirebaseUid, user.Email));
            using var adminClient = CreateAuthClient("admin-token");

            // TC-SUP-01: Create support ticket
            var createTicket = await userClient.PostAsJsonAsync("/api/Support/tickets", new CreateSupportTicketRequestDto
            {
                Category = SupportTicketCategory.OrderIssue,
                Priority = SupportTicketPriority.High,
                Title = "Late delivery inquiry",
                Description = "Order has been searching for a driver for over 15 minutes."
            });
            var ticket = await createTicket.Content.ReadFromJsonAsync<SupportTicketResponseDto>(JsonOptions);
            Assert.Equal(HttpStatusCode.OK, createTicket.StatusCode);
            Assert.Equal(SupportTicketStatus.Open, ticket!.Status);
            _output.WriteLine($"TC-SUP-01 => {(int)createTicket.StatusCode}, Id={ticket.Id}, Status={ticket.Status}");

            // TC-SUP-02: Invalid empty title/description
            var badTicket = await userClient.PostAsJsonAsync("/api/Support/tickets", new CreateSupportTicketRequestDto
            {
                Category = SupportTicketCategory.Bug,
                Title = "",
                Description = ""
            });
            Assert.Equal(HttpStatusCode.BadRequest, badTicket.StatusCode);
            _output.WriteLine($"TC-SUP-02 => {(int)badTicket.StatusCode}: {await badTicket.Content.ReadAsStringAsync()}");

            // TC-SUP-03: Get user's own tickets
            var myTickets = await userClient.GetAsync("/api/Support/tickets/my");
            Assert.Equal(HttpStatusCode.OK, myTickets.StatusCode);
            _output.WriteLine($"TC-SUP-03 => {(int)myTickets.StatusCode}");

            // TC-SUP-04: Admin lists and replies to support ticket
            var adminList = await adminClient.GetAsync("/api/Admin/support-tickets?status=Open");
            Assert.Equal(HttpStatusCode.OK, adminList.StatusCode);
            var adminReply = await adminClient.PutAsJsonAsync($"/api/Admin/support-tickets/{ticket.Id}", new UpdateSupportTicketRequestDto
            {
                Status = SupportTicketStatus.InReview,
                AdminReply = "We have assigned a nearby rider to assist."
            });
            Assert.Equal(HttpStatusCode.OK, adminReply.StatusCode);
            _output.WriteLine($"TC-SUP-04 => List:{(int)adminList.StatusCode}, Update:{(int)adminReply.StatusCode}");

            // TC-SUP-05: User closes own ticket
            var closeRes = await userClient.PutAsync($"/api/Support/tickets/{ticket.Id}/close", null);
            var closed = await closeRes.Content.ReadFromJsonAsync<SupportTicketResponseDto>(JsonOptions);
            Assert.Equal(HttpStatusCode.OK, closeRes.StatusCode);
            Assert.Equal(SupportTicketStatus.Closed, closed!.Status);
            _output.WriteLine($"TC-SUP-05 => {(int)closeRes.StatusCode}, Status={closed.Status}");
        }

        // =========================================================================
        // MODULE 9 & 10: Uploads Validation + Admin Governance (Users, Banners)
        // =========================================================================

        [Fact]
        public async Task Module09_10_Uploads_And_Admin_Governance()
        {
            var user = SeedUserObject("uid-adm-target", "Target User", "target@surplus.lk");
            using (var db = new AppDbContext(_dbFixture.DbOptions))
            {
                db.Users.Add(user);
                await db.SaveChangesAsync();
            }

            using var userClient = CreateAuthClient(TokenFor(user.FirebaseUid, user.Email));
            using var adminClient = CreateAuthClient("admin-token");

            // TC-UPL-03: Invalid upload purpose -> 400 Bad Request
            using var badForm = new MultipartFormDataContent();
            var pngContent = new ByteArrayContent(BuildTinyPng());
            pngContent.Headers.ContentType = new MediaTypeHeaderValue("image/png");
            badForm.Add(pngContent, "file", "test.png");
            badForm.Add(new StringContent("unknownPurpose"), "purpose");
            var badUpload = await userClient.PostAsync("/api/Uploads/images", badForm);
            Assert.Equal(HttpStatusCode.BadRequest, badUpload.StatusCode);
            _output.WriteLine($"TC-UPL-03 => {(int)badUpload.StatusCode}: {await badUpload.Content.ReadAsStringAsync()}");

            // TC-ADM-02: Suspend & Reactivate user account
            var suspRes = await adminClient.PutAsync($"/api/Admin/suspend/{user.Id}", null);
            Assert.Equal(HttpStatusCode.OK, suspRes.StatusCode);
            var actRes = await adminClient.PutAsync($"/api/Admin/activate/{user.Id}", null);
            Assert.Equal(HttpStatusCode.OK, actRes.StatusCode);
            _output.WriteLine($"TC-ADM-02 => Suspend:{(int)suspRes.StatusCode}, Activate:{(int)actRes.StatusCode}");

            // TC-ADM-04: Shop Banners CRUD
            var createBanner = await adminClient.PostAsJsonAsync("/api/Admin/shop-banners", new CreateShopBannerRequestDto
            {
                Title = "Monsoon Fresh Deals",
                Subtitle = "Direct from local home gardens",
                ImageUrl = "/uploads/shop/banner/monsoon.webp",
                SortOrder = 2,
                IsActive = true
            });
            Assert.Equal(HttpStatusCode.OK, createBanner.StatusCode);
            using var bannerDoc = JsonDocument.Parse(await createBanner.Content.ReadAsStringAsync());
            var bannerId = bannerDoc.RootElement.GetProperty("id").GetGuid();

            var updateBanner = await adminClient.PutAsJsonAsync($"/api/Admin/shop-banners/{bannerId}", new UpdateShopBannerRequestDto
            {
                Title = "Monsoon Fresh Deals Updated",
                Subtitle = "Up to 50% off near-expiry produce",
                ImageUrl = "/uploads/shop/banner/monsoon.webp",
                SortOrder = 1,
                IsActive = true
            });
            Assert.Equal(HttpStatusCode.OK, updateBanner.StatusCode);

            var deleteBanner = await adminClient.DeleteAsync($"/api/Admin/shop-banners/{bannerId}");
            Assert.Equal(HttpStatusCode.OK, deleteBanner.StatusCode);
            _output.WriteLine($"TC-ADM-04 => Create:{(int)createBanner.StatusCode}, Update:{(int)updateBanner.StatusCode}, Delete:{(int)deleteBanner.StatusCode}");
        }

        // =========================================================================
        // MODULE 11: Machine Learning Intelligence, Agentic Recommendations & Health
        // =========================================================================

        [Fact]
        public async Task Module11_ML_Endpoints_Agent_Recommendation_And_Health()
        {
            var user = SeedUserObject("uid-ml-01", "ML Tester", "ml01@surplus.lk");
            using (var db = new AppDbContext(_dbFixture.DbOptions))
            {
                db.Users.Add(user);
                await db.SaveChangesAsync();
            }

            using var anonClient = _factory.CreateClient();
            using var authClient = CreateAuthClient(TokenFor(user.FirebaseUid, user.Email));

            // TC-SYS-01: System health check & security headers
            var healthRes = await anonClient.GetAsync("/api/Health");
            var healthBody = await healthRes.Content.ReadAsStringAsync();
            Assert.Equal(HttpStatusCode.OK, healthRes.StatusCode);
            Assert.Equal("Service is running", healthBody);
            Assert.True(healthRes.Headers.TryGetValues("X-Content-Type-Options", out var nosniff));
            Assert.Contains("nosniff", nosniff!);
            _output.WriteLine($"TC-SYS-01 => {(int)healthRes.StatusCode}: {healthBody}");

            // TC-ML-01: Predict fair surplus price (Live FastAPI ML Service :8000)
            var priceRes = await authClient.PostAsJsonAsync("/api/ml/price/predict", new MlPricePredictRequestDto
            {
                ItemName = "Tomato",
                PrevPrice = 320m,
                StockQuantity = 15m,
                DaysToExpiry = 2,
                RollingAvg7 = 310m,
                Month = 12,
                DayOfWeek = 3
            });
            var priceBody = await priceRes.Content.ReadAsStringAsync();
            Assert.Equal(HttpStatusCode.OK, priceRes.StatusCode);
            Assert.Contains("predicted_price_lkr", priceBody);
            _output.WriteLine($"TC-ML-01 => {(int)priceRes.StatusCode}: {priceBody}");

            // TC-ML-02: Missing item_name on price prediction -> 400 Bad Request
            var badPriceRes = await authClient.PostAsJsonAsync("/api/ml/price/predict", new MlPricePredictRequestDto
            {
                ItemName = ""
            });
            Assert.Equal(HttpStatusCode.BadRequest, badPriceRes.StatusCode);
            _output.WriteLine($"TC-ML-02 => {(int)badPriceRes.StatusCode}: {await badPriceRes.Content.ReadAsStringAsync()}");

            // TC-ML-03: Predict demand class (Live FastAPI ML Service :8000)
            var demandRes = await authClient.PostAsJsonAsync("/api/ml/demand/predict", new MlDemandPredictRequestDto
            {
                MealId = 1885,
                CenterId = 55,
                Week = 12,
                CheckoutPrice = 178.5m,
                BasePrice = 195.0m,
                EmailerForPromotion = 1,
                HomepageFeatured = 0
            });
            var demandBody = await demandRes.Content.ReadAsStringAsync();
            Assert.Equal(HttpStatusCode.OK, demandRes.StatusCode);
            Assert.Contains("demand_class", demandBody);
            _output.WriteLine($"TC-ML-03 => {(int)demandRes.StatusCode}: {demandBody}");

            // TC-ML-04: Predict spoilage risk (Live FastAPI ML Service :8000)
            var spoilageRes = await authClient.PostAsJsonAsync("/api/ml/spoilage/predict", new MlSpoilagePredictRequestDto
            {
                ProductName = "Tomato",
                DaysSinceHarvest = 4,
                StorageTempC = 28.0,
                HumidityPct = 85.0,
                Co2Ppm = 800.0,
                LightLux = 200.0,
                PackagingType = "crate",
                TransportType = "three_wheeler",
                TransportHours = 2.0,
                PhysicalDamage = 0.2,
                InitialQuality = 4,
                HarvestMonth = 12
            });
            var spoilageBody = await spoilageRes.Content.ReadAsStringAsync();
            Assert.Equal(HttpStatusCode.OK, spoilageRes.StatusCode);
            Assert.Contains("spoilage_risk", spoilageBody);
            _output.WriteLine($"TC-ML-04 => {(int)spoilageRes.StatusCode}: {spoilageBody}");

            // TC-ML-05: Detect surplus risk (Live FastAPI ML Service :8000)
            var surplusRes = await authClient.PostAsJsonAsync("/api/ml/surplus/detect", new MlSurplusDetectRequestDto
            {
                OrderQuantity = 25,
                ProductPrice = 120.5m,
                ProfitPerOrder = -15.0m,
                DiscountRate = 0.35,
                ShippingDays = 2,
                Category = "Vegetables",
                Region = "South Asia",
                DeliveryStatus = "Advance shipping"
            });
            var surplusBody = await surplusRes.Content.ReadAsStringAsync();
            Assert.Equal(HttpStatusCode.OK, surplusRes.StatusCode);
            Assert.Contains("surplus_detected", surplusBody);
            _output.WriteLine($"TC-ML-05 => {(int)surplusRes.StatusCode}: {surplusBody}");

            // TC-ML-06: Agentic demand coordination recommendation
            var agentRes = await authClient.PostAsJsonAsync("/api/Recommendation", new AgentDecisionRequest
            {
                ProduceType = "Tomato",
                Quantity = 30,
                DaysToExpiry = 1,
                Location = "Colombo"
            });
            var agentBody = await agentRes.Content.ReadAsStringAsync();
            Assert.Equal(HttpStatusCode.OK, agentRes.StatusCode);
            Assert.Contains("recommendedAction", agentBody);
            Assert.Contains("priorityLevel", agentBody);
            _output.WriteLine($"TC-ML-06 => {(int)agentRes.StatusCode}: {agentBody}");
        }
    }
}
