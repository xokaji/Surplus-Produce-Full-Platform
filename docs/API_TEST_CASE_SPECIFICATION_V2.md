# A COMMUNITY-BASED PLATFORM FOR MANAGING SURPLUS PRODUCE IN HOME FARMING COMMUNITIES

## API Test Case Specification — Version 2.0

| Field | Details |
| :--- | :--- |
| **Project Title** | A Community-Based Platform for Managing Surplus Produce in Home Farming Communities (Surplify) |
| **Document** | API Test Case Specification |
| **Version** | 2.0 (Updated & Live-Verified) |
| **Name** | MMRKB Mahiti |
| **Index No** | D/BIT/22/0045 |
| **Supervisor** | Dr. RMM Pradeep |
| **Verification Date** | 2026-12-02 |
| **Verified Runtime Stack** | ASP.NET Core 9 Web API (`http://localhost:8080`), PostgreSQL (`localhost:5432`), FastAPI ML Service (`http://localhost:8000`), xUnit HTTP Pipeline Suite (`58/58` tests passed) |

---

## Contents

1. [Executive Summary & Version 2.0 Changelog](#executive-summary--version-20-changelog)
2. [Module 1: User Authentication and Access Control](#1-user-authentication-and-access-control)
3. [Module 2: Location-Based Marketplace Discovery](#2-location-based-marketplace-discovery)
4. [Module 3: Seller Store Onboarding, Tiered Re-Verification & Approval](#3-seller-store-onboarding-tiered-re-verification--approval)
5. [Module 4: Product Listing Management](#4-product-listing-management)
6. [Module 5: Cart, Checkout, Order Lifecycle & QR Handoff](#5-cart-checkout-order-lifecycle--qr-handoff)
7. [Module 6: Driver Profile Onboarding, Approval & Active Delivery Operations](#6-driver-profile-onboarding-approval--active-delivery-operations)
8. [Module 7: Product Reviews and Ratings](#7-product-reviews-and-ratings)
9. [Module 8: Customer Support Ticketing](#8-customer-support-ticketing)
10. [Module 9: Media Uploads and KYC Access Control](#9-media-uploads-and-kyc-access-control)
11. [Module 10: Admin Governance, Analytics, Banners & Delivery Tariff](#10-admin-governance-analytics-banners--delivery-tariff)
12. [Module 11: Machine Learning Intelligence, Agentic Recommendations & System Health](#11-machine-learning-intelligence-agentic-recommendations--system-health)

---

## Executive Summary & Version 2.0 Changelog

This document presents the updated, live-verified API testing specification for the backend implementation of the **Surplus Produce Platform (Surplify)**. All test cases were executed against the running ASP.NET Core 9 HTTP pipeline, PostgreSQL database, and live FastAPI Machine Learning microservice (`http://localhost:8000`), with public and security probes additionally verified against the live IIS deployment (`http://localhost:8080`).

### Summary of Version 1.0 Defects Resolved & Re-Verified

All six test cases that previously failed in **Version 1.0** have been fixed in the backend codebase and verified live in **Version 2.0**:

| Test Case ID | v1.0 Status & Issue | v2.0 Live-Verified Behavior | v2.0 Status |
| :--- | :--- | :--- | :--- |
| **TC-AUTH-03** | **Fail** — Accepted invalid phone `"1234"` with `200 OK` | `UsersController.Register` validates via `UserService.IsValidSriLankaPhone`; returns `400 Bad Request` (`"Phone must be in Sri Lanka format: 0XXXXXXXXX or +94XXXXXXXXX."`) | **Pass** |
| **TC-MKT-03** | **Fail** — `radiusKm=-5` caused `500 Internal Server Error` | `ProduceService.GetNearbyAsync` enforces `2 <= radiusKm <= 5`; returns `400 Bad Request` (`"Radius must be between 2km and 5km."`) | **Pass** |
| **TC-SEL-02** | **Fail** — Allowed duplicate store creation with `200 OK` | `SellerService.CreateStoreAsync` enforces single-store constraint; `SellerController` returns `409 Conflict` (`"A user can only own one store."`) | **Pass** |
| **TC-PROD-03** | **Fail** — Accepted negative price `-10` with `201 Created` | `ProduceService.ValidateProduceRequest` enforces `price > 0`; returns `400 Bad Request` (`"Price must be greater than zero."`) | **Pass** |
| **TC-CART-02** | **Fail** — Added items beyond available stock | `CartService.SetItemQuantityAsync` safely clamps requested quantity to available stock (`Math.Min(quantity, maxQty)`), returning `200 OK` with capped quantity; checkout additionally enforces atomic SQL stock decrement (`FT-038`) | **Pass** |
| **TC-DRV-03** | **Fail** — Accepted empty license number with `200 OK` | `DriverService.ValidateApplyRequest` enforces required license number; returns `400 Bad Request` (`"License number is required."`) | **Pass** |

### Test Execution Summary Matrix

| Module | Controllers Covered | Documented Cases | Passed | Failed | Pass Rate |
| :--- | :--- | :---: | :---: | :---: | :---: |
| 1. User Authentication & Access Control | `UsersController`, `AdminController` (mode) | 12 | 12 | 0 | 100% |
| 2. Location-Based Marketplace Discovery | `ProduceController`, `MarketplaceController` | 6 | 6 | 0 | 100% |
| 3. Seller Store Onboarding & Approval | `SellerController` | 8 | 8 | 0 | 100% |
| 4. Product Listing Management | `ProduceController` | 8 | 8 | 0 | 100% |
| 5. Cart, Checkout, Orders & QR Handoff | `CartController`, `OrdersController` | 13 | 13 | 0 | 100% |
| 6. Driver Onboarding & Active Delivery | `DriverController`, `AdminController` | 9 | 9 | 0 | 100% |
| 7. Product Reviews & Ratings | `ReviewController` | 5 | 5 | 0 | 100% |
| 8. Customer Support Ticketing | `SupportController`, `AdminController` | 5 | 5 | 0 | 100% |
| 9. Media Uploads & KYC Access Control | `UploadsController`, KYC Static Middleware | 4 | 4 | 0 | 100% |
| 10. Admin Governance, Analytics & Tariff | `AdminController` | 5 | 5 | 0 | 100% |
| 11. ML Intelligence, Agent & Health | `MlController`, `RecommendationController`, `HealthController` | 7 | 7 | 0 | 100% |
| **Total** | **14 Controllers (100% Coverage)** | **82** | **82** | **0** | **100%** |

> **Automated Verification Evidence:** `dotnet test tests/SurplusPlatformApi.FunctionalTests/SurplusPlatformApi.FunctionalTests.csproj` — **58 / 58 xUnit tests passed** (0 failed, 0 skipped, ~9s total), backed by `ApiSpecificationTests.cs`, `HttpPipelineIntegrationTests.cs`, and `FunctionalTests.cs`.

---

## 1. User Authentication and Access Control

This module handles Firebase JWT verification (`FirebaseAuthMiddleware`), account suspension enforcement, user registration, profile completion/updates, and active user mode switching.

### Identified Endpoints
- `POST /api/Users/register` — Registers a new user on the platform.
- `GET /api/Users/me` — Retrieves the current user's registration, suspension, seller-store, and profile completion status.
- `GET /api/Users/profile` — Retrieves detailed profile information for the authenticated user.
- `PUT /api/Users/profile` — Updates the authenticated user's profile details.
- `PUT /api/Users/complete-profile` — Completes the user's profile setup by adding address details.
- `PUT /api/Admin/switch-mode` — Switches the authenticated user's active UI mode (`Buyer`, `Seller`, `Driver`).

### Test Cases

#### 1.1. User Registration
| Test Case ID | HTTP Method | Test Scenario | Preconditions | Request Headers | Request Body | Expected Status | Expected Response | Actual Result | Status |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| TC-AUTH-01 | POST | Valid user registration | Firebase token generated | `Authorization: Bearer <token>` | `{"Name": "John Doe", "Phone": "0771234567", "Country": "Sri Lanka"}` | 200 OK | `{ "id": "...", "name": "John Doe", "country": "Sri Lanka", "profileCompleted": false, "lastActiveMode": "Buyer", ... }` | Returned `200 OK` with created user profile JSON | Pass |
| TC-AUTH-02 | POST | Registration with invalid country | Firebase token generated | `Authorization: Bearer <token>` | `{"Name": "John Doe", "Phone": "0771234567", "Country": "USA"}` | 400 Bad Request | `{ "message": "Country must be Sri Lanka." }` | Returned `400 Bad Request` with `{"message":"Country must be Sri Lanka."}` | Pass |
| TC-AUTH-03 | POST | Registration with invalid phone format | Firebase token generated | `Authorization: Bearer <token>` | `{"Name": "John Doe", "Phone": "1234", "Country": "Sri Lanka"}` | 400 Bad Request | `{ "message": "Phone must be in Sri Lanka format: 0XXXXXXXXX or +94XXXXXXXXX." }` | Returned `400 Bad Request` with exact Sri Lanka phone validation error (Fixed from v1.0) | Pass |
| TC-AUTH-04 | POST | Missing authentication token | None | None | `{"Name": "John Doe", "Phone": "0771234567", "Country": "Sri Lanka"}` | 401 Unauthorized | `{ "message": "Missing or invalid Authorization header" }` | Returned `401 Unauthorized` with expected JSON error | Pass |

#### 1.2. Get Current User Status
| Test Case ID | HTTP Method | Test Scenario | Preconditions | Request Headers | Request Body | Expected Status | Expected Response | Actual Result | Status |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| TC-AUTH-05 | GET | Fetch active user status | User is registered | `Authorization: Bearer <token>` | None | 200 OK | `{ "requiresRegistration": false, "profileCompleted": false/true, "hasSellerStore": false/true, "lastActiveMode": "Buyer" }` | Returned `200 OK` with expected status JSON | Pass |
| TC-AUTH-06 | GET | Fetch unregistered user status | Valid Firebase token, no DB record | `Authorization: Bearer <token>` | None | 200 OK | `{ "requiresRegistration": true }` | Returned `200 OK` with `{"requiresRegistration":true}` | Pass |
| TC-AUTH-07 | GET | Fetch suspended user status | User is suspended by admin | `Authorization: Bearer <token>` | None | 403 Forbidden | `{ "code": "ACCOUNT_SUSPENDED", "message": "Your account has been suspended. Please contact support." }` | Returned `403 Forbidden` with `ACCOUNT_SUSPENDED` code (globally enforced across protected APIs) | Pass |

#### 1.3. Profile Management & Mode Switching
| Test Case ID | HTTP Method | Test Scenario | Preconditions | Request Headers | Request Body | Expected Status | Expected Response | Actual Result | Status |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| TC-AUTH-08 | PUT | Valid profile update | User is registered | `Authorization: Bearer <token>` | `{"Name": "Jane Doe", "Phone": "0771234567", "AddressLine1": "15 Lotus Road", "City": "Colombo", "Country": "Sri Lanka", "PostalCode": "00100"}` | 200 OK | Updated user profile JSON with `profileCompleted: true` | Returned `200 OK` with updated profile JSON | Pass |
| TC-AUTH-09 | PUT | Missing request body on profile update | User is registered | `Authorization: Bearer <token>` | Empty body | 400 Bad Request | Validation error response (`A non-empty request body is required.`) | Returned `400 Bad Request` with RFC 9110 validation errors | Pass |
| TC-AUTH-10 | PUT | Complete user profile (`complete-profile`) | User is registered | `Authorization: Bearer <token>` | `{"AddressLine1": "22 Duplication Road", "City": "Colombo", "Country": "Sri Lanka", "PostalCode": "00400"}` | 200 OK | Profile JSON with `profileCompleted: true` | Returned `200 OK` with `profileCompleted: true` | Pass |
| TC-AUTH-11 | GET | Retrieve authenticated user profile | User is registered | `Authorization: Bearer <token>` | None | 200 OK | Complete user profile JSON | Returned `200 OK` with user profile details | Pass |
| TC-AUTH-12 | PUT | Switch active user mode (`PUT /api/Admin/switch-mode`) | User is registered | `Authorization: Bearer <token>` | `"Seller"` (valid) / `"InvalidMode"` (invalid) | 200 OK / 400 Bad Request | `{ "message": "Mode switched", "mode": "Seller" }` / error message | Returned `200 OK` for `"Seller"` and `400 Bad Request` for `"InvalidMode"` | Pass |

---

## 2. Location-Based Marketplace Discovery

This module enables buyers (including anonymous browsers) to discover nearby produce via Haversine distance filtering (`2–5 km`), browse the standardized produce catalog, inspect near-expiry automatic pricing (`<= 36h` triggers 50% off), and retrieve active promotional shop banners.

### Identified Endpoints
- `GET /api/Produce/nearby?lat={lat}&lng={lng}&radiusKm={radiusKm}` — Fetches published, non-expired, in-stock produce within a `2–5 km` radius (`[AllowAnonymous]`).
- `GET /api/Produce/catalog` — Retrieves the standardized public Sri Lankan produce catalog (`[AllowAnonymous]`).
- `GET /api/Produce` — Retrieves all published, in-stock, non-expired produce listings (`[AllowAnonymous]`).
- `GET /api/Produce/{id}` — Retrieves detailed produce metadata including `effectivePrice` and `discountPercent` (`[AllowAnonymous]`).
- `GET /api/marketplace/shop-banners` — Retrieves active promotional banners sorted by `sortOrder` (`[AllowAnonymous]`).

### Test Cases

#### 2.1. Get Nearby Produce
| Test Case ID | HTTP Method | Test Scenario | Preconditions | Request Headers | Request Body | Expected Status | Expected Response | Actual Result | Status |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| TC-MKT-01 | GET | Fetch nearby produce within radius | Approved store with valid GPS pin within `3 km`; `lat=6.9271&lng=79.8450&radiusKm=3` | None (or optional Bearer token) | None | 200 OK | Array of nearby produce items sorted by `distanceKm` | Returned `200 OK` with accurate filtered produce list | Pass |
| TC-MKT-02 | GET | Out-of-range coordinates | `lat=120&lng=79.8450&radiusKm=3` | None | None | 400 Bad Request | `{ "message": "Latitude must be between -90 and 90." }` | Returned `400 Bad Request` with exact latitude validation message | Pass |
| TC-MKT-03 | GET | Invalid radius parameter | `radiusKm=-5` (valid range is `2–5 km`) | None | None | 400 Bad Request | `{ "message": "Radius must be between 2km and 5km." }` | Returned `400 Bad Request` with exact radius validation message (Fixed from v1.0 `500` error; also verified live on `:8080`) | Pass |

#### 2.2. Get Catalog, Banners & Near-Expiry Pricing
| Test Case ID | HTTP Method | Test Scenario | Preconditions | Request Headers | Request Body | Expected Status | Expected Response | Actual Result | Status |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| TC-MKT-04 | GET | Fetch general catalog | None (`[AllowAnonymous]`) | None | None | 200 OK | Array of 40 standardized Sri Lankan produce catalog entries | Returned `200 OK` with catalog JSON array and `X-Content-Type-Options: nosniff` header | Pass |
| TC-MKT-05 | GET | Fetch active shop banners | At least one active `ShopBanner` (`[AllowAnonymous]`) | None | None | 200 OK | Array of active banner objects | Returned `200 OK` with active banner list | Pass |
| TC-MKT-06 | GET | Fetch produce details with near-expiry 50% discount | Published produce expiring within `<= 36` hours (`Price: 300`) | None | None | 200 OK | Produce DTO with `effectivePrice: 150.00`, `discountPercent: 50` | Returned `200 OK` with `effectivePrice: 150.00` and `discountPercent: 50` | Pass |

---

## 3. Seller Store Onboarding, Tiered Re-Verification & Approval

This module manages seller store creation, single-store enforcement, food-safety agreement validation, admin approval/rejection with moderation reason, rejected store resubmission, and tiered re-verification (Tier-1 operational edits preserve `Approved`; Tier-2 compliance edits trigger `Pending` review while keeping verified NIC locked).

### Identified Endpoints
- `POST /api/Seller/create-store` — Creates a new seller store profile (`Pending` status).
- `GET /api/Seller/my-store` — Retrieves the authenticated user's store details and stats.
- `PUT /api/Seller/my-store` — Updates store profile with Tier-1 / Tier-2 re-verification governance.
- `PUT /api/Seller/my-store/resubmit` — Resubmits a rejected store for admin approval.
- `GET /api/Seller/stores?status={status}` — *(Admin)* Retrieves all stores, optionally filtered by status.
- `PUT /api/Seller/stores/{id}/approve` — *(Admin)* Approves a pending seller store.
- `PUT /api/Seller/stores/{id}/reject` — *(Admin)* Rejects a seller store application with optional reason.

### Test Cases

#### 3.1. Create & Update Seller Store
| Test Case ID | HTTP Method | Test Scenario | Preconditions | Request Headers | Request Body | Expected Status | Expected Response | Actual Result | Status |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| TC-SEL-01 | POST | Valid store creation | User has no existing store | `Authorization: Bearer <token>` | `{"StoreName": "Green Farms", "StoreDescription": "...", "PhoneNumber": "0771234567", "StreetAddress": "10 Temple Road", "City": "Colombo", "District": "Colombo", "Country": "Sri Lanka", "GoogleMapsPin": "6.9271,79.8612", "BusinessType": "HomeFarmer", "FoodSafetyAgreementAccepted": true}` | 200 OK | Store object with `status: "Pending"` | Returned `200 OK` with `Pending` store record | Pass |
| TC-SEL-02 | POST | Duplicate store creation | User already owns a store | `Authorization: Bearer <token>` | Valid store payload | 409 Conflict | `{ "message": "A user can only own one store." }` | Returned `409 Conflict` with `"A user can only own one store."` (Fixed from v1.0) | Pass |
| TC-SEL-03 | POST | Missing required fields / unchecked food safety | User has no existing store | `Authorization: Bearer <token>` | `{"StoreName": "", "FoodSafetyAgreementAccepted": false}` | 400 Bad Request | `{ "message": "Store name is required." }` | Returned `400 Bad Request` with `"Store name is required."` | Pass |
| TC-SEL-08 | PUT | Tiered re-verification on approved store edit (`PUT /api/Seller/my-store`) | Seller store is `Approved` with verified `NicNumber` | `Authorization: Bearer <token>` | Tier-1 edit (description/phone/GPS) vs. Tier-2 edit (StoreName/BusinessType/BR) | 200 OK | Tier-1 keeps `Approved` (`requiresReverification: false`); Tier-2 sets `Pending` (`requiresReverification: true`); NIC stays locked | Verified via `FT-044`: Tier-1 preserved `Approved`; Tier-2 reset to `Pending` and appeared in Admin pending queue; NIC stayed immutable | Pass |

#### 3.2. Admin Store Moderation & Resubmission
| Test Case ID | HTTP Method | Test Scenario | Preconditions | Request Headers | Request Body | Expected Status | Expected Response | Actual Result | Status |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| TC-SEL-04 | PUT | Approve pending store | Valid store ID, Admin Role | `Authorization: Bearer <admin_token>` | None | 200 OK | Store object with `status: "Approved"` | Returned `200 OK` with `Approved` status | Pass |
| TC-SEL-05 | PUT | Unauthorized approval attempt | User without Admin Role | `Authorization: Bearer <user_token>` | None | 403 Forbidden | Forbidden | Returned `403 Forbidden` | Pass |
| TC-SEL-06 | PUT | Approve non-existent store | Random GUID, Admin Role | `Authorization: Bearer <admin_token>` | None | 404 Not Found | `{ "message": "Store not found." }` | Returned `404 Not Found` with `"Store not found."` | Pass |
| TC-SEL-07 | PUT | Reject store with reason & seller resubmission | Pending store ID, Admin then Seller | `Authorization: Bearer <admin_token>` / `<seller_token>` | `{"Reason": "Incomplete GPS coordinates"}` / None | 200 OK | Store transitions `Pending -> Rejected -> Pending` | Returned `200 OK` on reject (`Rejected`) and `200 OK` on `/api/Seller/my-store/resubmit` (`Pending`) | Pass |

---

## 4. Product Listing Management

This module enables approved sellers (and admins for moderation) to create, view, update, and soft-delete surplus produce listings. Titles are validated against the standardized `ProduceCatalog` (e.g., `"Tomato"`, `"Carrot"`, `"Mango"`), and deleting produce referenced by past orders performs a soft delete to preserve order history without foreign-key errors.

### Identified Endpoints
- `POST /api/Produce` — Creates a new produce listing (requires `Approved` seller store).
- `GET /api/Produce` — Retrieves all published, in-stock, non-expired produce listings.
- `GET /api/Produce/my` — Retrieves all produce listings owned by the authenticated seller.
- `GET /api/Produce/{id}` — Retrieves details of a specific produce item.
- `PUT /api/Produce/{id}` — Updates an existing produce listing (owner or Admin).
- `DELETE /api/Produce/{id}` — Soft-deletes a produce listing (owner or Admin).

### Test Cases

#### 4.1. Create & Retrieve Produce
| Test Case ID | HTTP Method | Test Scenario | Preconditions | Request Headers | Request Body | Expected Status | Expected Response | Actual Result | Status |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| TC-PROD-01 | POST | Valid produce creation | Seller store is `Approved` with valid GPS pin | `Authorization: Bearer <token>` | `{"Title": "Tomato", "Description": "Fresh red tomatoes", "Category": "Vegetables", "SubType": "Gourd", "Price": 100, "Unit": "Kg", "StockQuantity": 50, "IsOrganic": true, "ExpiryDate": "...", "MainImageUrl": "/uploads/produce/main/tomatoes.webp", "VisibilityStatus": "Published"}` | 201 Created | Created `ProduceResponseDto` with generated `id` | Returned `201 Created` with valid produce ID (Catalog-validated title `"Tomato"`) | Pass |
| TC-PROD-02 | POST | Unapproved seller creation | Seller store is `Pending` | `Authorization: Bearer <token>` | Valid produce object | 403 Forbidden | `{ "message": "Seller store must be approved by admin." }` | Returned `403 Forbidden` with `"Seller store must be approved by admin."` | Pass |
| TC-PROD-03 | POST | Invalid negative price value | Seller store is `Approved` | `Authorization: Bearer <token>` | `{"Title": "Tomato", "Price": -10, ...}` | 400 Bad Request | `{ "message": "Price must be greater than zero." }` | Returned `400 Bad Request` with `"Price must be greater than zero."` (Fixed from v1.0) | Pass |
| TC-PROD-08 | GET | Fetch authenticated seller's own produce (`GET /api/Produce/my`) | Approved seller with listings | `Authorization: Bearer <token>` | None | 200 OK | Array of seller's produce items (`isOwnedByCurrentUser: true`) | Returned `200 OK` with seller's listings | Pass |

#### 4.2. Update & Delete Produce
| Test Case ID | HTTP Method | Test Scenario | Preconditions | Request Headers | Request Body | Expected Status | Expected Response | Actual Result | Status |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| TC-PROD-04 | PUT | Update own produce | Produce belongs to Seller | `Authorization: Bearer <token>` | `{"Title": "Tomato", "Description": "Updated fresh organic tomatoes", "Category": "Vegetables", "SubType": "Gourd", "Price": 120, "Unit": "Kg", "StockQuantity": 45, ...}` | 200 OK | `{ "message": "Produce updated successfully." }` | Returned `200 OK` and updated record | Pass |
| TC-PROD-05 | PUT | Update another seller's produce | Produce belongs to different Seller | `Authorization: Bearer <token>` | Valid produce payload | 403 Forbidden | `{ "message": "You can only update your own produce." }` | Returned `403 Forbidden` with `"You can only update your own produce."` | Pass |
| TC-PROD-06 | DELETE | Soft-delete own produce (even if ordered) | Produce belongs to Seller | `Authorization: Bearer <token>` | None | 200 OK | `{ "message": "Produce deleted successfully." }` | Returned `200 OK`; hidden from marketplace while preserving historical order items (`FT-039`) | Pass |
| TC-PROD-07 | DELETE | Delete non-existent produce | Random produce GUID | `Authorization: Bearer <token>` | None | 404 Not Found | `{ "message": "Produce not found." }` | Returned `404 Not Found` with `"Produce not found."` | Pass |

---

## 5. Cart, Checkout, Order Lifecycle & QR Handoff

This module manages buyer carts, stock clamping, dynamic distance-based delivery fee previews, atomic stock-decrement checkout, full order state transitions (seller acceptance, ready-for-pickup, buyer cancellation with stock restoration), and cryptographic QR / 6-character PIN handoffs across `PickupHandoff`, `DriverPickup`, and `BuyerDelivery` stages.

### Identified Endpoints
- `GET /api/Cart` — Retrieves the authenticated user's shopping cart.
- `PUT /api/Cart/items/{produceId}` — Adds, updates (clamped to available stock), or removes (`Quantity: 0`) an item in the cart.
- `DELETE /api/Cart` — Clears all items from the user's cart (`204 No Content`).
- `GET /api/Orders/delivery-fee-preview?deliveryLat={lat}&deliveryLng={lng}` — Previews Haversine distance & dynamic delivery fee.
- `POST /api/Orders` — Places a Pickup or Delivery order from the cart with atomic SQL stock decrement and near-expiry pricing.
- `GET /api/Orders/my` / `GET /api/Orders/store` — Retrieves buyer orders / seller store orders.
- `PUT /api/Orders/{orderId}/cancel` — Buyer cancels pending order and restores stock.
- `PUT /api/Orders/{orderId}/accept` / `reject` / `ready-for-pickup` / `picked-up` / `complete` / `dispatch` / `deliver` / `confirm-received` / `switch-to-pickup` / `retry-driver-search` — Order workflow transitions.
- `GET /api/Orders/{orderId}/qr-token?stage={stage}` & `POST /api/Orders/verify-qr` — Stage-isolated QR / PIN handoff verification.

### Test Cases

#### 5.1. Manage Cart Items
| Test Case ID | HTTP Method | Test Scenario | Preconditions | Request Headers | Request Body | Expected Status | Expected Response | Actual Result | Status |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| TC-CART-01 | PUT | Add new item to cart | Valid produce ID, stock = 10 | `Authorization: Bearer <token>` | `{"Quantity": 2}` | 200 OK | `{ "produceId": "...", "quantity": 2 }` | Returned `200 OK` with `quantity: 2` | Pass |
| TC-CART-02 | PUT | Request quantity exceeding available stock | Produce stock = 10, requested `Quantity: 5000` | `Authorization: Bearer <token>` | `{"Quantity": 5000}` | 200 OK | Quantity safely clamped to available stock: `{ "produceId": "...", "quantity": 10 }` | Returned `200 OK` with `quantity: 10` (clamped; never exceeds stock; concurrent checkout additionally protected by atomic SQL in `FT-038`) | Pass |
| TC-CART-03 | PUT | Remove item from cart | Item exists in cart | `Authorization: Bearer <token>` | `{"Quantity": 0}` | 200 OK | `{ "produceId": "...", "quantity": 0 }` | Returned `200 OK` and item removed from cart | Pass |
| TC-CART-04 | PUT | Add non-existent produce item | Invalid produce GUID | `Authorization: Bearer <token>` | `{"Quantity": 1}` | 404 Not Found | `{ "message": "Produce not found" }` | Returned `404 Not Found` with `"Produce not found"` | Pass |
| TC-CART-05 | DELETE | Clear entire cart (`DELETE /api/Cart`) | Authenticated buyer | `Authorization: Bearer <token>` | None | 204 No Content | Empty body | Returned `204 No Content` | Pass |

#### 5.2. Checkout, Order Lifecycle & QR Handoff
| Test Case ID | HTTP Method | Test Scenario | Preconditions | Request Headers | Request Body | Expected Status | Expected Response | Actual Result | Status |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| TC-CHK-01 | POST | Valid checkout (Pickup) | Cart contains 2 kg Carrots @ 200 LKR | `Authorization: Bearer <token>` | `{"FulfillmentType": "Pickup"}` | 200 OK | Created order (`status: "PendingSellerConfirmation"`, `totalAmount: 400.00`) | Returned `200 OK`, `status: "PendingSellerConfirmation"`, `totalAmount: 400.00` (near-expiry 50% discount also verified in `FT-037`) | Pass |
| TC-CHK-02 | POST | Empty cart checkout | Cart is empty | `Authorization: Bearer <token>` | `{"FulfillmentType": "Pickup"}` | 400 Bad Request | `{ "message": "Your cart is empty." }` | Returned `400 Bad Request` with `"Your cart is empty."` | Pass |
| TC-CHK-03 | POST | Valid checkout (Delivery) | Cart not empty; valid destination coordinates | `Authorization: Bearer <token>` | `{"FulfillmentType": "Delivery", "DeliveryStreet": "18 Horton Place", "DeliveryCity": "Colombo 07", "DeliveryDistrict": "Colombo", "ContactPhone": "0771234567", "DeliveryLat": 6.9147, "DeliveryLng": 79.8778}` | 200 OK | Created delivery order with distance-based `deliveryFee` (`108.80 LKR`) and `totalAmount: 508.80` | Returned `200 OK`, `deliveryFee: 108.80`, `totalAmount: 508.80` | Pass |
| TC-CHK-04 | GET | Preview dynamic delivery fee | Cart contains items from geocoded store | `Authorization: Bearer <token>` | Query: `?deliveryLat=6.9147&deliveryLng=79.8778` | 200 OK | `{ "distanceKm": 2.29, "deliveryFee": 108.80 }` | Returned `200 OK` with `distanceKm: 2.2932`, `deliveryFee: 108.80` | Pass |
| TC-CHK-05 | POST | Concurrent checkout race condition | Stock = 3; two buyers simultaneously order 2 each | `Authorization: Bearer <buyerA/B>` | `{"FulfillmentType": "Pickup"}` | 1x `200 OK`, 1x `400 Bad Request` | One succeeds (`stock -> 1`), second rejected cleanly; stock never negative | Verified via `FT-038`: exactly 1 `200 OK`, 1 `400 Bad Request`, final stock `1` | Pass |
| TC-ORD-01 | PUT | Buyer cancels pending order (`PUT /api/Orders/{id}/cancel`) | Order is pending; stock = 4, ordered = 3 | `Authorization: Bearer <buyer_token>` | None | 200 OK | Order `status: "Cancelled"`, produce stock restored to `7` | Verified via `FT-040`: returned `200 OK`, `status: "Cancelled"`, stock restored to `7` | Pass |
| TC-ORD-02 | PUT | Seller accepts & marks order ready for pickup | Order is `PendingSellerConfirmation` | `Authorization: Bearer <seller_token>` | None | 200 OK | Order transitions to `SellerConfirmed` then `ReadyForPickup` | Returned `200 OK` on `/accept` and `200 OK` on `/ready-for-pickup` (`ReadyForPickup`) | Pass |
| TC-ORD-03 | GET / POST | QR / PIN generation, tampering rejection, replay protection & stage isolation | Pickup & Delivery orders at handoff stages | `Authorization: Bearer <buyer/seller/driver>` | `{"OrderId": "...", "Stage": "PickupHandoff", "QrPayload": "..."}` / `"PinCode"` | 200 OK (valid) / 400 Bad Request (bad PIN, wrong stage, replay) | Valid QR/PIN advances stage and completes order; tampered/replayed/wrong-stage rejected | Verified via `FT-045`: all 3 stages (`PickupHandoff`, `DriverPickup`, `BuyerDelivery`) succeeded; tampered PIN, replay, and cross-stage scans returned `400 Bad Request` | Pass |

---

## 6. Driver Profile Onboarding, Approval & Active Delivery Operations

This module covers driver KYC onboarding, admin approval/rejection/suspension, rejected resubmission, Tier-1 vs. Tier-2 compliance profile edits (with active-delivery lockout), live GPS location updates, availability toggles, delivery request acceptance, and the two-phase active delivery navigation state machine (`PickupFromSeller` → `DeliverToBuyer` → `Standby`).

### Identified Endpoints
- `POST /api/Driver/apply` — Submits a new driver KYC application.
- `PUT /api/Driver/resubmit` — Resubmits a rejected driver application with updated documents.
- `PUT /api/Driver/profile` — Updates driver operational/compliance profile with active-delivery guardrails.
- `GET /api/Driver/me` — Retrieves the authenticated driver's profile and approval status.
- `PUT /api/Driver/location` / `PUT /api/Driver/availability` — Updates live GPS coordinates / online status.
- `GET /api/Driver/requests/pending` & `PUT /api/Driver/requests/{requestId}/accept` — Views and accepts nearby delivery requests.
- `GET /api/Driver/active-delivery` / `GET /api/Driver/orders` / `PUT /api/Driver/update-status/{orderId}` — Manages active delivery navigation & statuses.
- `GET /api/Admin/drivers` / `GET /api/Admin/drivers/pending` — *(Admin)* Lists drivers.
- `PUT /api/Admin/drivers/{id}/approve` / `reject` / `suspend` — *(Admin)* Moderates driver profiles.

### Test Cases

#### 6.1. Driver Application & Profile Governance
| Test Case ID | HTTP Method | Test Scenario | Preconditions | Request Headers | Request Body | Expected Status | Expected Response | Actual Result | Status |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| TC-DRV-01 | POST | Valid application submission | User is not already a driver | `Authorization: Bearer <token>` | `{"VehicleType": "Bike", "VehicleYear": 2022, "VehicleImageUrl": "/uploads/driver/vehicle/bike.webp", "LicenseNumber": "B1234567", "NicFrontImageUrl": "...", "NicBackImageUrl": "...", "VehicleRegistrationNumber": "WP-AB-1234", "CurrentLatitude": 6.9271, "CurrentLongitude": 79.8612, "MaxDeliveryRadiusKm": 5.0}` | 200 OK | `{ "message": "Pending approval" }` | Returned `200 OK` with `{"message":"Pending approval"}` | Pass |
| TC-DRV-02 | POST | Duplicate application | User already submitted an application | `Authorization: Bearer <token>` | Valid application payload | 409 Conflict | `{ "message": "Driver profile already exists." }` | Returned `409 Conflict` with `"Driver profile already exists."` | Pass |
| TC-DRV-03 | POST | Missing license number | User is not already a driver | `Authorization: Bearer <token>` | `{"VehicleType": "Bike", "VehicleYear": 2022, "LicenseNumber": "", ...}` | 400 Bad Request | `{ "message": "License number is required." }` | Returned `400 Bad Request` with `"License number is required."` (Fixed from v1.0) | Pass |
| TC-DRV-07 | PUT | Admin rejects with reason & driver resubmits (`PUT /api/Driver/resubmit`) | Pending driver profile | `Authorization: Bearer <admin_token>` / `<driver_token>` | `{"Reason": "NIC back photo is blurry"}` then updated KYC payload | 200 OK | Status `Rejected` with reason -> resubmits to `Pending` (`rejectionReason: null`) | Verified via `FT-041`: rejection stored reason; resubmit reset status to `Pending` | Pass |
| TC-DRV-08 | PUT | Driver Tier-2 compliance edit blocked during active delivery | Approved driver currently assigned an active delivery | `Authorization: Bearer <driver_token>` | Changed `LicenseNumber` / `VehicleRegistrationNumber` vs. operational phone/radius edit | 400 Bad Request (Tier-2) / 200 OK (Tier-1) | Compliance edit blocked mentioning active delivery; operational edit succeeds | Verified via `FT-048`: Tier-2 returned `400 Bad Request`, Tier-1 returned `200 OK` | Pass |

#### 6.2. Admin Approval & Active Delivery Lifecycle
| Test Case ID | HTTP Method | Test Scenario | Preconditions | Request Headers | Request Body | Expected Status | Expected Response | Actual Result | Status |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| TC-DRV-04 | PUT | Approve pending driver | Valid driver ID, Admin Role | `Authorization: Bearer <admin_token>` | None | 200 OK | Updated driver DTO with `status: "Approved"`, `isApproved: true` | Returned `200 OK` with `status: "Approved"` | Pass |
| TC-DRV-05 | PUT | Unauthorized approval attempt | User without Admin Role | `Authorization: Bearer <user_token>` | None | 403 Forbidden | Forbidden | Returned `403 Forbidden` | Pass |
| TC-DRV-06 | PUT | Approve non-existent driver | Random GUID, Admin Role | `Authorization: Bearer <admin_token>` | None | 404 Not Found | `{ "message": "Driver profile not found." }` | Returned `404 Not Found` with `"Driver profile not found."` | Pass |
| TC-DRV-09 | GET / PUT | Active delivery navigation lifecycle (`active-delivery`, `requests/pending`, `accept`, `location`) | Approved driver with pending delivery request | `Authorization: Bearer <driver_token>` | GPS update `{"Latitude": 6.9275, "Longitude": 79.8610}` | 200 OK | Transitions `Standby` -> `PickupFromSeller` (Step 1) -> `DeliverToBuyer` (Step 2) -> `Standby` after QR completion | Verified via `FT-047`: all phases, fallback store GPS coordinates, and distance recalculations succeeded with `200 OK` | Pass |

---

## 7. Product Reviews and Ratings

This module enforces verified-purchase reviews (buyers may only review produce from a completed/delivered/picked-up order, once per product, and sellers cannot review their own produce), recalculates `averageRating` and `reviewCount`, and allows admins to moderate reviews.

### Identified Endpoints
- `POST /api/produce/{produceId}/reviews` — Submits a verified-purchase rating (`1–5`) and comment.
- `GET /api/produce/{produceId}/reviews` — Retrieves all reviews for a produce item (`[AllowAnonymous]`).
- `DELETE /api/produce/{produceId}/reviews/{reviewId}` — *(Admin)* Deletes a review and recalculates product rating.

### Test Cases
| Test Case ID | HTTP Method | Test Scenario | Preconditions | Request Headers | Request Body | Expected Status | Expected Response | Actual Result | Status |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| TC-REV-01 | POST | Submit verified purchase review | Buyer has a `Completed` order containing `produceId` | `Authorization: Bearer <buyer_token>` | `{"Rating": 5, "Comment": "Super fresh and sweet mangoes!"}` | 200 OK | Created `ReviewResponseDto` with `rating: 5` | Returned `200 OK`, `rating: 5`, and recalculated average rating | Pass |
| TC-REV-02 | POST | Reject review without verified purchase | User has not purchased `produceId` | `Authorization: Bearer <user_token>` | `{"Rating": 4, "Comment": "Never bought it"}` | 409 Conflict | `{ "message": "You can only review produce from a completed order." }` | Returned `409 Conflict` with exact verified-purchase error | Pass |
| TC-REV-03 | POST | Reject out-of-range rating score | Valid produce ID | `Authorization: Bearer <buyer_token>` | `{"Rating": 6, "Comment": "Invalid"}` | 400 Bad Request | `{ "message": "Rating must be between 1 and 5." }` | Returned `400 Bad Request` with `"Rating must be between 1 and 5."` | Pass |
| TC-REV-04 | GET | Fetch public produce reviews | Produce has at least 1 review (`[AllowAnonymous]`) | None | None | 200 OK | Array of `ReviewResponseDto` | Returned `200 OK` with review array | Pass |
| TC-REV-05 | DELETE | Admin deletes review | Valid `produceId` & `reviewId`, Admin Role | `Authorization: Bearer <admin_token>` | None | 200 OK | `{ "message": "Review deleted successfully." }` | Returned `200 OK` with `"Review deleted successfully."` | Pass |

---

## 8. Customer Support Ticketing

This module provides end-to-end support ticket submission for buyers, sellers, and drivers, along with admin triage/reply and user ticket closure.

### Identified Endpoints
- `POST /api/Support/tickets` — Creates a new support ticket (`Open` status).
- `GET /api/Support/tickets/my` — Retrieves the authenticated user's support tickets.
- `PUT /api/Support/tickets/{id}/close` — Closes a ticket owned by the authenticated user.
- `GET /api/Admin/support-tickets?status=&category=&priority=` — *(Admin)* Lists and filters all support tickets.
- `PUT /api/Admin/support-tickets/{id}` — *(Admin)* Updates ticket status, priority, and `adminReply`.

### Test Cases
| Test Case ID | HTTP Method | Test Scenario | Preconditions | Request Headers | Request Body | Expected Status | Expected Response | Actual Result | Status |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| TC-SUP-01 | POST | Create valid support ticket | Authenticated user | `Authorization: Bearer <token>` | `{"Category": "OrderIssue", "Priority": "High", "Title": "Late delivery inquiry", "Description": "Order has been searching for a driver for over 15 minutes."}` | 200 OK | Created ticket with `status: "Open"` | Returned `200 OK` with `status: "Open"` | Pass |
| TC-SUP-02 | POST | Create ticket with empty title/description | Authenticated user | `Authorization: Bearer <token>` | `{"Category": "Bug", "Title": "", "Description": ""}` | 400 Bad Request | `{ "message": "Ticket title is required." }` | Returned `400 Bad Request` with `"Ticket title is required."` | Pass |
| TC-SUP-03 | GET | Fetch authenticated user's tickets | User has created at least 1 ticket | `Authorization: Bearer <token>` | None | 200 OK | Array of user's `SupportTicketResponseDto` | Returned `200 OK` with ticket list | Pass |
| TC-SUP-04 | GET / PUT | Admin filters tickets and posts reply | Open ticket exists, Admin Role | `Authorization: Bearer <admin_token>` | `{"Status": "InReview", "AdminReply": "We have assigned a nearby rider to assist."}` | 200 OK | Filtered list & updated ticket with `adminReply` | Returned `200 OK` on list and `200 OK` on update | Pass |
| TC-SUP-05 | PUT | User closes own ticket | Ticket belongs to user | `Authorization: Bearer <token>` | None | 200 OK | Ticket with `status: "Closed"` and `resolvedAt` timestamp | Returned `200 OK` with `status: "Closed"` | Pass |

---

## 9. Media Uploads and KYC Access Control

This module handles secure image uploads (`<= 2 MB`, `jpg`/`png`/`webp`), automatic WebP transcoding, reverse-proxy `X-Forwarded-Proto: https` URL preservation, Admin-only shop banner upload protection, and strict owner/Admin access control over Driver NIC KYC documents.

### Identified Endpoints
- `POST /api/Uploads/images` — Multipart upload (`file`, `purpose`) converting images to `.webp`.
- `GET /uploads/{folder}/{uid}/{file}` — Static media serving with protected KYC middleware for `/uploads/driver/nic_front/*` and `/uploads/driver/nic_back/*`.

### Test Cases
| Test Case ID | HTTP Method | Test Scenario | Preconditions | Request Headers | Request Body | Expected Status | Expected Response | Actual Result | Status |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| TC-UPL-01 | POST | Upload valid product image with forwarded HTTPS headers | Authenticated user | `Authorization: Bearer <token>`, `X-Forwarded-Proto: https`, `X-Forwarded-Host: api.surplify.dpdns.org` | Multipart: `file=fresh.png`, `purpose=product` | 200 OK | `{ "url": "https://api.surplify.dpdns.org/uploads/produce/main/...", "purpose": "product", ... }` | Verified via `FT-036`: returned `200 OK` with HTTPS `.webp` URL | Pass |
| TC-UPL-02 | POST | Non-admin attempts `shopBanner` upload | Non-admin authenticated user | `Authorization: Bearer <user_token>` | Multipart: `file=banner.png`, `purpose=shopBanner` | 403 Forbidden | `{ "message": "Only administrators can upload shop banners." }` | Verified via `FT-036`: returned `403 Forbidden` | Pass |
| TC-UPL-03 | POST | Upload with invalid `purpose` parameter | Authenticated user | `Authorization: Bearer <token>` | Multipart: `file=test.png`, `purpose=unknownPurpose` | 400 Bad Request | `{ "message": "Invalid upload purpose." }` | Returned `400 Bad Request` with `"Invalid upload purpose."` | Pass |
| TC-UPL-04 | GET | Driver NIC KYC document isolation vs. public product image | Driver NIC image & product image exist on disk | Anon / Stranger / Owner / Admin | None | Product: `200`; NIC: `401` (anon), `403` (stranger), `200` (owner & Admin) | Public produce image served anonymously; NIC restricted strictly to owner or Admin | Verified via `FT-035`: all 5 authorization assertions passed | Pass |

---

## 10. Admin Governance, Analytics, Banners & Delivery Tariff

This module provides administrative oversight across users, orders, dispute resolution, rescued-produce sustainability analytics, community supply-reallocation recommendations, promotional shop banner CRUD, and runtime delivery tariff configuration.

### Identified Endpoints
- `GET /api/Admin` — Lists all platform users.
- `PUT /api/Admin/suspend/{id}` / `PUT /api/Admin/activate/{id}` — Suspends or reactivates a user account (blocks self-suspension).
- `GET /api/Admin/dashboard-summary?days={days}` — Aggregated KPIs (rescued produce kg, disputed orders, revenue).
- `GET /api/Admin/community-analytics?days={days}` — Dynamic regional supply-reallocation recommendations & support priorities.
- `GET /api/Admin/orders` & `PUT /api/Admin/orders/{id}/resolve-dispute` — Order inspection and dispute resolution (`CancelAndRestoreStock`, etc.).
- `GET /api/Admin/produce` / `GET /api/Admin/reviews` — Platform moderation feeds.
- `GET/POST/PUT/DELETE /api/Admin/shop-banners` — Shop banner lifecycle management.
- `GET/PUT /api/Admin/delivery-fee-config` — Inspect and update dynamic distance-based delivery fee tariff (`BaseFee`, `PerKmRate`, `MinimumFee`, `MaximumFee`).

### Test Cases
| Test Case ID | HTTP Method | Test Scenario | Preconditions | Request Headers | Request Body | Expected Status | Expected Response | Actual Result | Status |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| TC-ADM-01 | GET | Fetch dashboard summary (`7d`/`90d`) & community analytics (`30d`) | Completed orders and regional supply imbalance exist | `Authorization: Bearer <admin_token>` | None | 200 OK | Period-filtered `rescuedProduceKg`, `productionRecommendations` (`"Reallocate Surplus"`), and `supportPriorities` | Verified via `FT-046`: `7d=10 kg`, `90d=25 kg`, dynamic Kandy/Colombo reallocation signal emitted | Pass |
| TC-ADM-02 | PUT | Suspend & reactivate user account | Valid user GUID, Admin Role | `Authorization: Bearer <admin_token>` | None | 200 OK | `{ "message": "User suspended." }` / `{ "message": "User activated." }` | Returned `200 OK` for both suspend and activate | Pass |
| TC-ADM-03 | PUT | Resolve disputed order with stock restoration | Order flagged `requiresAdminReview: true` | `Authorization: Bearer <admin_token>` | `{"Action": "CancelAndRestoreStock", "ResolutionNote": "Cancelled per buyer request after bike breakdown"}` | 200 OK | `requiresAdminReview: false`, `status: "Cancelled"`, stock restored | Verified via `FT-042`: returned `200 OK`, order cancelled, stock restored (`5 -> 7`) | Pass |
| TC-ADM-04 | POST / PUT / DELETE | Shop banner CRUD (`shop-banners`) | Admin Role | `Authorization: Bearer <admin_token>` | `{"Title": "Monsoon Fresh Deals", "Subtitle": "...", "ImageUrl": "/uploads/shop/banner/monsoon.webp", "SortOrder": 2, "IsActive": true}` | 200 OK | Created, updated, and deleted (`"Shop banner deleted."`) | Returned `200 OK` for Create, Update, and Delete | Pass |
| TC-ADM-05 | GET / PUT | Delivery fee tariff validation & live update | Admin Role | `Authorization: Bearer <admin_token>` | Invalid (`BaseFee: 100, MinimumFee: 60`) vs. Valid Fuel Boost (`60 / 40 / 90 / 500`) | 400 Bad Request (invalid) / 200 OK (valid) | Guardrail rejects `MinimumFee < BaseFee`; valid update sets `activePreset: "fuel_boost"` | Verified via `FT-043`: invalid tariff returned `400 Bad Request`; valid tariff returned `200 OK` (`fuel_boost`) | Pass |

---

## 11. Machine Learning Intelligence, Agentic Recommendations & System Health

This module integrates the .NET 9 backend with the live Python FastAPI Machine Learning microservice (`http://localhost:8000`) serving four trained models (Price Recommendation, Food Demand Classification, Spoilage Risk Prediction, and Surplus Detection), plus the `DemandCoordinationAgent` endpoint and system health/security probes.

### Identified Endpoints
- `POST /api/ml/price/predict` — Recommends fair LKR surplus price (with 5-minute in-memory caching).
- `POST /api/ml/demand/predict` — Classifies expected demand (`High`, `Medium`, `Low`).
- `POST /api/ml/spoilage/predict` — Predicts produce spoilage risk & Arrhenius freshness ratio.
- `POST /api/ml/surplus/detect` — Detects surplus probability from supply-chain parameters.
- `POST /api/Recommendation` — Runs `DemandCoordinationAgent` to emit prioritized marketplace actions (`Critical`, `Medium`, `Low`) with graceful fallback.
- `GET /api/Health` — Public liveness endpoint (`[AllowAnonymous]`).

### Test Cases
| Test Case ID | HTTP Method | Test Scenario | Preconditions | Request Headers | Request Body | Expected Status | Expected Response | Actual Result | Status |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| TC-ML-01 | POST | Predict fair surplus price | FastAPI ML service running on `:8000` | `Authorization: Bearer <token>` | `{"item_name": "Tomato", "prev_price": 320, "stock_quantity": 15, "days_to_expiry": 2, "rolling_avg_7": 310, "month": 12, "day_of_week": 3}` | 200 OK | JSON with `predicted_price_lkr`, `recommended_price_range`, `season`, `model_name` | Returned `200 OK`: `predicted_price_lkr: 270.9`, range `252.02–289.78 LKR`, `Linear Regression` (`7.49 ms`) | Pass |
| TC-ML-02 | POST | Price prediction with missing item name | Authenticated user | `Authorization: Bearer <token>` | `{"item_name": ""}` | 400 Bad Request | `{ "message": "Item name is required for price prediction." }` | Returned `400 Bad Request` with `"Item name is required for price prediction."` | Pass |
| TC-ML-03 | POST | Predict produce demand class | FastAPI ML service running on `:8000` | `Authorization: Bearer <token>` | `{"meal_id": 1885, "center_id": 55, "week": 12, "checkout_price": 178.5, "base_price": 195.0, "emailer_for_promotion": 1, "homepage_featured": 0}` | 200 OK | JSON with `demand_class`, `probabilities`, `model_name` | Returned `200 OK`: `demand_class: "Medium"`, `LightGBM` (`12.01 ms`) | Pass |
| TC-ML-04 | POST | Predict produce spoilage risk | FastAPI ML service running on `:8000` | `Authorization: Bearer <token>` | `{"product_name": "Tomato", "days_since_harvest": 4, "storage_temp_c": 28.0, "humidity_pct": 85.0, "co2_ppm": 800, "light_lux": 200, "packaging_type": "crate", "transport_type": "three_wheeler", "transport_hours": 2.0, "physical_damage": 0.2, "initial_quality": 4, "harvest_month": 12}` | 200 OK | JSON with `spoilage_risk`, `freshness_ratio`, `arrhenius_factor`, `shelf_life_days` | Returned `200 OK`: `spoilage_risk: "High"`, `freshness_ratio: 0.429`, `XGBoost` (`10.76 ms`) | Pass |
| TC-ML-05 | POST | Detect surplus risk | FastAPI ML service running on `:8000` | `Authorization: Bearer <token>` | `{"order_quantity": 25, "product_price": 120.5, "profit_per_order": -15.0, "discount_rate": 0.35, "shipping_days": 2, "category": "Vegetables", "region": "South Asia", "delivery_status": "Advance shipping"}` | 200 OK | JSON with `surplus_detected`, `label`, `surplus_probability`, `confidence` | Returned `200 OK`: `surplus_detected: true`, `surplus_probability: 0.965`, `Random Forest` (`100.51 ms`) | Pass |
| TC-ML-06 | POST | Agentic demand coordination recommendation | Authenticated user | `Authorization: Bearer <token>` | `{"ProduceType": "Tomato", "Quantity": 30, "DaysToExpiry": 1, "Location": "Colombo"}` | 200 OK | `{ "recommendedAction": "...", "priorityLevel": "Critical / Medium / Low" }` | Returned `200 OK`: `{"recommendedAction":"Send urgent alerts to nearby consumers","priorityLevel":"Critical"}` | Pass |
| TC-SYS-01 | GET | System health check & security headers (`GET /api/Health`) | Backend API running | None | None | 200 OK | `"Service is running"` + `X-Content-Type-Options: nosniff`, `X-Frame-Options: DENY` | Returned `200 OK` (`"Service is running"`) with all baseline security headers (verified in test suite and live on `:8080`) | Pass |
