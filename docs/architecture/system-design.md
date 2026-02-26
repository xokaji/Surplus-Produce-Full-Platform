# Surplus Produce Platform — System Design (As-Built)

> Source of truth: current repo structure + backend controllers/services/entities + Flutter networking code.
> Date: 2026-02-25

## 1) What the system is
A hyper-local marketplace for surplus food/produce where a **single authenticated person** (Firebase user) can operate in two modes:
- **Buyer mode**: browse listings and interact as a consumer (in current backend: can add reviews).
- **Seller mode**: create a seller store profile, get approved by Admin, then manage produce listings.

The backend is a layered ASP.NET Core Web API using Firebase Authentication, EF Core, and PostgreSQL.

---

## 2) High-level architecture (components + trust boundaries)

### Runtime components
- **Flutter Mobile App** (frontend/user_app)
  - Firebase Auth login/registration
  - Sends `Authorization: Bearer <FirebaseIdToken>` on requests (Dio interceptor)
- **Web API** (backend/WebApi/SurplusPlatformApi)
  - Controllers → Application Services → Repositories → PostgreSQL
  - Firebase token verification happens in middleware before controllers
- **PostgreSQL**
  - Stores Users, SellerStores, Produces, Reviews
- **Firebase Auth** (external identity provider)
  - ID token verification
  - Optional custom claim `role=Admin` for admin endpoints
- **ML Service** (external HTTP service)
  - API calls via `IMlPredictionClient` from the recommendation agent

### Component diagram (Mermaid)
```mermaid
flowchart LR
  subgraph Mobile[Flutter Mobile App]
    UI[UI Screens]
    Dio[DioClient + AuthInterceptor]
    FirebaseSDK[Firebase Auth SDK]
  end

  subgraph API[ASP.NET Core Web API]
    MW[FirebaseAuthMiddleware]
    C[Controllers]
    S[Application Services]
    R[Repositories]
    Agent[DemandCoordinationAgent]
    MLC[IMlPredictionClient]
  end

  subgraph Data[PostgreSQL]
    DB[(SurplusDb)]
  end

  subgraph Ext[External Systems]
    Firebase[Firebase Auth]
    ML[ML Service (HTTP :8000)]
  end

  UI --> Dio
  Dio -->|Bearer Firebase ID Token| API
  FirebaseSDK --> Firebase

  API --> MW --> C --> S --> R --> DB
  C --> Agent --> MLC --> ML

  MW -->|VerifyIdToken| Firebase
```

---

## 3) Backend layering (how code is organized)

### Layers
- **API layer**: Controllers in `backend/WebApi/SurplusPlatformApi/src/API/Controllers`
- **Application layer**: Services + DTOs in `backend/WebApi/SurplusPlatformApi/src/Application`
- **Domain layer**: Entities + Enums in `backend/WebApi/SurplusPlatformApi/src/Domain`
- **Infrastructure layer**: EF `AppDbContext`, repository implementations, external ML client in `backend/WebApi/SurplusPlatformApi/src/Infrastructure`

### Authentication/Authorization model
- Incoming requests require `Authorization: Bearer <firebase-token>` for all API routes except `/health` and `/swagger`.
- Middleware verifies token using `FirebaseAdmin.Auth.FirebaseAuth.VerifyIdTokenAsync`.
- Middleware loads `User` from database by `FirebaseUid` (except registration endpoint) and attaches claims.
- Admin endpoints rely on `ClaimsPrincipal` role (`[Authorize(Roles = "Admin")]`).

---

## 4) Data model (domain entities + relationships)

### Entities
- `User`
  - `FirebaseUid`, profile info, `ProfileCompleted`, `IsSuspended`, `LastActiveMode`
- `SellerStore`
  - Store profile, business info, `Status` (`Pending/Approved/Rejected`)
  - **Constraint**: 1 store per user (unique index on `UserId`)
- `Produce`
  - Listing info, price, stock, expiry/harvest, images, `VisibilityStatus`
  - Rating fields (`AverageRating`, `ReviewCount`) are *derived* from reviews but stored for fast reads
- `Review`
  - Rating/comment for a produce by a user
  - **Constraint**: 1 review per (ProduceId, UserId)

### Domain relationship diagram (Mermaid class diagram)
```mermaid
classDiagram
  class User {
    +Guid Id
    +string FirebaseUid
    +string Name
    +string Email
    +string Phone
    +string AddressLine1
    +string City
    +string Country
    +string PostalCode
    +bool ProfileCompleted
    +bool IsSuspended
    +UserMode LastActiveMode
    +DateTime CreatedAt
  }

  class SellerStore {
    +Guid Id
    +Guid UserId
    +string StoreName
    +string StoreDescription
    +BusinessType BusinessType
    +string? NicNumber
    +string? BusinessRegistration
    +bool FoodSafetyAgreementAccepted
    +SellerStatus Status
    +DateTime CreatedAt
    +DateTime UpdatedAt
  }

  class Produce {
    +Guid Id
    +Guid SellerStoreId
    +string Title
    +string Description
    +ProduceCategory Category
    +decimal Price
    +UnitType Unit
    +double StockQuantity
    +DateTime ExpiryDate
    +bool IsOrganic
    +string MainImageUrl
    +string[] GalleryImageUrls
    +ProduceVisibilityStatus VisibilityStatus
    +decimal AverageRating
    +int ReviewCount
    +DateTime CreatedAt
    +DateTime UpdatedAt
  }

  class Review {
    +Guid Id
    +Guid ProduceId
    +Guid UserId
    +int Rating
    +string Comment
    +DateTime CreatedAt
  }

  class UserMode {
    <<enumeration>>
    Buyer
    Seller
  }

  class SellerStatus {
    <<enumeration>>
    Pending
    Approved
    Rejected
  }

  class ProduceVisibilityStatus {
    <<enumeration>>
    Draft
    Published
    OutOfStock
    Unpublished
  }

  class ProduceCategory {
    <<enumeration>>
    Vegetables
    Fruits
    Dairy
    Bakery
  }

  class UnitType {
    <<enumeration>>
    Kg
    G
    Litre
    Ml
    Piece
    Pack
  }

  class BusinessType {
    <<enumeration>>
    HomeFarmer
    HomeBaker
    DairySupplier
    GroceryReseller
  }

  User "1" --> "0..1" SellerStore : owns
  SellerStore "1" --> "0..*" Produce : lists
  Produce "1" --> "0..*" Review : has
  User "1" --> "0..*" Review : writes

  User --> UserMode
  SellerStore --> SellerStatus
  SellerStore --> BusinessType
  Produce --> ProduceVisibilityStatus
  Produce --> ProduceCategory
  Produce --> UnitType
```

### DB constraints (implemented in EF Core)
- SellerStore
  - Unique index on `UserId` (enforces one store per user)
- Review
  - Unique index on `(ProduceId, UserId)` (enforces one review per user per produce)

---

## 5) API surface (as-built endpoints)

> NOTE: `docs/api-contracts/openapi-contracts.yaml` is currently **out of sync** with the real controllers (it includes `/auth/verify`, `/interest`, nearby-produce queries, etc. which are not implemented in this backend).

### Health
- `GET /api/health`

### Users
- `GET /api/users/me`
  - Returns whether registration/profile completion is required and whether user has a seller store
- `POST /api/users/register`
  - Creates a `User` record (special-cased in middleware: allowed even if user not in DB)
- `PUT /api/users/complete-profile`

### Admin / user management
- `PUT /api/admin/switch-mode` (authenticated user)
- `GET /api/admin` (Admin)
- `PUT /api/admin/suspend/{id}` (Admin)
- `PUT /api/admin/activate/{id}` (Admin)

### Seller store
- `POST /api/seller/create-store`
- `GET /api/seller/my-store`
- `PUT /api/seller/my-store`
- `PUT /api/seller/my-store/resubmit`
- `GET /api/seller/stores?status=` (Admin)
- `PUT /api/seller/stores/{id}/approve` (Admin)
- `PUT /api/seller/stores/{id}/reject` (Admin)

### Produce
- `POST /api/produce` (Seller must have **approved** store)
- `GET /api/produce` (all produce)
- `GET /api/produce/{id}`
- `GET /api/produce/my` (Seller must have **approved** store)
- `PUT /api/produce/{id}` (must be owner)
- `DELETE /api/produce/{id}` (must be owner)

### Reviews
- `POST /api/produce/{produceId}/reviews`
- `GET /api/produce/{produceId}/reviews`

### Recommendations (Agent + ML)
- `POST /api/recommendation`
  - Calls `DemandCoordinationAgent` → `IMlPredictionClient` (HTTP)

---

## 6) Key business rules (important for diagrams)

### Registration gate
- A Firebase-authenticated user **must** register into the platform DB (`POST /api/users/register`) before using most endpoints.
- After registration, `/api/users/me` returns:
  - `profileCompleted`
  - `hasSellerStore`
  - `lastActiveMode`

### Seller store approval
- Users can create a store, but it starts as `Pending`.
- Only `Admin` can approve/reject.
- Only when `Status == Approved` can the seller:
  - create produce
  - list `GET /api/produce/my`
  - update/delete their produce

### Reviews
- Rating must be `1..5`.
- Seller cannot review their own produce.
- Only one review per produce per user.
- Adding a review updates `Produce.AverageRating` and `Produce.ReviewCount`.

---

## 7) Use case diagram (complete)

Because Mermaid doesn’t have a native UML use-case renderer everywhere, we model the use-cases as a clear actor-to-use-case graph.

```mermaid
flowchart LR
  %% Actors
  Guest([Guest / Unregistered Firebase User])
  Buyer([Buyer Mode User])
  Seller([Seller Mode User])
  Admin([Admin])
  ML([ML Service])

  %% Use cases
  UC_Login([Login via Firebase])
  UC_Register([Register in platform DB])
  UC_Me([Check current user status])
  UC_Profile([Complete profile])
  UC_Switch([Switch buyer/seller mode])

  UC_CreateStore([Create seller store])
  UC_UpdateStore([Update seller store])
  UC_Resubmit([Resubmit seller store])
  UC_Approve([Approve seller store])
  UC_Reject([Reject seller store])

  UC_AddProduce([Create produce listing])
  UC_ListMy([List my produce])
  UC_UpdateProduce([Update produce])
  UC_DeleteProduce([Delete produce])
  UC_ListAll([List all produce])
  UC_ViewProduce([View produce details])

  UC_AddReview([Add review])
  UC_GetReviews([List reviews for produce])

  UC_Recommend([Get recommendation])

  %% Actor links
  Guest --> UC_Login
  Guest --> UC_Me
  Guest --> UC_Register

  Buyer --> UC_Me
  Buyer --> UC_Profile
  Buyer --> UC_Switch
  Buyer --> UC_ListAll
  Buyer --> UC_ViewProduce
  Buyer --> UC_AddReview
  Buyer --> UC_GetReviews
  Buyer --> UC_Recommend

  Seller --> UC_Me
  Seller --> UC_Profile
  Seller --> UC_Switch
  Seller --> UC_CreateStore
  Seller --> UC_UpdateStore
  Seller --> UC_Resubmit
  Seller --> UC_AddProduce
  Seller --> UC_ListMy
  Seller --> UC_UpdateProduce
  Seller --> UC_DeleteProduce
  Seller --> UC_Recommend

  Admin --> UC_Approve
  Admin --> UC_Reject

  UC_Recommend --> ML
```

---

## 8) Sequence diagrams (critical flows)

### 8.1 Register + bootstrap user state
```mermaid
sequenceDiagram
  autonumber
  participant App as Flutter App
  participant FB as Firebase Auth
  participant API as Web API
  participant MW as FirebaseAuthMiddleware
  participant DB as PostgreSQL

  App->>FB: SignIn / CreateUser
  FB-->>App: Firebase ID Token

  App->>API: GET /api/users/me (Bearer token)
  API->>MW: Invoke middleware
  MW->>FB: VerifyIdToken(token)
  MW->>DB: Find User by FirebaseUid
  DB-->>MW: (null) user not found
  MW-->>API: 403 User not registered (or /me returns requiresRegistration)
  API-->>App: requiresRegistration = true

  App->>API: POST /api/users/register (Bearer token)
  API->>MW: Invoke middleware (special-case register)
  MW->>FB: VerifyIdToken(token)
  MW-->>API: Set ClaimsPrincipal (no DB lookup required)
  API->>DB: Insert User(FirebaseUid, Email, Name, Phone...)
  DB-->>API: Created
  API-->>App: 200 OK

  App->>API: GET /api/users/me
  API->>MW: Verify + attach platform user claims
  MW->>DB: Get user + sellerStores
  DB-->>MW: User
  API-->>App: requiresRegistration=false, profileCompleted, hasSellerStore, lastActiveMode
```

### 8.2 Create seller store (Pending)
```mermaid
sequenceDiagram
  autonumber
  participant App as Flutter App
  participant API as Web API
  participant MW as FirebaseAuthMiddleware
  participant S as SellerService
  participant UR as UserRepository
  participant SR as SellerStoreRepository
  participant DB as PostgreSQL

  App->>API: POST /api/seller/create-store
  API->>MW: Verify Firebase token + attach platform user
  MW->>DB: Load User by FirebaseUid
  DB-->>MW: User
  API->>S: CreateStoreAsync(firebaseUid, dto)
  S->>UR: GetByFirebaseUid(firebaseUid)
  UR->>DB: SELECT User
  DB-->>UR: User
  S->>SR: GetByUserId(user.Id)
  SR->>DB: SELECT SellerStore
  DB-->>SR: null (no store)
  S->>SR: AddAsync(store {Status=Pending})
  SR->>DB: INSERT SellerStore
  DB-->>SR: OK
  API-->>App: 200 OK (SellerStoreResponseDto)
```

### 8.3 Admin approves seller store
```mermaid
sequenceDiagram
  autonumber
  participant AdminUI as Admin UI (future/any client)
  participant API as Web API
  participant MW as FirebaseAuthMiddleware
  participant S as SellerService
  participant SR as SellerStoreRepository
  participant DB as PostgreSQL

  AdminUI->>API: PUT /api/seller/stores/{id}/approve (Bearer token with role=Admin)
  API->>MW: Verify token, read role claim
  MW-->>API: ClaimsPrincipal(role=Admin)
  API->>S: ApproveStoreAsync(id)
  S->>SR: GetByIdAsync(id)
  SR->>DB: SELECT SellerStore
  DB-->>SR: Store
  S->>SR: UpdateAsync(store.Status=Approved)
  SR->>DB: UPDATE SellerStore
  DB-->>SR: OK
  API-->>AdminUI: Approved store DTO
```

### 8.4 Seller adds produce (requires approved store)
```mermaid
sequenceDiagram
  autonumber
  participant App as Flutter App
  participant API as Web API
  participant MW as FirebaseAuthMiddleware
  participant PS as ProduceService
  participant UR as UserRepository
  participant SSR as SellerStoreRepository
  participant PR as ProduceRepository
  participant DB as PostgreSQL

  App->>API: POST /api/produce
  API->>MW: Verify token + attach user claims
  MW->>DB: Load User by FirebaseUid
  DB-->>MW: User
  API->>PS: AddProduceAsync(request, firebaseUid)
  PS->>UR: GetByFirebaseUid(firebaseUid)
  UR->>DB: SELECT User
  DB-->>UR: User
  PS->>SSR: GetByUserIdAsync(user.Id)
  SSR->>DB: SELECT SellerStore
  DB-->>SSR: Store(Status=Approved)
  PS->>PR: AddAsync(new Produce(...))
  PR->>DB: INSERT Produce
  DB-->>PR: OK
  API-->>App: 201 Created (ProduceResponseDto)

  Note over PS: If store not Approved => 403 "Seller store must be approved by admin"
```

### 8.5 Buyer adds a review (updates produce rating)
```mermaid
sequenceDiagram
  autonumber
  participant App as Flutter App
  participant API as Web API
  participant MW as FirebaseAuthMiddleware
  participant RS as ReviewService
  participant UR as UserRepository
  participant PR as ProduceRepository
  participant RR as ReviewRepository
  participant DB as PostgreSQL

  App->>API: POST /api/produce/{produceId}/reviews
  API->>MW: Verify token + attach user
  MW->>DB: Load User
  DB-->>MW: User
  API->>RS: AddReviewAsync(produceId, firebaseUid, request)
  RS->>UR: GetByFirebaseUid(firebaseUid)
  UR->>DB: SELECT User
  DB-->>UR: User
  RS->>PR: GetByIdAsync(produceId)
  PR->>DB: SELECT Produce + SellerStore
  DB-->>PR: Produce
  RS->>RR: GetByProduceAndUserAsync(produceId, user.Id)
  RR->>DB: SELECT Review
  DB-->>RR: null
  RS->>RR: AddAsync(review)
  RR->>DB: INSERT Review
  DB-->>RR: OK
  RS->>RR: GetByProduceIdAsync(produceId)
  RR->>DB: SELECT Reviews
  DB-->>RR: Reviews
  RS->>PR: UpdateAsync(produce.AverageRating, produce.ReviewCount)
  PR->>DB: UPDATE Produce
  DB-->>PR: OK
  API-->>App: 200 OK (ReviewResponseDto)

  Note over RS: Blocks self-review and duplicate review.
```

### 8.6 Recommendations (Agentic + ML)
```mermaid
sequenceDiagram
  autonumber
  participant App as Client
  participant API as Web API
  participant Agent as DemandCoordinationAgent
  participant ML as IMlPredictionClient
  participant Svc as ML Service (HTTP)

  App->>API: POST /api/recommendation
  API->>Agent: ExecuteAsync(AgentDecisionRequest)
  Agent->>ML: PredictDemandAsync(MlPredictionRequest)
  ML->>Svc: POST /api/predict-demand {produce_type, quantity, days_to_expiry, location}
  Svc-->>ML: {predicted_demand, confidence}
  ML-->>Agent: MlPredictionResponse
  Agent-->>API: AgentDecisionResponse (action + priority)
  API-->>App: 200 OK

  Note over API,Svc: Current repo ML service exposes /predict and returns Predicted_Sales; align endpoints/DTOs to enable real integration.
```

---

## 9) State diagrams (important for behavior)

### 9.1 SellerStore.Status lifecycle
```mermaid
stateDiagram-v2
  [*] --> Pending: CreateStore
  Pending --> Approved: Admin Approve
  Pending --> Rejected: Admin Reject
  Rejected --> Pending: Seller Resubmit
```

### 9.2 Produce.VisibilityStatus lifecycle (as domain enum)
```mermaid
stateDiagram-v2
  [*] --> Draft
  Draft --> Published
  Published --> OutOfStock
  OutOfStock --> Published
  Published --> Unpublished
  Unpublished --> Published
```

---

## 10) Application class diagram (layers + dependencies)
```mermaid
classDiagram
  direction LR

  class ProduceController
  class SellerController
  class UsersController
  class ReviewController
  class AdminController
  class RecommendationController

  class IProduceService
  class ISellerService
  class IUserService
  class IReviewService
  class IAdminService

  class ProduceService
  class SellerService
  class UserService
  class ReviewService
  class AdminService

  class IProduceRepository
  class ISellerStoreRepository
  class IUserRepository
  class IReviewRepository
  class IAdminRepository

  class ProduceRepository
  class SellerStoreRepository
  class UserRepository
  class ReviewRepository
  class AdminRepository

  class AppDbContext

  class DemandCoordinationAgent
  class IMlPredictionClient
  class MlPredictionClient

  ProduceController --> IProduceService
  SellerController --> ISellerService
  UsersController --> IUserService
  ReviewController --> IReviewService
  AdminController --> IAdminService
  RecommendationController --> DemandCoordinationAgent

  ProduceService ..|> IProduceService
  SellerService ..|> ISellerService
  UserService ..|> IUserService
  ReviewService ..|> IReviewService
  AdminService ..|> IAdminService

  ProduceService --> IProduceRepository
  ProduceService --> IUserRepository
  ProduceService --> ISellerStoreRepository

  SellerService --> IUserRepository
  SellerService --> ISellerStoreRepository

  ReviewService --> IReviewRepository
  ReviewService --> IProduceRepository
  ReviewService --> IUserRepository

  AdminService --> IAdminRepository

  ProduceRepository ..|> IProduceRepository
  SellerStoreRepository ..|> ISellerStoreRepository
  UserRepository ..|> IUserRepository
  ReviewRepository ..|> IReviewRepository
  AdminRepository ..|> IAdminRepository

  ProduceRepository --> AppDbContext
  SellerStoreRepository --> AppDbContext
  UserRepository --> AppDbContext
  ReviewRepository --> AppDbContext
  AdminRepository --> AppDbContext

  DemandCoordinationAgent --> IMlPredictionClient
  MlPredictionClient ..|> IMlPredictionClient
```

---

## 11) Important implementation mismatches to fix (so your diagrams + system align)

These are “important things” because they affect real integration/testing.

1) **OpenAPI spec mismatch**
- The contract in `docs/api-contracts/openapi-contracts.yaml` does not match the ASP.NET controllers.

2) **Flutter base URL + endpoint path mismatch (double `/api`)**
- Flutter `DioClient.baseUrl = http://localhost:5200/api`.
- Some calls use `'/api/produce/my'` and `'/api/produce/{id}'`, producing `.../api/api/produce/...`.

3) **ML integration mismatch**
- Backend expects ML endpoint `POST /api/predict-demand` returning `{predicted_demand, confidence}`.
- Current FastAPI service exposes `POST /predict` returning `{Predicted_Sales: ...}`.

---

## 12) What to put in your report (recommended structure)
- **System Overview**: problem + goals + actors
- **Architecture**: component diagram + security boundary (Firebase)
- **Data Model**: domain class diagram + constraints
- **Use Cases**: use case diagram + short textual specs
- **Detailed Behavior**: sequence diagrams for the 5–6 flows above
- **State**: store status + produce visibility status
