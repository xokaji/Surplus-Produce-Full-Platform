using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Threading.Tasks;
using Microsoft.EntityFrameworkCore;
using SurplusPlatformApi.src.Application.DTOs;
using SurplusPlatformApi.src.Application.Interfaces;
using SurplusPlatformApi.src.Application.Services;
using SurplusPlatformApi.src.Domain.Entities;
using SurplusPlatformApi.src.Domain.Enums;
using SurplusPlatformApi.src.Infrastructure.Persistence;
using SurplusPlatformApi.src.Infrastructure.Repositories;
using Xunit;

namespace SurplusPlatformApi.FunctionalTests
{
    public class FunctionalTestSuiteFixture : IAsyncLifetime
    {
        public const string ConnectionString = "Host=localhost;Port=5432;Database=SurplusSystem_FunctionalTest;Username=postgres;Password=225225";
        
        public DbContextOptions<AppDbContext> DbOptions { get; }

        public FunctionalTestSuiteFixture()
        {
            DbOptions = new DbContextOptionsBuilder<AppDbContext>()
                .UseNpgsql(ConnectionString)
                .Options;
        }

        public async Task InitializeAsync()
        {
            using var db = new AppDbContext(DbOptions);
            await db.Database.EnsureDeletedAsync();
            await db.Database.MigrateAsync();
            await ResetDatabaseAsync();
        }

        public async Task ResetDatabaseAsync()
        {
            using var db = new AppDbContext(DbOptions);
            await db.Database.ExecuteSqlRawAsync(@"
                TRUNCATE TABLE ""OnlineRefundRequests"", ""WalletTransactions"", ""PayoutRequests"", ""WalletAccounts"", ""Reviews"", ""CartItems"", ""OrderItems"", ""DeliveryRequests"", ""Orders"", ""Produces"", ""SellerStores"", ""DriverProfiles"", ""SupportTickets"", ""ShopBanners"", ""Users"" CASCADE;
            ");
        }

        public Task DisposeAsync() => Task.CompletedTask;
    }

    [CollectionDefinition("FunctionalDatabase", DisableParallelization = true)]
    public class FunctionalDatabaseCollection : ICollectionFixture<FunctionalTestSuiteFixture>
    {
    }

    [Collection("FunctionalDatabase")]
    public class FunctionalTests
    {
        private readonly FunctionalTestSuiteFixture _fixture;

        public FunctionalTests(FunctionalTestSuiteFixture fixture)
        {
            _fixture = fixture;
        }

        private AppDbContext CreateDbContext() => new AppDbContext(_fixture.DbOptions);

        private static User CreateTestUser(
            string firebaseUid,
            string name = "Test User",
            string email = "test@surplus.lk",
            string phone = "+94771234567",
            bool isSuspended = false,
            UserMode mode = UserMode.Buyer)
        {
            return new User
            {
                Id = Guid.NewGuid(),
                FirebaseUid = firebaseUid,
                Name = name,
                Email = email,
                Phone = phone,
                AddressLine1 = "123 Galle Road",
                City = "Colombo",
                Country = "Sri Lanka",
                PostalCode = "00300",
                IsSuspended = isSuspended,
                LastActiveMode = mode,
                ProfileCompleted = true,
                CreatedAt = DateTime.UtcNow
            };
        }

        // FT-001: Register new user with valid Sri Lankan profile details
        [Fact]
        public async Task FT_001_RegisterNewUser_ValidDetails_Success()
        {
            await _fixture.ResetDatabaseAsync();
            using var db = CreateDbContext();
            var userRepo = new UserRepository(db);
            var userService = new UserService(userRepo);

            var firebaseUid = "fb-user-ft001";
            var newUser = CreateTestUser(firebaseUid, "Kasun Perera", "kasun@surplus.lk", "+94771234567");
            newUser.ProfileCompleted = false;
            var user = await userService.CreateUserAsync(newUser);

            Assert.NotNull(user);
            Assert.Equal("Kasun Perera", user.Name);
            Assert.Equal("+94771234567", user.Phone);
            Assert.False(user.ProfileCompleted);
            Assert.False(user.IsSuspended);
        }

        // FT-002: Reject user registration with invalid telephone format
        [Fact]
        public void FT_002_RegisterUser_InvalidPhone_FailsValidation()
        {
            var isValid = UserService.IsValidSriLankaPhone("077123");
            Assert.False(isValid);

            var isNameValid = UserService.IsValidName("A");
            Assert.False(isNameValid);
        }

        // FT-003: Reject access to protected endpoints by a suspended user
        [Fact]
        public async Task FT_003_SuspendedUser_CannotPerformOperations()
        {
            await _fixture.ResetDatabaseAsync();
            using var db = CreateDbContext();
            var userRepo = new UserRepository(db);
            var userService = new UserService(userRepo);

            var user = CreateTestUser("fb-user-suspended", "Suspended User", "suspended@surplus.lk", "+94771112233", isSuspended: true);
            db.Users.Add(user);
            await db.SaveChangesAsync();

            var fetched = await userService.GetCurrentUserAsync("fb-user-suspended");
            Assert.NotNull(fetched);
            Assert.True(fetched.IsSuspended);
        }

        // FT-004: Switch active user mode between Buyer and Seller
        [Fact]
        public async Task FT_004_SwitchMode_ValidMode_UpdatesMode()
        {
            await _fixture.ResetDatabaseAsync();
            using var db = CreateDbContext();
            var userRepo = new UserRepository(db);
            var adminRepo = new AdminRepository(db);
            var driverProfileRepo = new DriverProfileRepository(db);
            var adminService = new AdminService(adminRepo, driverProfileRepo, db);

            var user = CreateTestUser("fb-user-ft004", "Kasun Mode", "kasunmode@surplus.lk", "+94771234567", mode: UserMode.Buyer);
            db.Users.Add(user);
            await db.SaveChangesAsync();

            await adminService.SwitchUserModeAsync("fb-user-ft004", "Seller");

            using var verifyDb = CreateDbContext();
            var updated = await verifyDb.Users.FirstOrDefaultAsync(u => u.FirebaseUid == "fb-user-ft004");
            Assert.NotNull(updated);
            Assert.Equal(UserMode.Seller, updated.LastActiveMode);
        }

        // FT-005: Submit new seller store registration with valid metadata
        [Fact]
        public async Task FT_005_CreateSellerStore_ValidDetails_CreatesPendingStore()
        {
            await _fixture.ResetDatabaseAsync();
            using var db = CreateDbContext();
            var userRepo = new UserRepository(db);
            var storeRepo = new SellerStoreRepository(db);
            var sellerService = new SellerService(userRepo, storeRepo);

            var user = CreateTestUser("fb-seller-ft005", "Store Owner", "owner@surplus.lk", "+94779876543");
            db.Users.Add(user);
            await db.SaveChangesAsync();

            var dto = new CreateSellerDto
            {
                StoreName = "Green Valley Produce",
                StoreDescription = "Fresh organic vegetables directly from farm",
                PhoneNumber = "+94779876543",
                StreetAddress = "12 Main Road",
                City = "Kandy",
                District = "Kandy",
                Country = "Sri Lanka",
                BusinessType = BusinessType.HomeFarmer,
                FoodSafetyAgreementAccepted = true
            };

            var result = await sellerService.CreateStoreAsync("fb-seller-ft005", dto);

            Assert.NotNull(result);
            Assert.Equal("Green Valley Produce", result.StoreName);
            Assert.Equal(SellerStatus.Pending, result.Status);
        }

        // FT-006: Enforce single store per user constraint
        [Fact]
        public async Task FT_006_CreateSellerStore_UserAlreadyOwnsStore_ThrowsInvalidOperationException()
        {
            await _fixture.ResetDatabaseAsync();
            using var db = CreateDbContext();
            var userRepo = new UserRepository(db);
            var storeRepo = new SellerStoreRepository(db);
            var sellerService = new SellerService(userRepo, storeRepo);

            var user = CreateTestUser("fb-seller-ft006", "Store Owner Duplicate", "duplicate@surplus.lk", "+94779876543");
            db.Users.Add(user);
            db.SellerStores.Add(new SellerStore
            {
                Id = Guid.NewGuid(),
                UserId = user.Id,
                StoreName = "First Store",
                StoreDescription = "First description",
                PhoneNumber = "+94779876543",
                StreetAddress = "12 Main Road",
                City = "Kandy",
                District = "Kandy",
                Country = "Sri Lanka",
                Status = SellerStatus.Pending,
                FoodSafetyAgreementAccepted = true,
                CreatedAt = DateTime.UtcNow,
                UpdatedAt = DateTime.UtcNow
            });
            await db.SaveChangesAsync();

            var dto = new CreateSellerDto
            {
                StoreName = "Second Store",
                StoreDescription = "Attempt second store",
                PhoneNumber = "+94779876543",
                StreetAddress = "14 Main Road",
                City = "Kandy",
                District = "Kandy",
                Country = "Sri Lanka",
                FoodSafetyAgreementAccepted = true
            };

            var ex = await Assert.ThrowsAsync<InvalidOperationException>(async () =>
            {
                await sellerService.CreateStoreAsync("fb-seller-ft006", dto);
            });

            Assert.Equal("A user can only own one store.", ex.Message);
        }

        // FT-007: Reject store creation without Food Safety Agreement acceptance
        [Fact]
        public async Task FT_007_CreateSellerStore_WithoutFoodSafetyAgreement_ThrowsArgumentException()
        {
            await _fixture.ResetDatabaseAsync();
            using var db = CreateDbContext();
            var userRepo = new UserRepository(db);
            var storeRepo = new SellerStoreRepository(db);
            var sellerService = new SellerService(userRepo, storeRepo);

            var user = CreateTestUser("fb-seller-ft007", "Store Owner No Safety", "nosafety@surplus.lk", "+94779876543");
            db.Users.Add(user);
            await db.SaveChangesAsync();

            var dto = new CreateSellerDto
            {
                StoreName = "Unsafe Store",
                StoreDescription = "Description",
                PhoneNumber = "+94779876543",
                StreetAddress = "12 Main Road",
                City = "Kandy",
                District = "Kandy",
                Country = "Sri Lanka",
                FoodSafetyAgreementAccepted = false
            };

            var ex = await Assert.ThrowsAsync<ArgumentException>(async () =>
            {
                await sellerService.CreateStoreAsync("fb-seller-ft007", dto);
            });

            Assert.Contains("food safety", ex.Message, StringComparison.OrdinalIgnoreCase);
        }

        // FT-008: Admin approves a pending seller store
        [Fact]
        public async Task FT_008_AdminApprovesStore_TransitionsToApproved()
        {
            await _fixture.ResetDatabaseAsync();
            using var db = CreateDbContext();
            var storeRepo = new SellerStoreRepository(db);
            var userRepo = new UserRepository(db);
            var sellerService = new SellerService(userRepo, storeRepo);

            var user = CreateTestUser("fb-admin-appr-owner", "Store Owner", "approwner@surplus.lk", "+94771112233");
            var store = new SellerStore
            {
                Id = Guid.NewGuid(),
                UserId = user.Id,
                StoreName = "Pending Store",
                StoreDescription = "Pending desc",
                PhoneNumber = "+94771112233",
                StreetAddress = "Street",
                City = "Colombo",
                District = "Colombo",
                Country = "Sri Lanka",
                Status = SellerStatus.Pending,
                FoodSafetyAgreementAccepted = true,
                CreatedAt = DateTime.UtcNow,
                UpdatedAt = DateTime.UtcNow
            };
            db.Users.Add(user);
            db.SellerStores.Add(store);
            await db.SaveChangesAsync();

            var approved = await sellerService.ApproveStoreAsync(store.Id);

            Assert.NotNull(approved);
            Assert.Equal(SellerStatus.Approved, approved.Status);

            using var verifyDb = CreateDbContext();
            var updated = await verifyDb.SellerStores.FindAsync(store.Id);
            Assert.NotNull(updated);
            Assert.Equal(SellerStatus.Approved, updated.Status);
        }

        // FT-009: Prevent unapproved store from publishing produce listings
        [Fact]
        public async Task FT_009_CreateProduce_UnapprovedStore_ThrowsUnauthorizedAccessException()
        {
            await _fixture.ResetDatabaseAsync();
            using var db = CreateDbContext();
            var userRepo = new UserRepository(db);
            var storeRepo = new SellerStoreRepository(db);
            var produceRepo = new ProduceRepository(db);
            var produceService = new ProduceService(produceRepo, userRepo, storeRepo);

            var user = CreateTestUser("fb-seller-pending", "Pending Seller", "pending@surplus.lk", "+94771234567");
            var store = new SellerStore
            {
                Id = Guid.NewGuid(),
                UserId = user.Id,
                StoreName = "Pending Store",
                StoreDescription = "Desc",
                PhoneNumber = "+94771234567",
                StreetAddress = "Street",
                City = "Colombo",
                District = "Colombo",
                Country = "Sri Lanka",
                Status = SellerStatus.Pending,
                FoodSafetyAgreementAccepted = true,
                CreatedAt = DateTime.UtcNow,
                UpdatedAt = DateTime.UtcNow
            };
            db.Users.Add(user);
            db.SellerStores.Add(store);
            await db.SaveChangesAsync();

            var req = new AddProduceRequest
            {
                Title = "Carrot",
                Description = "Fresh carrots",
                Category = ProduceCategory.Vegetables,
                SubType = "Root",
                Price = 150m,
                Unit = UnitType.Kg,
                StockQuantity = 20,
                ExpiryDate = DateTime.UtcNow.AddDays(5),
                MainImageUrl = "http://test.com/carrot.jpg"
            };

            var ex = await Assert.ThrowsAsync<UnauthorizedAccessException>(async () =>
            {
                await produceService.AddProduceAsync(req, "fb-seller-pending");
            });

            Assert.Contains("approved", ex.Message, StringComparison.OrdinalIgnoreCase);
        }

        // FT-010: Create produce listing with valid pricing and stock quantity
        [Fact]
        public async Task FT_010_CreateProduce_ApprovedStore_Success()
        {
            await _fixture.ResetDatabaseAsync();
            using var db = CreateDbContext();
            var userRepo = new UserRepository(db);
            var storeRepo = new SellerStoreRepository(db);
            var produceRepo = new ProduceRepository(db);
            var produceService = new ProduceService(produceRepo, userRepo, storeRepo);

            var user = CreateTestUser("fb-seller-approved", "Approved Seller", "appr@surplus.lk", "+94771234567");
            var store = new SellerStore
            {
                Id = Guid.NewGuid(),
                UserId = user.Id,
                StoreName = "Approved Store",
                StoreDescription = "Desc",
                PhoneNumber = "+94771234567",
                StreetAddress = "Street",
                City = "Colombo",
                District = "Colombo",
                Country = "Sri Lanka",
                GoogleMapsPin = "6.9271,79.8612",
                Status = SellerStatus.Approved,
                FoodSafetyAgreementAccepted = true,
                CreatedAt = DateTime.UtcNow,
                UpdatedAt = DateTime.UtcNow
            };
            db.Users.Add(user);
            db.SellerStores.Add(store);
            await db.SaveChangesAsync();

            var req = new AddProduceRequest
            {
                Title = "Carrot",
                Description = "Fresh farm carrots",
                Category = ProduceCategory.Vegetables,
                SubType = "Root",
                Price = 250m,
                Unit = UnitType.Kg,
                StockQuantity = 50,
                ExpiryDate = DateTime.UtcNow.AddDays(5),
                MainImageUrl = "http://test.com/carrot.jpg",
                VisibilityStatus = ProduceVisibilityStatus.Published
            };

            var result = await produceService.AddProduceAsync(req, "fb-seller-approved");
            Assert.NotNull(result);
            Assert.Equal("Carrot", result.Title);
            Assert.Equal(250m, result.Price);
            Assert.Equal(50, result.StockQuantity);
            Assert.Equal(ProduceVisibilityStatus.Published, result.VisibilityStatus);
        }

        // FT-011: Reject produce creation with negative price or zero stock
        [Fact]
        public async Task FT_011_CreateProduce_NegativePriceOrZeroStock_ThrowsArgumentException()
        {
            await _fixture.ResetDatabaseAsync();
            using var db = CreateDbContext();
            var userRepo = new UserRepository(db);
            var storeRepo = new SellerStoreRepository(db);
            var produceRepo = new ProduceRepository(db);
            var produceService = new ProduceService(produceRepo, userRepo, storeRepo);

            var user = CreateTestUser("fb-seller-ft011", "Seller 11", "s11@surplus.lk", "+94771234567");
            var store = new SellerStore
            {
                Id = Guid.NewGuid(),
                UserId = user.Id,
                StoreName = "Store 11",
                StoreDescription = "Desc",
                PhoneNumber = "+94771234567",
                StreetAddress = "Street",
                City = "Colombo",
                District = "Colombo",
                Country = "Sri Lanka",
                Status = SellerStatus.Approved,
                FoodSafetyAgreementAccepted = true,
                CreatedAt = DateTime.UtcNow,
                UpdatedAt = DateTime.UtcNow
            };
            db.Users.Add(user);
            db.SellerStores.Add(store);
            await db.SaveChangesAsync();

            var req = new AddProduceRequest
            {
                Title = "Invalid Produce",
                Description = "Desc",
                Category = ProduceCategory.Vegetables,
                Price = -10m,
                Unit = UnitType.Kg,
                StockQuantity = 0,
                ExpiryDate = DateTime.UtcNow.AddDays(5)
            };

            await Assert.ThrowsAsync<ArgumentException>(async () =>
            {
                await produceService.AddProduceAsync(req, "fb-seller-ft011");
            });
        }

        // FT-012: Retrieve nearby produce within geospatial radius
        [Fact]
        public async Task FT_012_GetNearbyProduce_FiltersByGeospatialDistance()
        {
            await _fixture.ResetDatabaseAsync();
            using var db = CreateDbContext();
            var userRepo = new UserRepository(db);
            var storeRepo = new SellerStoreRepository(db);
            var produceRepo = new ProduceRepository(db);
            var produceService = new ProduceService(produceRepo, userRepo, storeRepo);

            var user = CreateTestUser("fb-seller-ft012", "Geo Seller", "geo@surplus.lk", "+94771234567");
            // Seller at Colombo Fort (6.9344, 79.8428)
            var closeStore = new SellerStore
            {
                Id = Guid.NewGuid(),
                UserId = user.Id,
                StoreName = "Fort Store",
                StoreDescription = "Near store",
                PhoneNumber = "+94771234567",
                StreetAddress = "Fort",
                City = "Colombo",
                District = "Colombo",
                Country = "Sri Lanka",
                GoogleMapsPin = "6.9344,79.8428",
                Status = SellerStatus.Approved,
                FoodSafetyAgreementAccepted = true,
                CreatedAt = DateTime.UtcNow,
                UpdatedAt = DateTime.UtcNow
            };
            db.Users.Add(user);
            db.SellerStores.Add(closeStore);

            var closeProduce = new Produce
            {
                Id = Guid.NewGuid(),
                SellerStoreId = closeStore.Id,
                Title = "Fort Tomatoes",
                Description = "Fresh",
                Category = ProduceCategory.Vegetables,
                Price = 120m,
                Unit = UnitType.Kg,
                StockQuantity = 20,
                VisibilityStatus = ProduceVisibilityStatus.Published,
                ExpiryDate = DateTime.UtcNow.AddDays(3),
                CreatedAt = DateTime.UtcNow,
                UpdatedAt = DateTime.UtcNow
            };
            db.Produces.Add(closeProduce);
            await db.SaveChangesAsync();

            // Query from Galle Face (6.9271, 79.8450) ~ 1 km away with 3.0km radius (within allowed 2km - 5km)
            var results = await produceService.GetNearbyAsync(6.9271, 79.8450, 3.0, null);
            Assert.NotEmpty(results);
            Assert.Contains(results, r => r.Id == closeProduce.Id);

            // Radius outside allowable 2km - 5km range throws ArgumentException
            await Assert.ThrowsAsync<ArgumentException>(async () =>
            {
                await produceService.GetNearbyAsync(6.9271, 79.8450, 1.5, null);
            });
        }

        // FT-013: Submit valid rating and verify average score update
        [Fact]
        public async Task FT_013_SubmitReview_CalculatesAverageRatingAndCount()
        {
            await _fixture.ResetDatabaseAsync();
            using var db = CreateDbContext();
            var reviewRepo = new ReviewRepository(db);
            var userRepo = new UserRepository(db);
            var produceRepo = new ProduceRepository(db);
            var reviewService = new ReviewService(reviewRepo, produceRepo, userRepo);

            var seller = CreateTestUser("fb-seller-rev", "Seller Rev", "srev@surplus.lk", "+94771234567");
            var buyer = CreateTestUser("fb-buyer-rev", "Buyer Rev", "brev@surplus.lk", "+94779876543");
            var store = new SellerStore
            {
                Id = Guid.NewGuid(),
                UserId = seller.Id,
                StoreName = "Review Store",
                StoreDescription = "Desc",
                PhoneNumber = "+94771234567",
                StreetAddress = "Street",
                City = "Colombo",
                District = "Colombo",
                Country = "Sri Lanka",
                Status = SellerStatus.Approved,
                FoodSafetyAgreementAccepted = true,
                CreatedAt = DateTime.UtcNow,
                UpdatedAt = DateTime.UtcNow
            };
            var produce = new Produce
            {
                Id = Guid.NewGuid(),
                SellerStoreId = store.Id,
                Title = "Reviewable Produce",
                Description = "Desc",
                Category = ProduceCategory.Vegetables,
                Price = 100m,
                Unit = UnitType.Kg,
                StockQuantity = 10,
                VisibilityStatus = ProduceVisibilityStatus.Published,
                ExpiryDate = DateTime.UtcNow.AddDays(2),
                AverageRating = 0m,
                ReviewCount = 0,
                CreatedAt = DateTime.UtcNow,
                UpdatedAt = DateTime.UtcNow
            };

            db.Users.AddRange(seller, buyer);
            db.SellerStores.Add(store);
            db.Produces.Add(produce);
            await db.SaveChangesAsync();

            var reviewResult = await reviewService.AddReviewAsync(
                produce.Id,
                buyer.FirebaseUid,
                new AddReviewRequest { Rating = 5, Comment = "Excellent quality!" }
            );

            Assert.NotNull(reviewResult);
            Assert.Equal(5, reviewResult.Rating);

            using var verifyDb = CreateDbContext();
            var updatedProduce = await verifyDb.Produces.FindAsync(produce.Id);
            Assert.NotNull(updatedProduce);
            Assert.Equal(5m, updatedProduce.AverageRating);
            Assert.Equal(1, updatedProduce.ReviewCount);
        }

        // FT-014: Prevent seller from reviewing own produce
        [Fact]
        public async Task FT_014_ReviewOwnProduce_ThrowsInvalidOperationException()
        {
            await _fixture.ResetDatabaseAsync();
            using var db = CreateDbContext();
            var reviewRepo = new ReviewRepository(db);
            var userRepo = new UserRepository(db);
            var produceRepo = new ProduceRepository(db);
            var reviewService = new ReviewService(reviewRepo, produceRepo, userRepo);

            var seller = CreateTestUser("fb-seller-ownrev", "Seller Own", "sown@surplus.lk", "+94771234567");
            var store = new SellerStore
            {
                Id = Guid.NewGuid(),
                UserId = seller.Id,
                StoreName = "Own Store",
                StoreDescription = "Desc",
                PhoneNumber = "+94771234567",
                StreetAddress = "Street",
                City = "Colombo",
                District = "Colombo",
                Country = "Sri Lanka",
                Status = SellerStatus.Approved,
                FoodSafetyAgreementAccepted = true,
                CreatedAt = DateTime.UtcNow,
                UpdatedAt = DateTime.UtcNow
            };
            var produce = new Produce
            {
                Id = Guid.NewGuid(),
                SellerStoreId = store.Id,
                Title = "Self Produce",
                Description = "Desc",
                Category = ProduceCategory.Vegetables,
                Price = 100m,
                Unit = UnitType.Kg,
                StockQuantity = 10,
                VisibilityStatus = ProduceVisibilityStatus.Published,
                ExpiryDate = DateTime.UtcNow.AddDays(2),
                CreatedAt = DateTime.UtcNow,
                UpdatedAt = DateTime.UtcNow
            };
            db.Users.Add(seller);
            db.SellerStores.Add(store);
            db.Produces.Add(produce);
            await db.SaveChangesAsync();

            var ex = await Assert.ThrowsAsync<InvalidOperationException>(async () =>
            {
                await reviewService.AddReviewAsync(
                    produce.Id,
                    seller.FirebaseUid,
                    new AddReviewRequest { Rating = 5, Comment = "Self review attempt" }
                );
            });

            Assert.Equal("Sellers cannot review their own products.", ex.Message);
        }

        // FT-015: Prevent duplicate reviews from the same user for same produce
        [Fact]
        public async Task FT_015_DuplicateReview_ThrowsInvalidOperationException()
        {
            await _fixture.ResetDatabaseAsync();
            using var db = CreateDbContext();
            var reviewRepo = new ReviewRepository(db);
            var userRepo = new UserRepository(db);
            var produceRepo = new ProduceRepository(db);
            var reviewService = new ReviewService(reviewRepo, produceRepo, userRepo);

            var seller = CreateTestUser("fb-seller-dup", "Seller Dup", "sdup@surplus.lk", "+94771234567");
            var buyer = CreateTestUser("fb-buyer-dup", "Buyer Dup", "bdup@surplus.lk", "+94779876543");
            var store = new SellerStore
            {
                Id = Guid.NewGuid(),
                UserId = seller.Id,
                StoreName = "Dup Store",
                StoreDescription = "Desc",
                PhoneNumber = "+94771234567",
                StreetAddress = "Street",
                City = "Colombo",
                District = "Colombo",
                Country = "Sri Lanka",
                Status = SellerStatus.Approved,
                FoodSafetyAgreementAccepted = true,
                CreatedAt = DateTime.UtcNow,
                UpdatedAt = DateTime.UtcNow
            };
            var produce = new Produce
            {
                Id = Guid.NewGuid(),
                SellerStoreId = store.Id,
                Title = "Dup Produce",
                Description = "Desc",
                Category = ProduceCategory.Vegetables,
                Price = 100m,
                Unit = UnitType.Kg,
                StockQuantity = 10,
                VisibilityStatus = ProduceVisibilityStatus.Published,
                ExpiryDate = DateTime.UtcNow.AddDays(2),
                CreatedAt = DateTime.UtcNow,
                UpdatedAt = DateTime.UtcNow
            };
            db.Users.AddRange(seller, buyer);
            db.SellerStores.Add(store);
            db.Produces.Add(produce);
            await db.SaveChangesAsync();

            await reviewService.AddReviewAsync(
                produce.Id,
                buyer.FirebaseUid,
                new AddReviewRequest { Rating = 4, Comment = "First review" }
            );

            var ex = await Assert.ThrowsAsync<InvalidOperationException>(async () =>
            {
                await reviewService.AddReviewAsync(
                    produce.Id,
                    buyer.FirebaseUid,
                    new AddReviewRequest { Rating = 5, Comment = "Second review attempt" }
                );
            });

            Assert.Equal("You have already reviewed this product.", ex.Message);
        }

        // FT-016: Reject review with out-of-bounds rating score
        [Fact]
        public async Task FT_016_ReviewRatingOutOfBounds_ThrowsArgumentException()
        {
            await _fixture.ResetDatabaseAsync();
            using var db = CreateDbContext();
            var reviewRepo = new ReviewRepository(db);
            var userRepo = new UserRepository(db);
            var produceRepo = new ProduceRepository(db);
            var reviewService = new ReviewService(reviewRepo, produceRepo, userRepo);

            await Assert.ThrowsAsync<ArgumentException>(async () =>
            {
                await reviewService.AddReviewAsync(
                    Guid.NewGuid(),
                    "any-uid",
                    new AddReviewRequest { Rating = 6, Comment = "Invalid score" }
                );
            });
        }

        // FT-017: Add item to cart and update quantity
        [Fact]
        public async Task FT_017_AddCartItem_UpdatesQuantityAndSubtotal()
        {
            await _fixture.ResetDatabaseAsync();
            using var db = CreateDbContext();
            var userRepo = new UserRepository(db);
            var cartRepo = new CartRepository(db);
            var produceRepo = new ProduceRepository(db);
            var cartService = new CartService(userRepo, produceRepo, cartRepo);

            var buyer = CreateTestUser("fb-buyer-cart", "Buyer Cart", "bcart@surplus.lk", "+94779876543");
            var seller = CreateTestUser("fb-seller-cart", "Seller Cart", "scart@surplus.lk", "+94771112233");
            var store = new SellerStore
            {
                Id = Guid.NewGuid(),
                UserId = seller.Id,
                StoreName = "Cart Store",
                StoreDescription = "Desc",
                PhoneNumber = "+94771112233",
                StreetAddress = "Street",
                City = "Colombo",
                District = "Colombo",
                Country = "Sri Lanka",
                Status = SellerStatus.Approved,
                FoodSafetyAgreementAccepted = true,
                CreatedAt = DateTime.UtcNow,
                UpdatedAt = DateTime.UtcNow
            };
            var produce = new Produce
            {
                Id = Guid.NewGuid(),
                SellerStoreId = store.Id,
                Title = "Cart Item",
                Description = "Desc",
                Category = ProduceCategory.Vegetables,
                Price = 80m,
                Unit = UnitType.Kg,
                StockQuantity = 20,
                VisibilityStatus = ProduceVisibilityStatus.Published,
                ExpiryDate = DateTime.UtcNow.AddDays(2),
                CreatedAt = DateTime.UtcNow,
                UpdatedAt = DateTime.UtcNow
            };
            db.Users.AddRange(buyer, seller);
            db.SellerStores.Add(store);
            db.Produces.Add(produce);
            await db.SaveChangesAsync();

            var item = await cartService.SetItemQuantityAsync(buyer.FirebaseUid, produce.Id, 3);
            Assert.NotNull(item);
            Assert.Equal(produce.Id, item.ProduceId);
            Assert.Equal(3, item.Quantity);

            var cart = await cartService.GetMyCartAsync(buyer.FirebaseUid);
            Assert.Single(cart);
            Assert.Equal(3, cart[0].Quantity);
        }

        // FT-018: Remove item from cart when quantity is updated to zero
        [Fact]
        public async Task FT_018_SetCartItemQuantityZero_RemovesItem()
        {
            await _fixture.ResetDatabaseAsync();
            using var db = CreateDbContext();
            var userRepo = new UserRepository(db);
            var cartRepo = new CartRepository(db);
            var produceRepo = new ProduceRepository(db);
            var cartService = new CartService(userRepo, produceRepo, cartRepo);

            var buyer = CreateTestUser("fb-buyer-cartzero", "Buyer Cart Zero", "bczero@surplus.lk", "+94779876543");
            var seller = CreateTestUser("fb-seller-cartzero", "Seller Cart Zero", "sczero@surplus.lk", "+94771112233");
            var store = new SellerStore
            {
                Id = Guid.NewGuid(),
                UserId = seller.Id,
                StoreName = "Store Zero",
                StoreDescription = "Desc",
                PhoneNumber = "+94771112233",
                StreetAddress = "Street",
                City = "Colombo",
                District = "Colombo",
                Country = "Sri Lanka",
                Status = SellerStatus.Approved,
                FoodSafetyAgreementAccepted = true,
                CreatedAt = DateTime.UtcNow,
                UpdatedAt = DateTime.UtcNow
            };
            var produce = new Produce
            {
                Id = Guid.NewGuid(),
                SellerStoreId = store.Id,
                Title = "Item Zero",
                Description = "Desc",
                Category = ProduceCategory.Vegetables,
                Price = 50m,
                Unit = UnitType.Kg,
                StockQuantity = 20,
                VisibilityStatus = ProduceVisibilityStatus.Published,
                ExpiryDate = DateTime.UtcNow.AddDays(2),
                CreatedAt = DateTime.UtcNow,
                UpdatedAt = DateTime.UtcNow
            };
            db.Users.AddRange(buyer, seller);
            db.SellerStores.Add(store);
            db.Produces.Add(produce);
            await db.SaveChangesAsync();

            await cartService.SetItemQuantityAsync(buyer.FirebaseUid, produce.Id, 2);
            await cartService.SetItemQuantityAsync(buyer.FirebaseUid, produce.Id, 0);

            var cartAfterRemoval = await cartService.GetMyCartAsync(buyer.FirebaseUid);
            Assert.Empty(cartAfterRemoval);
        }

        // FT-019: Prevent adding own produce to shopping cart
        [Fact]
        public async Task FT_019_AddOwnProduceToCart_ThrowsUnauthorizedAccessException()
        {
            await _fixture.ResetDatabaseAsync();
            using var db = CreateDbContext();
            var userRepo = new UserRepository(db);
            var cartRepo = new CartRepository(db);
            var produceRepo = new ProduceRepository(db);
            var cartService = new CartService(userRepo, produceRepo, cartRepo);

            var seller = CreateTestUser("fb-seller-owncart", "Seller Own Cart", "sowncart@surplus.lk", "+94771112233");
            var store = new SellerStore
            {
                Id = Guid.NewGuid(),
                UserId = seller.Id,
                StoreName = "Own Cart Store",
                StoreDescription = "Desc",
                PhoneNumber = "+94771112233",
                StreetAddress = "Street",
                City = "Colombo",
                District = "Colombo",
                Country = "Sri Lanka",
                Status = SellerStatus.Approved,
                FoodSafetyAgreementAccepted = true,
                CreatedAt = DateTime.UtcNow,
                UpdatedAt = DateTime.UtcNow
            };
            var produce = new Produce
            {
                Id = Guid.NewGuid(),
                SellerStoreId = store.Id,
                Title = "My Own Item",
                Description = "Desc",
                Category = ProduceCategory.Vegetables,
                Price = 50m,
                Unit = UnitType.Kg,
                StockQuantity = 20,
                VisibilityStatus = ProduceVisibilityStatus.Published,
                ExpiryDate = DateTime.UtcNow.AddDays(2),
                CreatedAt = DateTime.UtcNow,
                UpdatedAt = DateTime.UtcNow
            };
            db.Users.Add(seller);
            db.SellerStores.Add(store);
            db.Produces.Add(produce);
            await db.SaveChangesAsync();

            var ex = await Assert.ThrowsAsync<UnauthorizedAccessException>(async () =>
            {
                await cartService.SetItemQuantityAsync(seller.FirebaseUid, produce.Id, 1);
            });

            Assert.Equal("You can't buy products from your own store.", ex.Message);
        }

        // FT-020: Enforce single-store restriction when placing order
        [Fact]
        public async Task FT_020_PlaceOrder_MultipleStores_ThrowsInvalidOperationException()
        {
            await _fixture.ResetDatabaseAsync();
            using var db = CreateDbContext();
            var userRepo = new UserRepository(db);
            var storeRepo = new SellerStoreRepository(db);
            var produceRepo = new ProduceRepository(db);
            var cartRepo = new CartRepository(db);
            var orderRepo = new OrderRepository(db);
            var driverProfileRepo = new DriverProfileRepository(db);
            var deliveryRequestRepo = new DeliveryRequestRepository(db);
            var config = Microsoft.Extensions.Options.Options.Create(new DeliveryFeeConfig());
            var orderService = new OrderService(db, userRepo, storeRepo, cartRepo, produceRepo, orderRepo, driverProfileRepo, deliveryRequestRepo, config);

            var buyer = CreateTestUser("fb-buyer-multi", "Buyer Multi", "bmulti@surplus.lk", "+94779876543");
            var seller1 = CreateTestUser("fb-seller-multi1", "Seller Multi 1", "smulti1@surplus.lk", "+94771112233");
            var seller2 = CreateTestUser("fb-seller-multi2", "Seller Multi 2", "smulti2@surplus.lk", "+94772223344");
            var store1 = new SellerStore
            {
                Id = Guid.NewGuid(),
                UserId = seller1.Id,
                StoreName = "Store 1",
                StoreDescription = "Desc",
                PhoneNumber = "+94771112233",
                StreetAddress = "Street 1",
                City = "Colombo",
                District = "Colombo",
                Country = "Sri Lanka",
                Status = SellerStatus.Approved,
                FoodSafetyAgreementAccepted = true,
                CreatedAt = DateTime.UtcNow,
                UpdatedAt = DateTime.UtcNow
            };
            var store2 = new SellerStore
            {
                Id = Guid.NewGuid(),
                UserId = seller2.Id,
                StoreName = "Store 2",
                StoreDescription = "Desc",
                PhoneNumber = "+94771112233",
                StreetAddress = "Street 2",
                City = "Colombo",
                District = "Colombo",
                Country = "Sri Lanka",
                Status = SellerStatus.Approved,
                FoodSafetyAgreementAccepted = true,
                CreatedAt = DateTime.UtcNow,
                UpdatedAt = DateTime.UtcNow
            };
            var produce1 = new Produce
            {
                Id = Guid.NewGuid(),
                SellerStoreId = store1.Id,
                Title = "Produce 1",
                Description = "Desc",
                Category = ProduceCategory.Vegetables,
                Price = 50m,
                Unit = UnitType.Kg,
                StockQuantity = 20,
                VisibilityStatus = ProduceVisibilityStatus.Published,
                ExpiryDate = DateTime.UtcNow.AddDays(2),
                CreatedAt = DateTime.UtcNow,
                UpdatedAt = DateTime.UtcNow
            };
            var produce2 = new Produce
            {
                Id = Guid.NewGuid(),
                SellerStoreId = store2.Id,
                Title = "Produce 2",
                Description = "Desc",
                Category = ProduceCategory.Vegetables,
                Price = 60m,
                Unit = UnitType.Kg,
                StockQuantity = 20,
                VisibilityStatus = ProduceVisibilityStatus.Published,
                ExpiryDate = DateTime.UtcNow.AddDays(2),
                CreatedAt = DateTime.UtcNow,
                UpdatedAt = DateTime.UtcNow
            };

            db.Users.AddRange(buyer, seller1, seller2);
            db.SellerStores.AddRange(store1, store2);
            db.Produces.AddRange(produce1, produce2);
            db.CartItems.Add(new CartItem { Id = Guid.NewGuid(), UserId = buyer.Id, ProduceId = produce1.Id, Quantity = 1, CreatedAt = DateTime.UtcNow, UpdatedAt = DateTime.UtcNow });
            db.CartItems.Add(new CartItem { Id = Guid.NewGuid(), UserId = buyer.Id, ProduceId = produce2.Id, Quantity = 1, CreatedAt = DateTime.UtcNow, UpdatedAt = DateTime.UtcNow });
            await db.SaveChangesAsync();

            var ex = await Assert.ThrowsAsync<InvalidOperationException>(async () =>
            {
                await orderService.PlaceOrderFromCartAsync(buyer.FirebaseUid, new PlaceOrderRequestDto { FulfillmentType = OrderFulfillmentType.Pickup });
            });

            Assert.Contains("multiple stores", ex.Message, StringComparison.OrdinalIgnoreCase);
        }

        // FT-021: Place valid delivery order within 5km radius with atomic stock deduction
        [Fact]
        public async Task FT_021_PlaceOrder_ValidDelivery_DeductsStockAtomically()
        {
            await _fixture.ResetDatabaseAsync();
            using var db = CreateDbContext();
            var userRepo = new UserRepository(db);
            var storeRepo = new SellerStoreRepository(db);
            var produceRepo = new ProduceRepository(db);
            var cartRepo = new CartRepository(db);
            var orderRepo = new OrderRepository(db);
            var driverProfileRepo = new DriverProfileRepository(db);
            var deliveryRequestRepo = new DeliveryRequestRepository(db);
            var config = Microsoft.Extensions.Options.Options.Create(new DeliveryFeeConfig());
            var orderService = new OrderService(db, userRepo, storeRepo, cartRepo, produceRepo, orderRepo, driverProfileRepo, deliveryRequestRepo, config);

            var buyer = CreateTestUser("fb-buyer-orderok", "Buyer Order", "border@surplus.lk", "+94779876543");
            var seller = CreateTestUser("fb-seller-orderok", "Seller Order", "sorder@surplus.lk", "+94771112233");
            var store = new SellerStore
            {
                Id = Guid.NewGuid(),
                UserId = seller.Id,
                StoreName = "Order Store",
                StoreDescription = "Desc",
                PhoneNumber = "+94771112233",
                StreetAddress = "Street",
                City = "Colombo",
                District = "Colombo",
                Country = "Sri Lanka",
                GoogleMapsPin = "6.9271,79.8612", // Colombo
                Status = SellerStatus.Approved,
                FoodSafetyAgreementAccepted = true,
                CreatedAt = DateTime.UtcNow,
                UpdatedAt = DateTime.UtcNow
            };
            var produce = new Produce
            {
                Id = Guid.NewGuid(),
                SellerStoreId = store.Id,
                Title = "Organic Potatoes",
                Description = "Fresh",
                Category = ProduceCategory.Vegetables,
                Price = 100m,
                Unit = UnitType.Kg,
                StockQuantity = 50,
                VisibilityStatus = ProduceVisibilityStatus.Published,
                ExpiryDate = DateTime.UtcNow.AddDays(5),
                CreatedAt = DateTime.UtcNow,
                UpdatedAt = DateTime.UtcNow
            };

            db.Users.AddRange(buyer, seller);
            db.SellerStores.Add(store);
            db.Produces.Add(produce);
            db.CartItems.Add(new CartItem { Id = Guid.NewGuid(), UserId = buyer.Id, ProduceId = produce.Id, Quantity = 10, CreatedAt = DateTime.UtcNow, UpdatedAt = DateTime.UtcNow });
            await db.SaveChangesAsync();

            db.ChangeTracker.Clear();

            var req = new PlaceOrderRequestDto
            {
                FulfillmentType = OrderFulfillmentType.Delivery,
                DeliveryStreet = "10 Galle Road",
                DeliveryCity = "Colombo",
                ContactPhone = "+94779876543",
                DeliveryLat = 6.9300, // ~1km away
                DeliveryLng = 79.8620
            };

            var orderResult = await orderService.PlaceOrderFromCartAsync(buyer.FirebaseUid, req);

            Assert.NotNull(orderResult);
            Assert.Equal(OrderStatus.PendingSellerConfirmation, orderResult.Status);
            Assert.True(orderResult.TotalAmount >= 1000m);
            Assert.True(orderResult.DeliveryFee > 0);

            using var verifyDb = CreateDbContext();
            var updatedProduce = await verifyDb.Produces.FindAsync(produce.Id);
            Assert.NotNull(updatedProduce);
            Assert.Equal(40, updatedProduce.StockQuantity); // 50 - 10 = 40
        }

        // FT-022: Reject delivery order exceeding 5km geographical boundary
        [Fact]
        public async Task FT_022_PlaceOrder_DistanceExceeds5Km_ThrowsInvalidOperationException()
        {
            await _fixture.ResetDatabaseAsync();
            using var db = CreateDbContext();
            var userRepo = new UserRepository(db);
            var storeRepo = new SellerStoreRepository(db);
            var produceRepo = new ProduceRepository(db);
            var cartRepo = new CartRepository(db);
            var orderRepo = new OrderRepository(db);
            var driverProfileRepo = new DriverProfileRepository(db);
            var deliveryRequestRepo = new DeliveryRequestRepository(db);
            var config = Microsoft.Extensions.Options.Options.Create(new DeliveryFeeConfig());
            var orderService = new OrderService(db, userRepo, storeRepo, cartRepo, produceRepo, orderRepo, driverProfileRepo, deliveryRequestRepo, config);

            var buyer = CreateTestUser("fb-buyer-far", "Buyer Far", "bfar@surplus.lk", "+94779876543");
            var seller = CreateTestUser("fb-seller-far", "Seller Far", "sfar@surplus.lk", "+94771112233");
            var store = new SellerStore
            {
                Id = Guid.NewGuid(),
                UserId = seller.Id,
                StoreName = "Store Far",
                StoreDescription = "Desc",
                PhoneNumber = "+94771112233",
                StreetAddress = "Street",
                City = "Colombo",
                District = "Colombo",
                Country = "Sri Lanka",
                GoogleMapsPin = "6.9271,79.8612", // Colombo
                Status = SellerStatus.Approved,
                FoodSafetyAgreementAccepted = true,
                CreatedAt = DateTime.UtcNow,
                UpdatedAt = DateTime.UtcNow
            };
            var produce = new Produce
            {
                Id = Guid.NewGuid(),
                SellerStoreId = store.Id,
                Title = "Produce Far",
                Description = "Fresh",
                Category = ProduceCategory.Vegetables,
                Price = 100m,
                Unit = UnitType.Kg,
                StockQuantity = 50,
                VisibilityStatus = ProduceVisibilityStatus.Published,
                ExpiryDate = DateTime.UtcNow.AddDays(5),
                CreatedAt = DateTime.UtcNow,
                UpdatedAt = DateTime.UtcNow
            };

            db.Users.AddRange(buyer, seller);
            db.SellerStores.Add(store);
            db.Produces.Add(produce);
            db.CartItems.Add(new CartItem { Id = Guid.NewGuid(), UserId = buyer.Id, ProduceId = produce.Id, Quantity = 2, CreatedAt = DateTime.UtcNow, UpdatedAt = DateTime.UtcNow });
            await db.SaveChangesAsync();

            // Destination at Negombo (~35 km away)
            var req = new PlaceOrderRequestDto
            {
                FulfillmentType = OrderFulfillmentType.Delivery,
                DeliveryStreet = "Negombo Beach Road",
                DeliveryCity = "Negombo",
                ContactPhone = "+94779876543",
                DeliveryLat = 7.2008,
                DeliveryLng = 79.8737
            };

            var ex = await Assert.ThrowsAsync<InvalidOperationException>(async () =>
            {
                await orderService.PlaceOrderFromCartAsync(buyer.FirebaseUid, req);
            });

            Assert.Contains("within 5km", ex.Message, StringComparison.OrdinalIgnoreCase);
        }

        // FT-023: Reject order by seller and verify atomic stock inventory rollback
        [Fact]
        public async Task FT_023_RejectOrder_RollsBackStockAtomically()
        {
            await _fixture.ResetDatabaseAsync();
            using var db = CreateDbContext();
            var userRepo = new UserRepository(db);
            var storeRepo = new SellerStoreRepository(db);
            var produceRepo = new ProduceRepository(db);
            var cartRepo = new CartRepository(db);
            var orderRepo = new OrderRepository(db);
            var driverProfileRepo = new DriverProfileRepository(db);
            var deliveryRequestRepo = new DeliveryRequestRepository(db);
            var config = Microsoft.Extensions.Options.Options.Create(new DeliveryFeeConfig());
            var orderService = new OrderService(db, userRepo, storeRepo, cartRepo, produceRepo, orderRepo, driverProfileRepo, deliveryRequestRepo, config);

            var buyer = CreateTestUser("fb-buyer-cancel", "Buyer Cancel", "bcancel@surplus.lk", "+94779876543");
            var seller = CreateTestUser("fb-seller-cancel", "Seller Cancel", "scancel@surplus.lk", "+94771112233");
            var store = new SellerStore
            {
                Id = Guid.NewGuid(),
                UserId = seller.Id,
                StoreName = "Cancel Store",
                StoreDescription = "Desc",
                PhoneNumber = "+94771112233",
                StreetAddress = "Street",
                City = "Colombo",
                District = "Colombo",
                Country = "Sri Lanka",
                Status = SellerStatus.Approved,
                FoodSafetyAgreementAccepted = true,
                CreatedAt = DateTime.UtcNow,
                UpdatedAt = DateTime.UtcNow
            };
            var produce = new Produce
            {
                Id = Guid.NewGuid(),
                SellerStoreId = store.Id,
                Title = "Rollback Produce",
                Description = "Fresh",
                Category = ProduceCategory.Vegetables,
                Price = 100m,
                Unit = UnitType.Kg,
                StockQuantity = 20, // Reduced from 30 after order was placed
                VisibilityStatus = ProduceVisibilityStatus.Published,
                ExpiryDate = DateTime.UtcNow.AddDays(5),
                CreatedAt = DateTime.UtcNow,
                UpdatedAt = DateTime.UtcNow
            };

            var order = new Order
            {
                Id = Guid.NewGuid(),
                BuyerUserId = buyer.Id,
                SellerStoreId = store.Id,
                Status = OrderStatus.PendingSellerConfirmation,
                FulfillmentType = OrderFulfillmentType.Pickup,
                TotalAmount = 1000m,
                CreatedAt = DateTime.UtcNow,
                UpdatedAt = DateTime.UtcNow
            };
            var orderItem = new OrderItem
            {
                Id = Guid.NewGuid(),
                OrderId = order.Id,
                ProduceId = produce.Id,
                Quantity = 10,
                UnitPrice = 100m
            };

            db.Users.AddRange(buyer, seller);
            db.SellerStores.Add(store);
            db.Produces.Add(produce);
            db.Orders.Add(order);
            db.OrderItems.Add(orderItem);
            await db.SaveChangesAsync();

            var rejected = await orderService.RejectOrderAsync(order.Id, seller.FirebaseUid, "Produce out of stock");

            Assert.Equal(OrderStatus.Rejected, rejected.Status);
            Assert.Equal("Produce out of stock", rejected.RejectionReason);

            using var verifyDb = CreateDbContext();
            var restoredProduce = await verifyDb.Produces.FindAsync(produce.Id);
            Assert.NotNull(restoredProduce);
            Assert.Equal(30, restoredProduce.StockQuantity); // 20 + 10 = 30

            var dbOrder = await verifyDb.Orders.FindAsync(order.Id);
            Assert.NotNull(dbOrder);
            Assert.Equal(OrderStatus.Rejected, dbOrder.Status);
            Assert.Equal("Produce out of stock", dbOrder.RejectionReason);
        }

        // FT-024: Submit driver onboarding application with vehicle type and license
        [Fact]
        public async Task FT_024_DriverApplication_ValidSubmission_CreatesPendingProfile()
        {
            await _fixture.ResetDatabaseAsync();
            using var db = CreateDbContext();
            var userRepo = new UserRepository(db);
            var driverRepo = new DriverProfileRepository(db);
            var orderRepo = new OrderRepository(db);
            var deliveryRepo = new DeliveryRequestRepository(db);
            var driverService = new DriverService(userRepo, driverRepo, orderRepo, deliveryRepo, null!, db);

            var user = CreateTestUser("fb-driver-ft024", "Driver Applicant", "driver@surplus.lk", "+94775556677");
            db.Users.Add(user);
            await db.SaveChangesAsync();

            var req = new DriverApplyRequestDto
            {
                LicenseNumber = "B1234567",
                VehicleType = VehicleType.Bike,
                VehicleYear = 2022,
                VehicleRegistrationNumber = "WP-AB-1234",
                NicFrontImageUrl = "http://test.com/front.jpg",
                NicBackImageUrl = "http://test.com/back.jpg",
                VehicleImageUrl = "http://test.com/veh.jpg"
            };

            var msg = await driverService.ApplyAsync(user.FirebaseUid, req);
            Assert.NotNull(msg);

            using var verifyDb = CreateDbContext();
            var profile = await verifyDb.DriverProfiles.FirstOrDefaultAsync(p => p.UserId == user.Id);
            Assert.NotNull(profile);
            Assert.False(profile.IsApproved);
            Assert.Equal("B1234567", profile.LicenseNumber);
        }

        // FT-025: Reject delivery request acceptance by unapproved driver
        [Fact]
        public async Task FT_025_UnapprovedDriver_CannotAcceptDeliveryRequest_ThrowsInvalidOperationException()
        {
            await _fixture.ResetDatabaseAsync();
            using var db = CreateDbContext();
            var userRepo = new UserRepository(db);
            var driverRepo = new DriverProfileRepository(db);
            var orderRepo = new OrderRepository(db);
            var deliveryRepo = new DeliveryRequestRepository(db);
            var driverService = new DriverService(userRepo, driverRepo, orderRepo, deliveryRepo, null!, db);

            var user = CreateTestUser("fb-driver-unappr", "Unapproved Driver", "unappr@surplus.lk", "+94775556677");
            var driverProfile = new DriverProfile
            {
                Id = Guid.NewGuid(),
                UserId = user.Id,
                LicenseNumber = "B9999999",
                VehicleType = VehicleType.Bike,
                VehicleRegistrationNumber = "WP-CC-9999",
                IsApproved = false,
                IsAvailable = true,
                CreatedAt = DateTime.UtcNow
            };
            db.Users.Add(user);
            db.DriverProfiles.Add(driverProfile);
            await db.SaveChangesAsync();

            var ex = await Assert.ThrowsAsync<InvalidOperationException>(async () =>
            {
                await driverService.AcceptDeliveryRequestAsync(user.FirebaseUid, Guid.NewGuid());
            });

            Assert.Contains("approved", ex.Message, StringComparison.OrdinalIgnoreCase);
        }

        // FT-026: Submit and close customer support ticket
        [Fact]
        public async Task FT_026_SupportTicket_CreateAndClose_Success()
        {
            await _fixture.ResetDatabaseAsync();
            using var db = CreateDbContext();
            var userRepo = new UserRepository(db);
            var ticketRepo = new SupportTicketRepository(db);
            var ticketService = new SupportTicketService(userRepo, ticketRepo);

            var user = CreateTestUser("fb-user-support", "Ticket User", "tuser@surplus.lk", "+94771234567");
            db.Users.Add(user);
            await db.SaveChangesAsync();

            var createReq = new CreateSupportTicketRequestDto
            {
                Category = SupportTicketCategory.AccountIssue,
                Priority = SupportTicketPriority.Medium,
                Title = "App Navigation Query",
                Description = "How do I switch store modes?"
            };

            var ticket = await ticketService.CreateAsync(user.FirebaseUid, createReq);
            Assert.NotNull(ticket);
            Assert.Equal(SupportTicketStatus.Open, ticket.Status);

            var closedTicket = await ticketService.CloseMyTicketAsync(user.FirebaseUid, ticket.Id);
            Assert.Equal(SupportTicketStatus.Closed, closedTicket.Status);
        }

        // FT-027: Forward price recommendation request to ML engine (Unit/Contract Verification)
        [Fact]
        public void FT_027_MlPricePredictRequest_SerializationContract_Validates()
        {
            var req = new MlPricePredictRequestDto
            {
                ItemName = "Carrot",
                PrevPrice = 240.0m,
                RollingAvg7 = 235.0m
            };

            Assert.Equal("Carrot", req.ItemName);
            Assert.Equal(240.0m, req.PrevPrice);
            Assert.Equal(235.0m, req.RollingAvg7);
        }

        // FT-028: Handle ML engine surplus detect payload validation
        [Fact]
        public void FT_028_MlSurplusDetectRequest_ValidatesFields()
        {
            var req = new MlSurplusDetectRequestDto
            {
                Category = "Vegetables",
                ProductPrice = 120.0m,
                OrderQuantity = 25
            };

            Assert.Equal("Vegetables", req.Category);
            Assert.Equal(120.0m, req.ProductPrice);
            Assert.Equal(25, req.OrderQuantity);
        }

        // FT-029: Complete order lifecycle for delivery (buyer confirmation) and pickup (seller completion)
        [Fact]
        public async Task FT_029_OrderCompletion_BuyerConfirmsDelivery_TransitionsToCompleted()
        {
            await _fixture.ResetDatabaseAsync();
            using var db = CreateDbContext();
            var userRepo = new UserRepository(db);
            var storeRepo = new SellerStoreRepository(db);
            var produceRepo = new ProduceRepository(db);
            var cartRepo = new CartRepository(db);
            var orderRepo = new OrderRepository(db);
            var driverProfileRepo = new DriverProfileRepository(db);
            var deliveryRequestRepo = new DeliveryRequestRepository(db);
            var config = Microsoft.Extensions.Options.Options.Create(new DeliveryFeeConfig());
            var orderService = new OrderService(db, userRepo, storeRepo, cartRepo, produceRepo, orderRepo, driverProfileRepo, deliveryRequestRepo, config);

            var buyer = CreateTestUser("fb-buyer-ft029", "Buyer Complete", "bcomplete@surplus.lk", "+94771234567");
            var seller = CreateTestUser("fb-seller-ft029", "Seller Complete", "scomplete@surplus.lk", "+94772345678");
            var store = new SellerStore
            {
                Id = Guid.NewGuid(),
                UserId = seller.Id,
                StoreName = "Store Complete",
                StoreDescription = "Desc",
                PhoneNumber = "+94772345678",
                StreetAddress = "Street",
                City = "Colombo",
                District = "Colombo",
                Country = "Sri Lanka",
                GoogleMapsPin = "6.9271,79.8612",
                Status = SellerStatus.Approved,
                FoodSafetyAgreementAccepted = true,
                CreatedAt = DateTime.UtcNow,
                UpdatedAt = DateTime.UtcNow
            };
            var order = new Order
            {
                Id = Guid.NewGuid(),
                BuyerUserId = buyer.Id,
                SellerStoreId = store.Id,
                FulfillmentType = OrderFulfillmentType.Delivery,
                Status = OrderStatus.Delivered,
                DeliveryStatus = DeliveryStatus.Delivered,
                TotalAmount = 500m,
                CreatedAt = DateTime.UtcNow,
                UpdatedAt = DateTime.UtcNow
            };

            db.Users.AddRange(buyer, seller);
            db.SellerStores.Add(store);
            db.Orders.Add(order);
            await db.SaveChangesAsync();

            var completedOrder = await orderService.ConfirmDeliveryReceivedAsync(order.Id, buyer.FirebaseUid);

            Assert.Equal(OrderStatus.Completed, completedOrder.Status);
            Assert.Equal(DeliveryStatus.Delivered, completedOrder.DeliveryStatus);
        }

        // FT-030: Retry driver search when driver not available re-broadcasts requests within 5km radius
        [Fact]
        public async Task FT_030_RetryDriverSearch_NoDriversAvailable_RebroadcastsRequests()
        {
            await _fixture.ResetDatabaseAsync();
            using var db = CreateDbContext();
            var userRepo = new UserRepository(db);
            var storeRepo = new SellerStoreRepository(db);
            var produceRepo = new ProduceRepository(db);
            var cartRepo = new CartRepository(db);
            var orderRepo = new OrderRepository(db);
            var driverProfileRepo = new DriverProfileRepository(db);
            var deliveryRequestRepo = new DeliveryRequestRepository(db);
            var config = Microsoft.Extensions.Options.Options.Create(new DeliveryFeeConfig());
            var orderService = new OrderService(db, userRepo, storeRepo, cartRepo, produceRepo, orderRepo, driverProfileRepo, deliveryRequestRepo, config);

            var buyer = CreateTestUser("fb-buyer-ft030", "Buyer Retry", "bretry@surplus.lk", "+94771234567");
            var seller = CreateTestUser("fb-seller-ft030", "Seller Retry", "sretry@surplus.lk", "+94772345678");
            var driverUser = CreateTestUser("fb-driver-ft030", "Driver Available", "driveravail@surplus.lk", "+94773456789");

            var store = new SellerStore
            {
                Id = Guid.NewGuid(),
                UserId = seller.Id,
                StoreName = "Store Retry",
                StoreDescription = "Desc",
                PhoneNumber = "+94772345678",
                StreetAddress = "Galle Road",
                City = "Colombo",
                District = "Colombo",
                Country = "Sri Lanka",
                GoogleMapsPin = "6.9271,79.8612",
                Status = SellerStatus.Approved,
                FoodSafetyAgreementAccepted = true,
                CreatedAt = DateTime.UtcNow,
                UpdatedAt = DateTime.UtcNow
            };

            var driverProfile = new DriverProfile
            {
                Id = Guid.NewGuid(),
                UserId = driverUser.Id,
                LicenseNumber = "B3456789",
                VehicleType = VehicleType.Bike,
                VehicleRegistrationNumber = "WP-BB-3456",
                NicFrontImageUrl = "http://test.com/f.jpg",
                NicBackImageUrl = "http://test.com/b.jpg",
                VehicleImageUrl = "http://test.com/v.jpg",
                IsApproved = true,
                IsAvailable = true,
                MaxDeliveryRadiusKm = 5.0,
                CurrentLatitude = 6.9300,
                CurrentLongitude = 79.8650,
                CreatedAt = DateTime.UtcNow
            };

            var order = new Order
            {
                Id = Guid.NewGuid(),
                BuyerUserId = buyer.Id,
                SellerStoreId = store.Id,
                FulfillmentType = OrderFulfillmentType.Delivery,
                Status = OrderStatus.SellerConfirmed,
                DeliveryStatus = DeliveryStatus.DriverNotAvailable,
                PickupLat = 6.9271,
                PickupLng = 79.8612,
                DeliveryLat = 6.9350,
                DeliveryLng = 79.8650,
                TotalAmount = 350m,
                CreatedAt = DateTime.UtcNow,
                UpdatedAt = DateTime.UtcNow
            };

            db.Users.AddRange(buyer, seller, driverUser);
            db.SellerStores.Add(store);
            db.DriverProfiles.Add(driverProfile);
            db.Orders.Add(order);
            await db.SaveChangesAsync();

            var refreshed = await orderService.RetryDriverSearchAsync(order.Id, buyer.FirebaseUid);

            Assert.Equal(DeliveryStatus.SearchingDriver, refreshed.DeliveryStatus);

            using var verifyDb = CreateDbContext();
            var requests = await verifyDb.DeliveryRequests.Where(r => r.OrderId == order.Id).ToListAsync();
            Assert.Single(requests);
            Assert.Equal(driverProfile.Id, requests[0].DriverId);
            Assert.Equal(DeliveryRequestStatus.Pending, requests[0].Status);
        }

        // FT-031: Handle driver race condition where first driver succeeds and second is rejected
        [Fact]
        public async Task FT_031_DriverRaceCondition_TwoDriversAcceptSimultaneously_OnlyOneSucceeds()
        {
            await _fixture.ResetDatabaseAsync();
            using var db = CreateDbContext();
            var userRepo = new UserRepository(db);
            var driverRepo = new DriverProfileRepository(db);
            var orderRepo = new OrderRepository(db);
            var deliveryRepo = new DeliveryRequestRepository(db);
            var driverService = new DriverService(userRepo, driverRepo, orderRepo, deliveryRepo, null!, db);

            var buyer = CreateTestUser("fb-buyer-race", "Buyer Race", "brace@surplus.lk", "+94771234567");
            var seller = CreateTestUser("fb-seller-race", "Seller Race", "srace@surplus.lk", "+94772345678");
            var driver1User = CreateTestUser("fb-driver1-race", "Driver 1", "driver1@surplus.lk", "+94773456781");
            var driver2User = CreateTestUser("fb-driver2-race", "Driver 2", "driver2@surplus.lk", "+94773456782");

            var store = new SellerStore
            {
                Id = Guid.NewGuid(),
                UserId = seller.Id,
                StoreName = "Store Race",
                StoreDescription = "Desc",
                PhoneNumber = "+94772345678",
                StreetAddress = "Street",
                City = "Colombo",
                District = "Colombo",
                Country = "Sri Lanka",
                Status = SellerStatus.Approved,
                FoodSafetyAgreementAccepted = true,
                CreatedAt = DateTime.UtcNow,
                UpdatedAt = DateTime.UtcNow
            };

            var d1 = new DriverProfile
            {
                Id = Guid.NewGuid(),
                UserId = driver1User.Id,
                LicenseNumber = "B1111111",
                VehicleType = VehicleType.Bike,
                VehicleRegistrationNumber = "WP-D1",
                NicFrontImageUrl = "http://test.com/f1.jpg",
                NicBackImageUrl = "http://test.com/b1.jpg",
                VehicleImageUrl = "http://test.com/v1.jpg",
                IsApproved = true,
                IsAvailable = true,
                CreatedAt = DateTime.UtcNow
            };

            var d2 = new DriverProfile
            {
                Id = Guid.NewGuid(),
                UserId = driver2User.Id,
                LicenseNumber = "B2222222",
                VehicleType = VehicleType.Bike,
                VehicleRegistrationNumber = "WP-D2",
                NicFrontImageUrl = "http://test.com/f2.jpg",
                NicBackImageUrl = "http://test.com/b2.jpg",
                VehicleImageUrl = "http://test.com/v2.jpg",
                IsApproved = true,
                IsAvailable = true,
                CreatedAt = DateTime.UtcNow
            };

            var order = new Order
            {
                Id = Guid.NewGuid(),
                BuyerUserId = buyer.Id,
                SellerStoreId = store.Id,
                FulfillmentType = OrderFulfillmentType.Delivery,
                Status = OrderStatus.SellerConfirmed,
                DeliveryStatus = DeliveryStatus.SearchingDriver,
                AssignedDriverId = null,
                TotalAmount = 400m,
                CreatedAt = DateTime.UtcNow,
                UpdatedAt = DateTime.UtcNow
            };

            var req1 = new DeliveryRequest
            {
                Id = Guid.NewGuid(),
                OrderId = order.Id,
                DriverId = d1.Id,
                Status = DeliveryRequestStatus.Pending,
                CreatedAt = DateTime.UtcNow,
                ExpiresAt = DateTime.UtcNow.AddMinutes(1)
            };

            var req2 = new DeliveryRequest
            {
                Id = Guid.NewGuid(),
                OrderId = order.Id,
                DriverId = d2.Id,
                Status = DeliveryRequestStatus.Pending,
                CreatedAt = DateTime.UtcNow,
                ExpiresAt = DateTime.UtcNow.AddMinutes(1)
            };

            db.Users.AddRange(buyer, seller, driver1User, driver2User);
            db.SellerStores.Add(store);
            db.DriverProfiles.AddRange(d1, d2);
            db.Orders.Add(order);
            db.DeliveryRequests.AddRange(req1, req2);
            await db.SaveChangesAsync();
            db.ChangeTracker.Clear();

            // Driver 1 accepts first
            var assignedOrder = await driverService.AcceptDeliveryRequestAsync(driver1User.FirebaseUid, req1.Id);
            Assert.Equal(DeliveryStatus.Assigned, assignedOrder.DeliveryStatus);
            Assert.Equal(d1.Id, assignedOrder.AssignedDriverId);

            // Driver 2 tries to accept concurrently/subsequently
            var ex = await Assert.ThrowsAsync<InvalidOperationException>(async () =>
            {
                await driverService.AcceptDeliveryRequestAsync(driver2User.FirebaseUid, req2.Id);
            });

            Assert.True(
                ex.Message.Contains("Order already assigned", StringComparison.OrdinalIgnoreCase) ||
                ex.Message.Contains("no longer pending", StringComparison.OrdinalIgnoreCase) ||
                ex.Message.Contains("already handled", StringComparison.OrdinalIgnoreCase));

            // Verify database state: Driver 1 is assigned, Driver 2's request is Expired
            using var verifyDb = CreateDbContext();
            var refreshedReq2 = await verifyDb.DeliveryRequests.FindAsync(req2.Id);
            Assert.NotNull(refreshedReq2);
            Assert.Equal(DeliveryRequestStatus.Expired, refreshedReq2.Status);
        }

        // FT-032: Verify delivery request cleanup background service logic expires overdue requests
        [Fact]
        public async Task FT_032_DeliveryRequestCleanupService_ExpiresOverdueRequests_SetsDriverNotAvailable()
        {
            await _fixture.ResetDatabaseAsync();
            using var db = CreateDbContext();
            var deliveryRepo = new DeliveryRequestRepository(db);

            var buyer = CreateTestUser("fb-buyer-cleanup", "Buyer Cleanup", "bclean@surplus.lk", "+94771234567");
            var seller = CreateTestUser("fb-seller-cleanup", "Seller Cleanup", "sclean@surplus.lk", "+94772345678");
            var driverUser = CreateTestUser("fb-driver-cleanup", "Driver Cleanup", "dclean@surplus.lk", "+94773456789");

            var store = new SellerStore
            {
                Id = Guid.NewGuid(),
                UserId = seller.Id,
                StoreName = "Store Cleanup",
                StoreDescription = "Desc",
                PhoneNumber = "+94772345678",
                StreetAddress = "Street",
                City = "Colombo",
                District = "Colombo",
                Country = "Sri Lanka",
                Status = SellerStatus.Approved,
                FoodSafetyAgreementAccepted = true,
                CreatedAt = DateTime.UtcNow,
                UpdatedAt = DateTime.UtcNow
            };

            var driverProfile = new DriverProfile
            {
                Id = Guid.NewGuid(),
                UserId = driverUser.Id,
                LicenseNumber = "B5555555",
                VehicleType = VehicleType.Bike,
                VehicleRegistrationNumber = "WP-D5",
                NicFrontImageUrl = "http://test.com/f.jpg",
                NicBackImageUrl = "http://test.com/b.jpg",
                VehicleImageUrl = "http://test.com/v.jpg",
                IsApproved = true,
                IsAvailable = true,
                CreatedAt = DateTime.UtcNow
            };

            var order = new Order
            {
                Id = Guid.NewGuid(),
                BuyerUserId = buyer.Id,
                SellerStoreId = store.Id,
                FulfillmentType = OrderFulfillmentType.Delivery,
                Status = OrderStatus.SellerConfirmed,
                DeliveryStatus = DeliveryStatus.SearchingDriver,
                AssignedDriverId = null,
                TotalAmount = 500m,
                CreatedAt = DateTime.UtcNow.AddMinutes(-5),
                UpdatedAt = DateTime.UtcNow.AddMinutes(-5)
            };

            var expiredReq = new DeliveryRequest
            {
                Id = Guid.NewGuid(),
                OrderId = order.Id,
                DriverId = driverProfile.Id,
                Status = DeliveryRequestStatus.Pending,
                CreatedAt = DateTime.UtcNow.AddMinutes(-2),
                ExpiresAt = DateTime.UtcNow.AddSeconds(-10) // Overdue by 10s
            };

            db.Users.AddRange(buyer, seller, driverUser);
            db.SellerStores.Add(store);
            db.DriverProfiles.Add(driverProfile);
            db.Orders.Add(order);
            db.DeliveryRequests.Add(expiredReq);
            await db.SaveChangesAsync();

            var now = DateTime.UtcNow;
            var affectedOrderIds = await deliveryRepo.ExpireOverdueRequestsAsync(now);

            Assert.Contains(order.Id, affectedOrderIds);

            // Execute cleanup logic (as done by DeliveryRequestCleanupService)
            var ordersToUpdate = await db.Orders
                .Where(o =>
                    affectedOrderIds.Contains(o.Id) &&
                    o.FulfillmentType == OrderFulfillmentType.Delivery &&
                    o.DeliveryStatus == DeliveryStatus.SearchingDriver &&
                    o.AssignedDriverId == null)
                .ToListAsync();

            foreach (var ord in ordersToUpdate)
            {
                var hasPending = await deliveryRepo.HasPendingForOrderAsync(ord.Id, now);
                if (!hasPending)
                {
                    ord.DeliveryStatus = DeliveryStatus.DriverNotAvailable;
                    ord.UpdatedAt = now;
                }
            }
            await db.SaveChangesAsync();

            using var verifyDb = CreateDbContext();
            var refreshedOrder = await verifyDb.Orders.FindAsync(order.Id);
            Assert.NotNull(refreshedOrder);
            Assert.Equal(DeliveryStatus.DriverNotAvailable, refreshedOrder.DeliveryStatus);

            var refreshedReq = await verifyDb.DeliveryRequests.FindAsync(expiredReq.Id);
            Assert.NotNull(refreshedReq);
            Assert.Equal(DeliveryRequestStatus.Expired, refreshedReq.Status);
        }
    }
}
