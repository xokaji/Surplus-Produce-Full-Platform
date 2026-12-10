-- ============================================================================
-- Surplify Live Demo Seed & Reset Script (KDU Ratmalana Campus Corridor)
-- Target Demo Window: 2026-12-12 09:00 - 10:00 AM (+05:30)
-- Coordinates centered around KDU Ratmalana (6.8190 N, 79.8920 E)
-- ============================================================================

BEGIN;

-- 1. Clear transactional & test tables cleanly (preserving admin@admin.com)
DELETE FROM "WalletTransactions";
DELETE FROM "PayoutRequests";
DELETE FROM "OnlineRefundRequests";
DELETE FROM "DeliveryRequests";
DELETE FROM "OrderItems";
DELETE FROM "Reviews";
DELETE FROM "CartItems";
DELETE FROM "SupportTickets";
DELETE FROM "Orders";
DELETE FROM "Produces";
DELETE FROM "WalletAccounts";
DELETE FROM "DriverProfiles";
DELETE FROM "SellerStores";
DELETE FROM "ShopBanners";
DELETE FROM "Users" WHERE "Email" <> 'admin@admin.com';

-- 2. Insert Clean Demo Users (linked to live Firebase Auth UIDs)
INSERT INTO "Users"
("Id", "FirebaseUid", "Name", "Email", "Phone", "AddressLine1", "City", "Country", "PostalCode", "ProfileCompleted", "IsSuspended", "LastActiveMode", "CreatedAt", "ProfileImageUrl")
VALUES
(
    '10000000-0000-0000-0000-000000000001',
    'Si2WQ5joW3gn1jUzF1uSEnMMiA43',
    'Kamal Perera',
    'kamal.seller@surplify.lk',
    '0771234501',
    '42 Kandawala Road, Ratmalana',
    'Ratmalana',
    'Sri Lanka',
    '10390',
    true, false, 1,
    '2026-11-10 08:30:00+05:30',
    'https://api.surplify.dpdns.org/uploads/buyer/profile/RjXnB353szPe6HFWXbkjMyrY2lx1/1796535211666-268b4755e8e34f33b6ded2510eebe3c5.webp'
),
(
    '10000000-0000-0000-0000-000000000002',
    'sY2uDMVwLVUiizuSGkIDn03bRag2',
    'Nadeeka Fernando',
    'nadeeka.buyer@surplify.lk',
    '0771234502',
    '18 Borupana Road, Ratmalana',
    'Ratmalana',
    'Sri Lanka',
    '10390',
    true, false, 0,
    '2026-11-12 09:15:00+05:30',
    'https://api.surplify.dpdns.org/uploads/buyer/profile/J9q9KVvQB1TjuP1u1yNljBLnMNf1/1796534911819-76e58232c94144799151196ce56aeaf5.webp'
),
(
    '10000000-0000-0000-0000-000000000003',
    'QjbKMQDxItXWjkogWwaaq7Pu7qj1',
    'Sunil Shantha',
    'sunil.driver@surplify.lk',
    '0771234503',
    '12 Galle Road, Ratmalana Junction',
    'Ratmalana',
    'Sri Lanka',
    '10390',
    true, false, 2,
    '2026-11-11 10:00:00+05:30',
    'https://api.surplify.dpdns.org/uploads/buyer/profile/Tp3gzQSCsIaHez514D1lV0WXGwL2/1796535935705-dcbb1fce95e144c5aa508cb51005e17f.webp'
),
(
    '10000000-0000-0000-0000-000000000004',
    '1lUWxwP3hWhySAOSBRbKVGuY4hg2',
    'Malini Jayawardena',
    'malini.farm@surplify.lk',
    '0771234504',
    '65 Attidiya Road, Ratmalana',
    'Ratmalana',
    'Sri Lanka',
    '10390',
    true, false, 1,
    '2026-11-14 07:45:00+05:30',
    'https://api.surplify.dpdns.org/uploads/buyer/profile/S0lwb131rNfMWOVeQ3OZMYXFgMa2/1793887477712-6d0996cdc0914017ac3299ff288ed3d0.webp'
),
(
    '10000000-0000-0000-0000-000000000005',
    'dDCkICM8ZgUwP7CRs8iY8tSBahZ2',
    'Ruwan Silva',
    'ruwan.fresh@surplify.lk',
    '0771234505',
    '14 Hotel Road, Mount Lavinia',
    'Mount Lavinia',
    'Sri Lanka',
    '10370',
    true, false, 1,
    '2026-11-15 11:20:00+05:30',
    NULL
),
(
    '10000000-0000-0000-0000-000000000006',
    'e7s2PTprmgWfMGO7sViOauoCqNN2',
    'Dilshan Bandara',
    'dilshan.pending@surplify.lk',
    '0771234506',
    '25 Borupana Lane, Ratmalana',
    'Ratmalana',
    'Sri Lanka',
    '10390',
    true, false, 1,
    '2026-12-09 16:40:00+05:30',
    NULL
),
(
    '10000000-0000-0000-0000-000000000007',
    'HH0VuY2jWZREgbuCOH6Rf28g9NJ2',
    'Surplify Operations Admin',
    'admin@surplify.lk',
    '0771234500',
    'KDU Faculty of Computing, Ratmalana',
    'Ratmalana',
    'Sri Lanka',
    '10390',
    true, false, 0,
    '2026-11-01 08:00:00+05:30',
    NULL
);

-- 3. Insert Demo Seller Stores (3 Approved near KDU Ratmalana + 1 Pending for Live Admin KYC)
INSERT INTO "SellerStores"
("Id", "UserId", "StoreName", "StoreLogoUrl", "StoreDescription", "StoreBannerImageUrl", "OwnerFullName", "PhoneNumber", "Email", "StreetAddress", "City", "District", "Country", "GoogleMapsPin", "BusinessType", "NicNumber", "BusinessRegistration", "FoodSafetyAgreementAccepted", "Status", "CreatedAt", "UpdatedAt", "RejectionReason")
VALUES
(
    '20000000-0000-0000-0000-000000000001',
    '10000000-0000-0000-0000-000000000001',
    'Kamal''s Organic Garden',
    'https://images.pexels.com/photos/1300972/pexels-photo-1300972.jpeg?auto=compress&cs=tinysrgb&w=1000',
    'Pesticide-free urban greenhouse and home garden on Kandawala Road, Ratmalana. Fresh daily harvests of tomatoes, leafy greens, and tropical fruits.',
    'https://images.pexels.com/photos/1300972/pexels-photo-1300972.jpeg?auto=compress&cs=tinysrgb&w=1000',
    'Kamal Perera',
    '0771234501',
    'kamal.seller@surplify.lk',
    '42 Kandawala Road',
    'Ratmalana',
    'Colombo',
    'Sri Lanka',
    '6.8214,79.8886',
    'HomeFarmer',
    '198814203412',
    'KDU-HF-001',
    true,
    'Approved',
    '2026-11-10 09:00:00+05:30',
    '2026-12-10 09:00:00+05:30',
    NULL
),
(
    '20000000-0000-0000-0000-000000000002',
    '10000000-0000-0000-0000-000000000004',
    'Malini''s Home Harvest',
    'https://images.pexels.com/photos/1458694/pexels-photo-1458694.jpeg?auto=compress&cs=tinysrgb&w=1000',
    'Family-run backyard orchard and vegetable plot along Attidiya Road. Seasonal surplus mangoes, brinjals, limes, and up-country carrots.',
    'https://images.pexels.com/photos/1458694/pexels-photo-1458694.jpeg?auto=compress&cs=tinysrgb&w=1000',
    'Malini Jayawardena',
    '0771234504',
    'malini.farm@surplify.lk',
    '65 Attidiya Road',
    'Ratmalana',
    'Colombo',
    'Sri Lanka',
    '6.8248,79.8842',
    'HomeFarmer',
    '198562104821',
    'KDU-HF-002',
    true,
    'Approved',
    '2026-11-14 08:30:00+05:30',
    '2026-12-10 09:00:00+05:30',
    NULL
),
(
    '20000000-0000-0000-0000-000000000003',
    '10000000-0000-0000-0000-000000000005',
    'Mount Lavinia Backyard Greens',
    'https://images.pexels.com/photos/2255935/pexels-photo-2255935.jpeg?auto=compress&cs=tinysrgb&w=1000',
    'Community micro-farm near Hotel Road, Mount Lavinia offering fresh leafy greens, sweet pineapples, and organic pumpkins at rescue prices.',
    'https://images.pexels.com/photos/2255935/pexels-photo-2255935.jpeg?auto=compress&cs=tinysrgb&w=1000',
    'Ruwan Silva',
    '0771234505',
    'ruwan.fresh@surplify.lk',
    '14 Hotel Road',
    'Mount Lavinia',
    'Colombo',
    'Sri Lanka',
    '6.8312,79.8695',
    'HomeFarmer',
    '199125408819',
    'KDU-HF-003',
    true,
    'Approved',
    '2026-11-15 12:00:00+05:30',
    '2026-12-10 09:00:00+05:30',
    NULL
),
(
    '20000000-0000-0000-0000-000000000004',
    '10000000-0000-0000-0000-000000000006',
    'Borupana Fresh Garden',
    'https://images.pexels.com/photos/1300972/pexels-photo-1300972.jpeg?auto=compress&cs=tinysrgb&w=1000',
    'Newly registered home garden along Borupana Road specializing in organic chillies, okra, and king coconuts. Awaiting admin verification.',
    'https://images.pexels.com/photos/1458694/pexels-photo-1458694.jpeg?auto=compress&cs=tinysrgb&w=1000',
    'Dilshan Bandara',
    '0771234506',
    'dilshan.pending@surplify.lk',
    '25 Borupana Lane',
    'Ratmalana',
    'Colombo',
    'Sri Lanka',
    '6.8162,79.8950',
    'HomeFarmer',
    '199508301924',
    'KDU-HF-004',
    true,
    'Pending',
    '2026-12-10 18:15:00+05:30',
    '2026-12-10 18:15:00+05:30',
    NULL
);

-- 4. Insert Demo Driver Profiles (1 Approved & Online at KDU Ratmalana + 1 Pending for Live Admin KYC)
INSERT INTO "DriverProfiles"
("Id", "UserId", "VehicleType", "LicenseNumber", "VehicleRegistrationNumber", "IsApproved", "IsAvailable", "CurrentLatitude", "CurrentLongitude", "MaxDeliveryRadiusKm", "Rating", "CompletedDeliveriesCount", "CreatedAt", "VehicleImageUrl", "NicBackImageUrl", "NicFrontImageUrl", "VehicleYear", "RejectionReason", "Status", "UpdatedAt")
VALUES
(
    '30000000-0000-0000-0000-000000000001',
    '10000000-0000-0000-0000-000000000003',
    'Bike',
    'B2849102',
    'WP-BCK-4589',
    true,
    true,
    6.8195,
    79.8915,
    5.0,
    4.9,
    14,
    '2026-11-11 10:30:00+05:30',
    'https://api.surplify.dpdns.org/uploads/driver/vehicle/Tp3gzQSCsIaHez514D1lV0WXGwL2/1796535999016-bc67b5daf00b46a48dbd3fe89fde4617.webp',
    'https://api.surplify.dpdns.org/uploads/driver/nic_back/Tp3gzQSCsIaHez514D1lV0WXGwL2/1796536012931-83a14770bb0b409ca1444d9bf7ea6187.webp',
    'https://api.surplify.dpdns.org/uploads/driver/nic_front/Tp3gzQSCsIaHez514D1lV0WXGwL2/1796536006398-833af519e95c4fbea96d893ed1b0cae6.webp',
    2023,
    NULL,
    'Approved',
    '2026-12-10 21:00:00+05:30'
),
(
    '30000000-0000-0000-0000-000000000002',
    '10000000-0000-0000-0000-000000000006',
    'Bike',
    'B3190442',
    'WP-BGA-7721',
    false,
    false,
    6.8165,
    79.8948,
    4.0,
    0.0,
    0,
    '2026-12-10 18:20:00+05:30',
    'https://api.surplify.dpdns.org/uploads/driver/vehicle/Tp3gzQSCsIaHez514D1lV0WXGwL2/1796535999016-bc67b5daf00b46a48dbd3fe89fde4617.webp',
    'https://api.surplify.dpdns.org/uploads/driver/nic_back/Tp3gzQSCsIaHez514D1lV0WXGwL2/1796536012931-83a14770bb0b409ca1444d9bf7ea6187.webp',
    'https://api.surplify.dpdns.org/uploads/driver/nic_front/Tp3gzQSCsIaHez514D1lV0WXGwL2/1796536006398-833af519e95c4fbea96d893ed1b0cae6.webp',
    2022,
    NULL,
    'Pending',
    '2026-12-10 18:20:00+05:30'
);

-- 5. Insert Fresh Surplus Produce (Date-calibrated for 2026-12-12 09:00 AM Demo)
--    Includes Rescue Deals (expiring Dec 13-14), Fresh Picks (Dec 15-17),
--    and 1 Expired Gotukola item in Kamal's Garbage Tab (expired Dec 10).
INSERT INTO "Produces"
("Id", "SellerStoreId", "Title", "Description", "Category", "SubType", "Price", "Unit", "StockQuantity", "ExpiryDate", "HarvestDate", "IsOrganic", "MainImageUrl", "GalleryImageUrls", "VisibilityStatus", "AverageRating", "ReviewCount", "CreatedAt", "UpdatedAt", "IsDeleted")
VALUES
-- Kamal's Organic Garden (0.5 km from KDU)
(
    '40000000-0000-0000-0000-000000000001',
    '20000000-0000-0000-0000-000000000001',
    'Organic Greenhouse Tomatoes',
    'Freshly picked Thilina cultivar greenhouse tomatoes from Kandawala Road. Surplus home-garden harvest priced below Peliyagoda wholesale benchmark for fast rescue.',
    'Vegetables', 'Tomato', 260.00, 'Kg', 12,
    '2026-12-14 18:00:00+05:30', '2026-12-11 06:30:00+05:30', true,
    'https://images.pexels.com/photos/533280/pexels-photo-533280.jpeg?auto=compress&cs=tinysrgb&w=800',
    ARRAY['https://images.pexels.com/photos/533280/pexels-photo-533280.jpeg?auto=compress&cs=tinysrgb&w=800'],
    'Published', 4.90, 2,
    '2026-12-10 08:00:00+05:30', '2026-12-10 08:00:00+05:30', false
),
(
    '40000000-0000-0000-0000-000000000002',
    '20000000-0000-0000-0000-000000000001',
    'Fresh Green Butter Beans',
    'Crisp chemical-free butter beans harvested early morning. High perishability rescue deal—best cooked within 24–48 hours.',
    'Vegetables', 'Beans', 285.00, 'Kg', 8,
    '2026-12-13 18:00:00+05:30', '2026-12-11 06:00:00+05:30', true,
    'https://images.pexels.com/photos/3004798/pexels-photo-3004798.jpeg?auto=compress&cs=tinysrgb&w=800',
    ARRAY['https://images.pexels.com/photos/3004798/pexels-photo-3004798.jpeg?auto=compress&cs=tinysrgb&w=800'],
    'Published', 4.80, 1,
    '2026-12-10 08:15:00+05:30', '2026-12-10 08:15:00+05:30', false
),
(
    '40000000-0000-0000-0000-000000000003',
    '20000000-0000-0000-0000-000000000001',
    'Ripe Ambul Bananas',
    'Naturally ripened sweet home-garden Ambul banana bunches with zero carbide ripening. Great for daily nutrition.',
    'Fruits', 'Tropical', 165.00, 'Kg', 15,
    '2026-12-15 18:00:00+05:30', '2026-12-10 07:30:00+05:30', true,
    'https://images.pexels.com/photos/2872755/pexels-photo-2872755.jpeg?auto=compress&cs=tinysrgb&w=800',
    ARRAY['https://images.pexels.com/photos/2872755/pexels-photo-2872755.jpeg?auto=compress&cs=tinysrgb&w=800'],
    'Published', 5.00, 1,
    '2026-12-10 08:30:00+05:30', '2026-12-10 08:30:00+05:30', false
),
(
    '40000000-0000-0000-0000-000000000004',
    '20000000-0000-0000-0000-000000000001',
    'Homegrown Red Lady Papaya',
    'Sweet red-flesh papayas ripened on the tree in Ratmalana. Rescue pricing to clear surplus before peak ripeness.',
    'Fruits', 'Tropical', 190.00, 'Kg', 9,
    '2026-12-14 15:00:00+05:30', '2026-12-10 08:00:00+05:30', true,
    'https://images.pexels.com/photos/5945755/pexels-photo-5945755.jpeg?auto=compress&cs=tinysrgb&w=800',
    ARRAY['https://images.pexels.com/photos/5945755/pexels-photo-5945755.jpeg?auto=compress&cs=tinysrgb&w=800'],
    'Published', 4.70, 1,
    '2026-12-10 09:00:00+05:30', '2026-12-10 09:00:00+05:30', false
),
-- EXPIRED item in Kamal's Garbage / Waste Cleanup Tab!
(
    '40000000-0000-0000-0000-000000000005',
    '20000000-0000-0000-0000-000000000001',
    'Organic Gotukola Bundles',
    'Harvested 4 days ago from home garden bed. Reached terminal leafy freshness window—ready for Seller Garbage Tab relist or compost cleanup.',
    'Vegetables', 'Leafy', 140.00, 'Kg', 3,
    '2026-12-10 12:00:00+05:30', '2026-12-06 07:00:00+05:30', true,
    'https://images.pexels.com/photos/2325843/pexels-photo-2325843.jpeg?auto=compress&cs=tinysrgb&w=800',
    ARRAY['https://images.pexels.com/photos/2325843/pexels-photo-2325843.jpeg?auto=compress&cs=tinysrgb&w=800'],
    'Published', 0.00, 0,
    '2026-12-06 08:00:00+05:30', '2026-12-06 08:00:00+05:30', false
),

-- Malini's Home Harvest (0.9 km from KDU)
(
    '40000000-0000-0000-0000-000000000006',
    '20000000-0000-0000-0000-000000000002',
    'Fresh Organic Carrots',
    'Crunchy bright orange carrots with fresh tops. Surplus kitchen-garden stock available for pickup or doorstep delivery in Ratmalana.',
    'Vegetables', 'Root', 310.00, 'Kg', 9,
    '2026-12-15 18:00:00+05:30', '2026-12-10 07:00:00+05:30', true,
    'https://images.pexels.com/photos/143133/pexels-photo-143133.jpeg?auto=compress&cs=tinysrgb&w=800',
    ARRAY['https://images.pexels.com/photos/143133/pexels-photo-143133.jpeg?auto=compress&cs=tinysrgb&w=800'],
    'Published', 4.80, 1,
    '2026-12-10 09:30:00+05:30', '2026-12-10 09:30:00+05:30', false
),
(
    '40000000-0000-0000-0000-000000000007',
    '20000000-0000-0000-0000-000000000002',
    'Garden Brinjals (Wambatu)',
    'Tender purple brinjals picked this morning along Attidiya Road. Ideal for brinjal moju or curry—rescue discounted for same-day use.',
    'Vegetables', 'Gourd', 235.00, 'Kg', 7,
    '2026-12-13 20:00:00+05:30', '2026-12-10 06:45:00+05:30', true,
    'https://images.pexels.com/photos/321551/pexels-photo-321551.jpeg?auto=compress&cs=tinysrgb&w=800',
    ARRAY['https://images.pexels.com/photos/321551/pexels-photo-321551.jpeg?auto=compress&cs=tinysrgb&w=800'],
    'Published', 4.60, 1,
    '2026-12-10 09:45:00+05:30', '2026-12-10 09:45:00+05:30', false
),
(
    '40000000-0000-0000-0000-000000000008',
    '20000000-0000-0000-0000-000000000002',
    'Sweet Karthakolomban Mangoes',
    'Fragrant backyard mangoes harvested at peak sweetness. Limited seasonal surplus rescue batch!',
    'Fruits', 'Tropical', 320.00, 'Kg', 11,
    '2026-12-14 18:00:00+05:30', '2026-12-10 07:15:00+05:30', true,
    'https://images.pexels.com/photos/2294471/pexels-photo-2294471.jpeg?auto=compress&cs=tinysrgb&w=800',
    ARRAY['https://images.pexels.com/photos/2294471/pexels-photo-2294471.jpeg?auto=compress&cs=tinysrgb&w=800'],
    'Published', 5.00, 1,
    '2026-12-10 10:00:00+05:30', '2026-12-10 10:00:00+05:30', false
),
(
    '40000000-0000-0000-0000-000000000009',
    '20000000-0000-0000-0000-000000000002',
    'Fresh Village Limes',
    'Juicy aromatic local limes from home trees in Attidiya. Chemical-free and long-keeping.',
    'Fruits', 'Citrus', 275.00, 'Kg', 6,
    '2026-12-17 18:00:00+05:30', '2026-12-10 07:30:00+05:30', true,
    'https://images.pexels.com/photos/2363347/pexels-photo-2363347.jpeg?auto=compress&cs=tinysrgb&w=800',
    ARRAY['https://images.pexels.com/photos/2363347/pexels-photo-2363347.jpeg?auto=compress&cs=tinysrgb&w=800'],
    'Published', 0.00, 0,
    '2026-12-10 10:15:00+05:30', '2026-12-10 10:15:00+05:30', false
),

-- Mount Lavinia Backyard Greens (2.8 km from KDU — visible at 3-5 km radius)
(
    '40000000-0000-0000-0000-000000000010',
    '20000000-0000-0000-0000-000000000003',
    'Sweet Mauritius Pineapple',
    'Sun-ripened golden pineapples grown organically in Mount Lavinia. Rich aroma and zero artificial ripeners.',
    'Fruits', 'Tropical', 245.00, 'Kg', 8,
    '2026-12-15 18:00:00+05:30', '2026-12-10 08:00:00+05:30', true,
    'https://images.pexels.com/photos/947879/pexels-photo-947879.jpeg?auto=compress&cs=tinysrgb&w=800',
    ARRAY['https://images.pexels.com/photos/947879/pexels-photo-947879.jpeg?auto=compress&cs=tinysrgb&w=800'],
    'Published', 4.90, 1,
    '2026-12-10 10:30:00+05:30', '2026-12-10 10:30:00+05:30', false
),
(
    '40000000-0000-0000-0000-000000000011',
    '20000000-0000-0000-0000-000000000003',
    'Organic Wattakka (Pumpkin)',
    'Sweet golden home-garden pumpkin cuts. Nutritious, hearty, and budget-friendly surplus harvest.',
    'Vegetables', 'Gourd', 135.00, 'Kg', 12,
    '2026-12-17 18:00:00+05:30', '2026-12-09 09:00:00+05:30', true,
    'https://images.pexels.com/photos/5422546/pexels-photo-5422546.jpeg?auto=compress&cs=tinysrgb&w=800',
    ARRAY['https://images.pexels.com/photos/5422546/pexels-photo-5422546.jpeg?auto=compress&cs=tinysrgb&w=800'],
    'Published', 0.00, 0,
    '2026-12-10 10:45:00+05:30', '2026-12-10 10:45:00+05:30', false
),
(
    '40000000-0000-0000-0000-000000000012',
    '20000000-0000-0000-0000-000000000003',
    'Fresh Mukunuwenna Greens',
    'Tender organic leafy Mukunuwenna harvested fresh for mallung. Urgent rescue markdown—order today!',
    'Vegetables', 'Leafy', 150.00, 'Kg', 6,
    '2026-12-13 18:00:00+05:30', '2026-12-11 06:15:00+05:30', true,
    'https://images.pexels.com/photos/2325843/pexels-photo-2325843.jpeg?auto=compress&cs=tinysrgb&w=800',
    ARRAY['https://images.pexels.com/photos/2325843/pexels-photo-2325843.jpeg?auto=compress&cs=tinysrgb&w=800'],
    'Published', 0.00, 0,
    '2026-12-10 11:00:00+05:30', '2026-12-10 11:00:00+05:30', false
);

-- 6. Insert Editorial Shop Banners (triggers NEW DEAL badge in Buyer Spotlight Carousel)
INSERT INTO "ShopBanners"
("Id", "Title", "Subtitle", "ImageUrl", "SortOrder", "IsActive", "CreatedAt", "UpdatedAt")
VALUES
(
    '50000000-0000-0000-0000-000000000001',
    'Ratmalana Harvest Rescue',
    'Save up to 35% on fresh organic backyard harvests within 3 km of KDU campus.',
    'https://images.pexels.com/photos/1132047/pexels-photo-1132047.jpeg?auto=compress&cs=tinysrgb&w=1200',
    1, true, '2026-12-10 08:00:00+05:30', '2026-12-10 22:00:00+05:30'
),
(
    '50000000-0000-0000-0000-000000000002',
    'Zero-Waste Weekend Deals',
    'Rescue near-expiry vegetables & tropical fruits straight from Colombo home growers.',
    'https://images.pexels.com/photos/1656663/pexels-photo-1656663.jpeg?auto=compress&cs=tinysrgb&w=1200',
    2, true, '2026-12-10 08:30:00+05:30', '2026-12-10 22:00:00+05:30'
);

-- 7. Insert Clean Historical Completed Orders (for rich Admin Analytics & ECharts)
INSERT INTO "Orders"
("Id", "BuyerUserId", "SellerStoreId", "Status", "TotalAmount", "CreatedAt", "UpdatedAt", "ContactPhone", "DeliveryCity", "DeliveryDistrict", "DeliveryStreet", "FulfillmentType", "AssignedDriverId", "DeliveryLat", "DeliveryLng", "DeliveryStatus", "PickupLat", "PickupLng", "AdminReviewReason", "DeliveryDistanceKm", "DeliveryFee", "RequiresAdminReview", "CompletedAt", "DriverRating", "PaymentMethod", "RejectionReason", "CashPaidToSellerAt", "CashPaidToSellerAtPickup", "IsSettled", "PaidAt", "PayHerePaymentId", "PaymentStatus", "ProduceSubtotal", "SettledAt")
VALUES
(
    '60000000-0000-0000-0000-000000000001',
    '10000000-0000-0000-0000-000000000002',
    '20000000-0000-0000-0000-000000000001',
    'Completed', 1132.00,
    '2026-12-03 10:15:00+05:30', '2026-12-03 10:48:00+05:30',
    '0771234502', 'Ratmalana', 'Colombo', '18 Borupana Road',
    'Delivery', '30000000-0000-0000-0000-000000000001',
    6.8145, 79.8965, 'Delivered', 6.8214, 79.8886,
    NULL, 1.74, 92.00, false,
    '2026-12-03 10:48:00+05:30', 5,
    'CashOnDelivery', NULL, '2026-12-03 10:30:00+05:30', true, true, NULL, NULL, 'NotRequired', 1040.00, '2026-12-03 10:48:00+05:30'
),
(
    '60000000-0000-0000-0000-000000000002',
    '10000000-0000-0000-0000-000000000002',
    '20000000-0000-0000-0000-000000000002',
    'Completed', 1070.00,
    '2026-12-05 09:20:00+05:30', '2026-12-05 09:55:00+05:30',
    '0771234502', 'Ratmalana', 'Colombo', '18 Borupana Road',
    'Delivery', '30000000-0000-0000-0000-000000000001',
    6.8145, 79.8965, 'Delivered', 6.8248, 79.8842,
    NULL, 2.35, 110.00, false,
    '2026-12-05 09:55:00+05:30', 5,
    'OnlinePayHere', NULL, NULL, false, true, '2026-12-05 09:21:00+05:30', 'PH-DEMO-20261205-01', 'Paid', 960.00, '2026-12-05 09:55:00+05:30'
),
(
    '60000000-0000-0000-0000-000000000003',
    '10000000-0000-0000-0000-000000000004',
    '20000000-0000-0000-0000-000000000001',
    'Completed', 855.00,
    '2026-12-07 15:10:00+05:30', '2026-12-07 15:35:00+05:30',
    '0771234504', 'Ratmalana', 'Colombo', '65 Attidiya Road',
    'Pickup', NULL,
    0.0, 0.0, 'None', 6.8214, 79.8886,
    NULL, 0.0, 0.00, false,
    '2026-12-07 15:35:00+05:30', NULL,
    'CashOnDelivery', NULL, NULL, false, true, NULL, NULL, 'NotRequired', 855.00, '2026-12-07 15:35:00+05:30'
),
(
    '60000000-0000-0000-0000-000000000004',
    '10000000-0000-0000-0000-000000000002',
    '20000000-0000-0000-0000-000000000003',
    'Completed', 1110.00,
    '2026-12-08 11:05:00+05:30', '2026-12-08 11:42:00+05:30',
    '0771234502', 'Ratmalana', 'Colombo', '18 Borupana Road',
    'Delivery', '30000000-0000-0000-0000-000000000001',
    6.8145, 79.8965, 'Delivered', 6.8312, 79.8695,
    NULL, 3.00, 130.00, false,
    '2026-12-08 11:42:00+05:30', 5,
    'OnlinePayHere', NULL, NULL, false, true, '2026-12-08 11:06:00+05:30', 'PH-DEMO-20261208-02', 'Paid', 980.00, '2026-12-08 11:42:00+05:30'
),
(
    '60000000-0000-0000-0000-000000000005',
    '10000000-0000-0000-0000-000000000005',
    '20000000-0000-0000-0000-000000000001',
    'Completed', 922.00,
    '2026-12-09 16:00:00+05:30', '2026-12-09 16:38:00+05:30',
    '0771234505', 'Mount Lavinia', 'Colombo', '14 Hotel Road',
    'Delivery', '30000000-0000-0000-0000-000000000001',
    6.8312, 79.8695, 'Delivered', 6.8214, 79.8886,
    NULL, 2.74, 122.00, false,
    '2026-12-09 16:38:00+05:30', 5,
    'CashOnDelivery', NULL, '2026-12-09 16:15:00+05:30', true, true, NULL, NULL, 'NotRequired', 800.00, '2026-12-09 16:38:00+05:30'
),
(
    '60000000-0000-0000-0000-000000000006',
    '10000000-0000-0000-0000-000000000002',
    '20000000-0000-0000-0000-000000000002',
    'Completed', 930.00,
    '2026-12-10 08:45:00+05:30', '2026-12-10 09:10:00+05:30',
    '0771234502', 'Ratmalana', 'Colombo', '18 Borupana Road',
    'Pickup', NULL,
    0.0, 0.0, 'None', 6.8248, 79.8842,
    NULL, 0.0, 0.00, false,
    '2026-12-10 09:10:00+05:30', NULL,
    'CashOnDelivery', NULL, NULL, false, true, NULL, NULL, 'NotRequired', 930.00, '2026-12-10 09:10:00+05:30'
);

-- 8. Insert OrderItems for Historical Orders
INSERT INTO "OrderItems" ("Id", "OrderId", "ProduceId", "Quantity", "UnitPrice", "CreatedAt")
VALUES
('61000000-0000-0000-0000-000000000001', '60000000-0000-0000-0000-000000000001', '40000000-0000-0000-0000-000000000001', 4, 260.00, '2026-12-03 10:15:00+05:30'),
('61000000-0000-0000-0000-000000000002', '60000000-0000-0000-0000-000000000002', '40000000-0000-0000-0000-000000000008', 3, 320.00, '2026-12-05 09:20:00+05:30'),
('61000000-0000-0000-0000-000000000003', '60000000-0000-0000-0000-000000000003', '40000000-0000-0000-0000-000000000002', 3, 285.00, '2026-12-07 15:10:00+05:30'),
('61000000-0000-0000-0000-000000000004', '60000000-0000-0000-0000-000000000004', '40000000-0000-0000-0000-000000000010', 4, 245.00, '2026-12-08 11:05:00+05:30'),
('61000000-0000-0000-0000-000000000005', '60000000-0000-0000-0000-000000000005', '40000000-0000-0000-0000-000000000003', 3, 165.00, '2026-12-09 16:00:00+05:30'),
('61000000-0000-0000-0000-000000000006', '60000000-0000-0000-0000-000000000005', '40000000-0000-0000-0000-000000000004', 2, 190.00, '2026-12-09 16:00:00+05:30'),
('61000000-0000-0000-0000-000000000007', '60000000-0000-0000-0000-000000000006', '40000000-0000-0000-0000-000000000006', 3, 310.00, '2026-12-10 08:45:00+05:30');

-- 9. Insert Authentic Community Reviews
INSERT INTO "Reviews" ("Id", "ProduceId", "UserId", "Rating", "Comment", "CreatedAt")
VALUES
('70000000-0000-0000-0000-000000000001', '40000000-0000-0000-0000-000000000001', '10000000-0000-0000-0000-000000000002', 5, 'Super fresh greenhouse tomatoes delivered within 25 minutes to Borupana Road!', '2026-12-03 11:30:00+05:30'),
('70000000-0000-0000-0000-000000000002', '40000000-0000-0000-0000-000000000001', '10000000-0000-0000-0000-000000000004', 5, 'Great taste and much cheaper than supermarket prices.', '2026-12-04 14:00:00+05:30'),
('70000000-0000-0000-0000-000000000003', '40000000-0000-0000-0000-000000000002', '10000000-0000-0000-0000-000000000004', 5, 'Very crisp butter beans, quick pickup handoff via QR.', '2026-12-07 16:00:00+05:30'),
('70000000-0000-0000-0000-000000000004', '40000000-0000-0000-0000-000000000008', '10000000-0000-0000-0000-000000000002', 5, 'Sweetest Karthakolomban mangoes in Ratmalana! Zero bruising.', '2026-12-05 12:15:00+05:30'),
('70000000-0000-0000-0000-000000000005', '40000000-0000-0000-0000-000000000010', '10000000-0000-0000-0000-000000000002', 5, 'Sweet and juicy Mauritius pineapple, driver Sunil was very polite.', '2026-12-08 13:00:00+05:30'),
('70000000-0000-0000-0000-000000000006', '40000000-0000-0000-0000-000000000006', '10000000-0000-0000-0000-000000000002', 5, 'Clean, organic carrots—picked up directly from Malini''s garden.', '2026-12-10 10:00:00+05:30');

-- 10. Insert Wallet Accounts & Transactions (for Online PayHere settled earnings)
INSERT INTO "WalletAccounts"
("Id", "UserId", "Role", "AvailableBalance", "PendingPayoutBalance", "LifetimeEarned", "BankName", "BankBranch", "AccountHolderName", "AccountNumber", "CreatedAt", "UpdatedAt")
VALUES
('80000000-0000-0000-0000-000000000001', '10000000-0000-0000-0000-000000000004', 'Seller', 960.00, 0.00, 960.00, 'Commercial Bank', 'Ratmalana', 'Malini Jayawardena', '8004512980', '2026-12-05 09:55:00+05:30', '2026-12-05 09:55:00+05:30'),
('80000000-0000-0000-0000-000000000002', '10000000-0000-0000-0000-000000000005', 'Seller', 980.00, 0.00, 980.00, 'Bank of Ceylon', 'Mount Lavinia', 'Ruwan Silva', '0089412553', '2026-12-08 11:42:00+05:30', '2026-12-08 11:42:00+05:30'),
('80000000-0000-0000-0000-000000000003', '10000000-0000-0000-0000-000000000003', 'Driver', 240.00, 0.00, 240.00, 'Sampath Bank', 'Ratmalana', 'Sunil Shantha', '104457812201', '2026-12-05 09:55:00+05:30', '2026-12-08 11:42:00+05:30');

INSERT INTO "WalletTransactions"
("Id", "WalletAccountId", "OrderId", "PayoutRequestId", "Type", "Amount", "BalanceAfter", "Description", "CreatedAt")
VALUES
('81000000-0000-0000-0000-000000000001', '80000000-0000-0000-0000-000000000001', '60000000-0000-0000-0000-000000000002', NULL, 'OrderProduceCredit', 960.00, 960.00, 'Settled online order produce earnings (Malini''s Home Harvest)', '2026-12-05 09:55:00+05:30'),
('81000000-0000-0000-0000-000000000002', '80000000-0000-0000-0000-000000000003', '60000000-0000-0000-0000-000000000002', NULL, 'DeliveryFeeCredit', 110.00, 110.00, 'Delivery fee payout for Attidiya to Borupana Road', '2026-12-05 09:55:00+05:30'),
('81000000-0000-0000-0000-000000000003', '80000000-0000-0000-0000-000000000002', '60000000-0000-0000-0000-000000000004', NULL, 'OrderProduceCredit', 980.00, 980.00, 'Settled online order produce earnings (Mount Lavinia Backyard Greens)', '2026-12-08 11:42:00+05:30'),
('81000000-0000-0000-0000-000000000004', '80000000-0000-0000-0000-000000000003', '60000000-0000-0000-0000-000000000004', NULL, 'DeliveryFeeCredit', 130.00, 240.00, 'Delivery fee payout for Mount Lavinia to Borupana Road', '2026-12-08 11:42:00+05:30');

-- 11. Insert Clean Support Tickets (1 Open for live Admin Support Demo + 1 Resolved)
INSERT INTO "SupportTickets"
("Id", "UserId", "UserRoleSnapshot", "Category", "Priority", "Status", "Title", "Description", "AttachmentUrl", "RelatedOrderId", "RelatedStoreId", "RelatedDriverProfileId", "AdminReply", "ResolvedAt", "CreatedAt", "UpdatedAt")
VALUES
(
    '90000000-0000-0000-0000-000000000001',
    '10000000-0000-0000-0000-000000000006',
    'Seller',
    'OrderIssue',
    'Medium',
    'Open',
    'Requesting expedited verification for Borupana Fresh Garden',
    'Hello Admin team, I uploaded my home garden details and NIC verification for Borupana Fresh Garden near KDU. We have fresh organic chillies ready for Saturday morning!',
    NULL, NULL, '20000000-0000-0000-0000-000000000004', NULL,
    NULL, NULL,
    '2026-12-10 18:30:00+05:30', '2026-12-10 18:30:00+05:30'
),
(
    '90000000-0000-0000-0000-000000000002',
    '10000000-0000-0000-0000-000000000002',
    'Buyer',
    'PaymentIssue',
    'Medium',
    'Resolved',
    'Confirming PayHere receipt for Order #60000002',
    'Just confirming that my online payment for Malini''s Home Harvest was received successfully.',
    NULL, '60000000-0000-0000-0000-000000000002', NULL, NULL,
    'Verified! Your PayHere payment PH-DEMO-20261205-01 was settled cleanly and the order has been marked Completed.',
    '2026-12-05 10:15:00+05:30',
    '2026-12-05 09:40:00+05:30', '2026-12-05 10:15:00+05:30'
);

COMMIT;
