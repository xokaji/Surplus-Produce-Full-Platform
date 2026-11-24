import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:surplify/core/config/map_tile_config.dart';
import 'package:surplify/core/network/api_error_formatter.dart';
import 'package:surplify/core/ui/dashboard_mode_switcher.dart';
import 'package:surplify/core/ui/order_qr_widgets.dart';
import 'package:surplify/core/utils/currency_formatter.dart';
import 'package:surplify/features/auth/presentation/login_page.dart';
import 'package:surplify/features/driver/domain/driver_models.dart';
import 'package:surplify/features/driver/presentation/widgets/driver_active_trip_map.dart';
import 'package:surplify/features/marketplace/domain/marketplace_shop_banner.dart';
import 'package:surplify/features/marketplace/presentation/tabs/shop_tab.dart';
import 'package:surplify/features/marketplace/presentation/widgets/shop_banner_carousel.dart';
import 'package:surplify/features/seller/src/application/seller_dashboard_store.dart';
import 'package:surplify/features/seller/src/domain/seller_models.dart';
import 'package:surplify/features/seller/src/presentation/tabs/seller_garbage_tab.dart';
import 'package:surplify/features/seller/src/presentation/tabs/seller_inventory_tab.dart';
import 'package:surplify/features/support/data/support_repository.dart';
import 'package:surplify/features/support/presentation/widgets/support_center_section_card.dart';

void main() {
  group('CurrencyFormatter Tests', () {
    test('formats positive amounts with LKR prefix and comma separators', () {
      expect(CurrencyFormatter.lkr(1250), 'LKR 1,250');
      expect(CurrencyFormatter.lkr(1000000), 'LKR 1,000,000');
      expect(CurrencyFormatter.lkr(45.5, decimals: 2), 'LKR 45.50');
    });

    test('formats zero and negative amounts accurately', () {
      expect(CurrencyFormatter.lkr(0), 'LKR 0');
      expect(CurrencyFormatter.lkr(-500), '-LKR 500');
    });
  });

  group('ApiErrorFormatter Tests', () {
    test('safely formats Cloudflare HTML 502/530 error string without crash', () {
      final dioException = DioException(
        requestOptions: RequestOptions(path: '/api/orders'),
        response: Response(
          requestOptions: RequestOptions(path: '/api/orders'),
          statusCode: 502,
          data: '<!DOCTYPE html><html><head><title>502 Bad Gateway Cloudflare</title></head></html>',
        ),
      );

      final message = ApiErrorFormatter.format(dioException);
      expect(message, 'Service is temporarily unavailable. Please try again shortly.');
    });

    test('handles ACCOUNT_SUSPENDED 403 response', () {
      final dioException = DioException(
        requestOptions: RequestOptions(path: '/api/orders'),
        response: Response(
          requestOptions: RequestOptions(path: '/api/orders'),
          statusCode: 403,
          data: {'code': 'ACCOUNT_SUSPENDED', 'message': 'Account suspended'},
        ),
      );

      final message = ApiErrorFormatter.format(dioException);
      expect(message, 'Your account has been suspended. Please contact Surplify support.');
    });

    test('handles connection timeout error', () {
      final dioException = DioException(
        requestOptions: RequestOptions(path: '/api/orders'),
        type: DioExceptionType.connectionTimeout,
      );

      final message = ApiErrorFormatter.format(dioException);
      expect(message, 'Unable to reach Surplify servers. Check your internet connection and try again.');
    });
  });

  group('UI Smoke Test', () {
    testWidgets('renders basic branded elements cleanly', (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            appBar: AppBar(title: const Text('Surplify Marketplace')),
            body: Center(
              child: Text(CurrencyFormatter.lkr(350)),
            ),
          ),
        ),
      );

      expect(find.text('Surplify Marketplace'), findsOneWidget);
      expect(find.text('LKR 350'), findsOneWidget);
    });

    testWidgets('renders SupportCenterSectionCard for Buyer, Seller, and Driver roles', (WidgetTester tester) async {
      for (final role in SupportCenterRole.values) {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: SupportCenterSectionCard(
                  role: role,
                  initialTickets: const [
                    {'status': 'WaitingUser', 'adminReply': 'Checked by admin'},
                  ],
                ),
              ),
            ),
          ),
        );

        expect(find.text('Help & Support Center'), findsOneWidget);
        expect(find.text('New Ticket'), findsOneWidget);
        expect(find.text('1 Reply'), findsOneWidget);
        expect(find.text('My Tickets (1)'), findsOneWidget);
        final presets = SupportRepository.presetsForRole(role);
        expect(presets.length, 3);
        expect(find.text(presets.first.label), findsOneWidget);
      }
    });

    testWidgets(
      'Profile bottom nav destination opens role switcher on long-press and selects tab on tap',
      (WidgetTester tester) async {
        var selectedIndex = 0;

        await tester.pumpWidget(
          MaterialApp(
            home: StatefulBuilder(
              builder: (context, setState) {
                return Scaffold(
                  body: Center(child: Text('Tab $selectedIndex')),
                  bottomNavigationBar: NavigationBar(
                    selectedIndex: selectedIndex,
                    onDestinationSelected: (index) =>
                        setState(() => selectedIndex = index),
                    destinations: [
                      const NavigationDestination(
                        icon: Icon(Icons.storefront_outlined),
                        label: 'Shop',
                      ),
                      DashboardModeSwitcher.profileDestination(
                        context,
                        currentMode: DashboardMode.buyer,
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        );

        // Long-pressing Profile opens the Role Switcher bottom sheet without changing tab.
        await tester.longPress(find.text('Profile'));
        await tester.pumpAndSettle();

        expect(find.text('Switch Workspace Role'), findsOneWidget);
        expect(find.text('Buyer Workspace'), findsOneWidget);
        expect(find.text('Seller Hub'), findsOneWidget);
        expect(find.text('Driver Hub'), findsOneWidget);
        expect(selectedIndex, 0);

        // Close sheet by tapping the currently active Buyer Workspace option.
        await tester.tap(find.text('Buyer Workspace'));
        await tester.pumpAndSettle();
        expect(find.text('Switch Workspace Role'), findsNothing);

        // Normal tap selects the Profile tab without opening the sheet.
        await tester.tap(find.text('Profile'));
        await tester.pumpAndSettle();
        expect(selectedIndex, 1);
        expect(find.text('Tab 1'), findsOneWidget);
        expect(find.text('Switch Workspace Role'), findsNothing);
      },
    );

    testWidgets(
      'LoginPage shows validation toast directly above the Login button and clears on edit',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          const ProviderScope(
            child: MaterialApp(home: LoginPage()),
          ),
        );

        await tester.tap(find.text('Login'));
        await tester.pumpAndSettle();

        final toastFinder = find.byKey(const Key('login-anchored-toast'));
        final loginBtnFinder = find.text('Login');

        expect(toastFinder, findsOneWidget);
        expect(loginBtnFinder, findsOneWidget);
        expect(find.text('Check Your Credentials'), findsOneWidget);
        expect(find.text('Enter your email address.'), findsWidgets);

        final toastRect = tester.getRect(toastFinder);
        final loginBtnRect = tester.getRect(loginBtnFinder);
        expect(toastRect.bottom, lessThanOrEqualTo(loginBtnRect.top));

        // Typing into the email field dismisses the toast immediately.
        await tester.enterText(find.byType(TextFormField).first, 'invalid-email');
        await tester.pumpAndSettle();
        expect(toastFinder, findsNothing);

        // Submitting an invalid email shows clean validation without name@example.com.
        await tester.tap(find.text('Login'));
        await tester.pumpAndSettle();
        expect(find.text('Enter a valid email address.'), findsWidgets);
        expect(find.textContaining('name@example.com'), findsNothing);
      },
    );
  });

  group('SupportRepository Role & UUID Tests', () {
    test('validates UUIDs and resolves role presets and FAQs', () {
      expect(
        SupportRepository.isValidUuid('123e4567-e89b-12d3-a456-426614174000'),
        isTrue,
      );
      expect(SupportRepository.isValidUuid('not-a-uuid'), isFalse);
      expect(SupportRepository.isValidUuid(''), isFalse);

      expect(
        SupportCenterRole.fromRaw('Seller'),
        SupportCenterRole.seller,
      );
      expect(
        SupportCenterRole.fromRaw('driver'),
        SupportCenterRole.driver,
      );
      expect(
        SupportCenterRole.fromRaw('buyer'),
        SupportCenterRole.buyer,
      );

      for (final role in SupportCenterRole.values) {
        expect(SupportRepository.presetsForRole(role).length, 3);
        expect(SupportRepository.faqsForRole(role).length, 2);
      }
    });
  });

  group('Driver Live Delivery Map Tests', () {
    test('DriverOrder parses seller pickup & buyer drop-off coordinates and switches active target by phase', () {
      final assignedJson = <String, dynamic>{
        'id': '11111111-2222-3333-4444-555555555555',
        'sellerStoreName': 'Lotus Organic Farm',
        'sellerStreetAddress': '42 Galle Road',
        'sellerCity': 'Colombo 03',
        'sellerPhone': '+94779998877',
        'buyerName': 'Kasun Buyer',
        'buyerPhone': '+94771112233',
        'contactPhone': '+94771112233',
        'deliveryStreet': '18 Horton Place',
        'deliveryCity': 'Colombo 07',
        'deliveryDistrict': 'Colombo',
        'pickupLat': 6.9271,
        'pickupLng': 79.8612,
        'deliveryLat': 6.9147,
        'deliveryLng': 79.8778,
        'deliveryDistanceKm': 2.3,
        'deliveryFee': 180.0,
        'totalAmount': 1480.0,
        'deliveryStatus': 'Assigned',
        'createdAt': '2026-11-22T05:00:00Z',
        'items': [
          {
            'produceId': 'aaaa',
            'title': 'Organic Tomatoes',
            'quantity': 2,
            'unitPrice': 650,
            'lineTotal': 1300,
          },
        ],
      };

      final assignedOrder = DriverOrder.fromJson(assignedJson);
      expect(assignedOrder.isActiveDelivery, isTrue);
      expect(assignedOrder.isPickupPhase, isTrue);
      expect(assignedOrder.isDropoffPhase, isFalse);
      expect(assignedOrder.activeTargetName, 'Lotus Organic Farm');
      expect(assignedOrder.activeTargetAddress, '42 Galle Road, Colombo 03');
      expect(assignedOrder.activeTargetLat, closeTo(6.9271, 0.0001));
      expect(assignedOrder.activeTargetLng, closeTo(79.8612, 0.0001));
      expect(assignedOrder.activeTargetPhone, '+94779998877');
      expect(assignedOrder.items.length, 1);
      expect(assignedOrder.items.first.title, 'Organic Tomatoes');

      final pickedUpOrder = DriverOrder.fromJson({
        ...assignedJson,
        'deliveryStatus': 'PickedUp',
      });
      expect(pickedUpOrder.isActiveDelivery, isTrue);
      expect(pickedUpOrder.isPickupPhase, isFalse);
      expect(pickedUpOrder.isDropoffPhase, isTrue);
      expect(pickedUpOrder.activeTargetName, 'Kasun Buyer');
      expect(
        pickedUpOrder.activeTargetAddress,
        '18 Horton Place, Colombo 07, Colombo',
      );
      expect(pickedUpOrder.activeTargetLat, closeTo(6.9147, 0.0001));
      expect(pickedUpOrder.activeTargetLng, closeTo(79.8778, 0.0001));
      expect(pickedUpOrder.activeTargetPhone, '+94771112233');
    });

    testWidgets(
      'DriverActiveTripMap switches visibly from Seller Pickup to Buyer Drop-off after pickup',
      (WidgetTester tester) async {
        final profile = DriverProfile(
          id: 'driver-1',
          userId: 'user-1',
          applicantName: 'Saman Driver',
          applicantProfileImageUrl: null,
          vehicleType: DriverVehicleType.bike,
          vehicleYear: 2022,
          vehicleImageUrl: '',
          licenseNumber: 'B123456',
          nicFrontImageUrl: '',
          nicBackImageUrl: '',
          vehicleRegistrationNumber: 'WP-1234',
          isApproved: true,
          status: DriverApprovalStatus.approved,
          isAvailable: false,
          currentLatitude: 6.9310,
          currentLongitude: 79.8550,
          maxDeliveryRadiusKm: 5.0,
          rating: 4.9,
          completedDeliveriesCount: 12,
          createdAt: DateTime(2026, 1, 1),
        );

        final assignedOrder = DriverOrder(
          id: 'ord-001',
          sellerStoreName: 'Lotus Organic Farm',
          sellerStreetAddress: '42 Galle Road',
          sellerCity: 'Colombo 03',
          sellerPhone: '+94779998877',
          buyerName: 'Kasun Buyer',
          contactPhone: '+94771112233',
          deliveryStreet: '18 Horton Place',
          deliveryCity: 'Colombo 07',
          deliveryDistrict: 'Colombo',
          pickupLat: 6.9271,
          pickupLng: 79.8612,
          deliveryLat: 6.9147,
          deliveryLng: 79.8778,
          totalAmount: 1480,
          createdAt: DateTime(2026, 11, 22),
          deliveryStatus: DriverDeliveryStatus.assigned,
        );

        final pickedUpOrder = DriverOrder(
          id: 'ord-001',
          sellerStoreName: 'Lotus Organic Farm',
          sellerStreetAddress: '42 Galle Road',
          sellerCity: 'Colombo 03',
          sellerPhone: '+94779998877',
          buyerName: 'Kasun Buyer',
          contactPhone: '+94771112233',
          deliveryStreet: '18 Horton Place',
          deliveryCity: 'Colombo 07',
          deliveryDistrict: 'Colombo',
          pickupLat: 6.9271,
          pickupLng: 79.8612,
          deliveryLat: 6.9147,
          deliveryLng: 79.8778,
          totalAmount: 1480,
          createdAt: DateTime(2026, 11, 22),
          deliveryStatus: DriverDeliveryStatus.pickedUp,
        );

        DriverOrder? currentOrder = assignedOrder;
        late StateSetter setParentState;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: StatefulBuilder(
                  builder: (context, setState) {
                    setParentState = setState;
                    return DriverActiveTripMap(
                      profile: profile,
                      activeOrder: currentOrder,
                      driverLat: 6.9310,
                      driverLng: 79.8550,
                      skipRouteNetwork: true,
                      showTileLayer: false,
                    );
                  },
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        // Phase 1: Accepted -> Seller Pickup visible
        expect(find.text('STEP 1/2 • PICKUP AT SELLER'), findsOneWidget);
        expect(find.text('PICKUP • Lotus Organic Farm'), findsOneWidget);
        expect(find.text('Navigate to Seller'), findsOneWidget);
        expect(find.text('STEP 2/2 • DELIVER TO BUYER'), findsNothing);

        // Transition to Phase 2: PickedUp -> immediately switches to Buyer Drop-off
        setParentState(() {
          currentOrder = pickedUpOrder;
        });
        await tester.pump();

        expect(find.text('STEP 2/2 • DELIVER TO BUYER'), findsOneWidget);
        expect(find.text('DROP-OFF • Kasun Buyer'), findsOneWidget);
        expect(find.text('Navigate to Buyer'), findsOneWidget);
        expect(
          find.text('Order Picked Up — Heading to Buyer Drop-off'),
          findsOneWidget,
        );
        expect(find.text('STEP 1/2 • PICKUP AT SELLER'), findsNothing);

        // Let the 5-second transition banner timer settle cleanly
        await tester.pump(const Duration(seconds: 6));
      },
    );
  });

  group('Seller Inventory & Garbage Revamp Tests', () {
    testWidgets(
      'SellerInventoryTab renders live stock KPIs, filters cleanly, and stays usable when ML is offline',
      (WidgetTester tester) async {
        final store = SellerDashboardStore();
        final now = DateTime.now();
        store.products = [
          SellerProduct(
            id: 'prod-1',
            name: 'Organic Tomatoes',
            description: 'Fresh farm tomatoes',
            price: 320,
            stock: 4,
            category: 'Vegetables',
            expiryDate: now.add(const Duration(days: 1)),
            isActive: true,
          ),
          SellerProduct(
            id: 'prod-2',
            name: 'Red Carrots',
            description: 'Crisp carrots',
            price: 360,
            stock: 14,
            category: 'Vegetables',
            expiryDate: now.add(const Duration(days: 5)),
            isActive: true,
          ),
        ];
        store.demandErrorMessage = 'Demand outlook unavailable right now.';

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(body: SellerInventoryTab(store: store)),
          ),
        );
        await tester.pump();

        expect(find.text('Inventory & Demand'), findsNothing);
        expect(find.text('IN STOCK'), findsOneWidget);
        expect(find.text('LOW STOCK'), findsOneWidget);
        expect(find.text('EXPIRING'), findsOneWidget);
        expect(
          find.text(
            'AI outlook offline — live stock & price controls remain active.',
          ),
          findsOneWidget,
        );
        expect(find.text('Organic Tomatoes'), findsOneWidget);
        expect(find.text('Red Carrots'), findsOneWidget);

        // Filter to Low Stock (<= 5 units): only Organic Tomatoes should remain visible.
        await tester.tap(find.text('Low Stock (1)'));
        await tester.pump();
        expect(find.text('Organic Tomatoes'), findsOneWidget);
        expect(find.text('Red Carrots'), findsNothing);

        // Open Quick Price Adjustment sheet
        await tester.tap(find.text('Apply Discount'));
        await tester.pumpAndSettle();
        expect(find.text('Quick Price Adjustment'), findsOneWidget);
        expect(find.byIcon(Icons.auto_awesome_outlined), findsNothing);
        expect(find.byIcon(Icons.auto_graph_rounded), findsNothing);
      },
    );

    testWidgets(
      'SellerGarbageTab shows Zero Expired Stock empty state and confirmation/relist sheets when expired items exist',
      (WidgetTester tester) async {
        final emptyStore = SellerDashboardStore();
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(body: SellerGarbageTab(store: emptyStore)),
          ),
        );
        await tester.pump();
        expect(find.text('Zero Expired Stock'), findsOneWidget);

        final store = SellerDashboardStore();
        final yesterday = DateTime.now().subtract(const Duration(days: 2));
        store.products = [
          SellerProduct(
            id: 'exp-1',
            name: 'Ripe Papaya',
            description: 'Sweet papaya',
            price: 290,
            stock: 6,
            category: 'Fruits',
            expiryDate: yesterday,
            isActive: true,
          ),
        ];

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(body: SellerGarbageTab(store: store)),
          ),
        );
        await tester.pump();

        expect(find.text('Expired Stock & Cleanup'), findsNothing);
        expect(find.text('Ripe Papaya'), findsOneWidget);
        expect(find.text('-LKR 1740'), findsOneWidget);
        expect(find.text('Clear All Expired (1)'), findsOneWidget);

        // Tap Relist Fresh Batch -> opens bottom sheet with clean date selector and no hardcoded day slots
        await tester.tap(find.text('Relist Fresh Batch'));
        await tester.pumpAndSettle();
        expect(find.text('Publish Fresh Batch'), findsOneWidget);
        expect(find.byKey(const Key('relist-expiry-date-selector')), findsOneWidget);
        expect(find.text('+2 Days'), findsNothing);
        expect(find.text('+4 Days'), findsNothing);
        expect(find.text('+7 Days'), findsNothing);
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();

        // Tap Clear All -> opens confirmation modal instead of deleting immediately
        await tester.tap(find.text('Clear All Expired (1)'));
        await tester.pumpAndSettle();
        expect(find.text('Remove Expired Listing?'), findsOneWidget);
        expect(find.text('Remove Permanently'), findsOneWidget);
      },
    );
  });

  group('Buyer Shop Category Split Cards Tests', () {
    testWidgets(
      'ShopCategorySplitCard renders local studio art, live counts, and selection toggle without overflow on narrow screens',
      (WidgetTester tester) async {
        String? selected;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Center(
                child: SizedBox(
                  width: 320,
                  child: StatefulBuilder(
                    builder: (context, setState) {
                      return Row(
                        children: [
                          Expanded(
                            child: ShopCategorySplitCard(
                              category: 'Fruits',
                              label: 'Fruits',
                              itemCount: 9,
                              assetPath: 'assets/categories/fruits.jpg',
                              active: selected == 'Fruits',
                              onTap: () => setState(
                                () => selected =
                                    selected == 'Fruits' ? null : 'Fruits',
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: ShopCategorySplitCard(
                              category: 'Vegetables',
                              label: 'Vegetables',
                              itemCount: 14,
                              assetPath: 'assets/categories/vegetables.jpg',
                              active: selected == 'Vegetables',
                              onTap: () => setState(
                                () => selected = selected == 'Vegetables'
                                    ? null
                                    : 'Vegetables',
                              ),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Fruits'), findsOneWidget);
        expect(find.text('9 items'), findsOneWidget);
        expect(find.text('Vegetables'), findsOneWidget);
        expect(find.text('14 items'), findsOneWidget);
        expect(find.text('Browse'), findsNWidgets(2));
        expect(find.text('Selected'), findsNothing);

        await tester.tap(find.text('Fruits'));
        await tester.pumpAndSettle();
        expect(find.text('Selected'), findsOneWidget);
        expect(find.text('Browse'), findsOneWidget);

        await tester.tap(find.text('Fruits'));
        await tester.pumpAndSettle();
        expect(find.text('Selected'), findsNothing);
      },
    );
  });

  group('Map Tile & QR Scanner Regression Tests', () {
    test('MapTileConfig defaults to free zero-API-key OSM + Esri fallback', () {
      expect(MapTileConfig.primaryTileUrl, contains('openstreetmap.org'));
      expect(MapTileConfig.primaryTileUrl, isNot(contains('cartocdn.com')));
      expect(MapTileConfig.fallbackTileUrl, contains('arcgisonline.com'));
      expect(MapTileConfig.userAgentPackageName, 'com.surplify.surplify');
    });

    testWidgets(
      'OrderQrScannerSheet switches cleanly between QR Scan and 6-Char PIN modes and validates empty PIN',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: OrderQrScannerSheet(
                stage: OrderQrStage.buyerDelivery,
                orderCodeHint: '#A1234',
                enableLiveCamera: false,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Scan QR Pass'), findsOneWidget);
        expect(find.text('Enter 6-Char PIN'), findsOneWidget);
        expect(find.text('Scan Copied Pass'), findsOneWidget);

        await tester.tap(find.text('Enter 6-Char PIN'));
        await tester.pumpAndSettle();

        expect(find.text('Enter 6-Character Handoff Code'), findsOneWidget);
        await tester.tap(find.text('Verify & Complete Handoff'));
        await tester.pumpAndSettle();

        expect(
          find.text('Please enter the 6-character verification code.'),
          findsOneWidget,
        );
      },
    );

    test('DriverProfile.fromJson parses requiresReverification flag cleanly', () {
      final operational = DriverProfile.fromJson({
        'id': 'drv-1',
        'userId': 'usr-1',
        'applicantName': 'Saman',
        'vehicleType': 'Bike',
        'vehicleYear': 2021,
        'vehicleImageUrl': '/uploads/veh.jpg',
        'licenseNumber': 'B123456',
        'nicFrontImageUrl': '/uploads/front.jpg',
        'nicBackImageUrl': '/uploads/back.jpg',
        'vehicleRegistrationNumber': 'WP-AB-1234',
        'isApproved': true,
        'status': 'Approved',
        'isAvailable': true,
        'currentLatitude': 6.9,
        'currentLongitude': 79.8,
        'maxDeliveryRadiusKm': 4.0,
      });
      expect(operational.isApproved, isTrue);
      expect(operational.requiresReverification, isFalse);

      final complianceChanged = DriverProfile.fromJson({
        'id': 'drv-1',
        'userId': 'usr-1',
        'applicantName': 'Saman',
        'vehicleType': 'Car',
        'vehicleYear': 2023,
        'vehicleImageUrl': '/uploads/car.jpg',
        'licenseNumber': 'B999999',
        'nicFrontImageUrl': '/uploads/front.jpg',
        'nicBackImageUrl': '/uploads/back.jpg',
        'vehicleRegistrationNumber': 'WP-CA-9999',
        'isApproved': false,
        'status': 'Pending',
        'requiresReverification': true,
        'isAvailable': false,
        'currentLatitude': 6.9,
        'currentLongitude': 79.8,
        'maxDeliveryRadiusKm': 4.0,
      });
      expect(complianceChanged.isApproved, isFalse);
      expect(complianceChanged.status, DriverApprovalStatus.pending);
      expect(complianceChanged.requiresReverification, isTrue);
    });

    testWidgets(
      'ShopBannerCarousel renders Editorial Hero Spotlight for single & multiple Admin deals with NEW badge and whole-card tap without overflow on narrow screens',
      (WidgetTester tester) async {
        var tapCount = 0;
        final recentBanner = MarketplaceShopBanner(
          id: 'banner-new',
          title: 'Weekend Harvest Flash Sale',
          subtitle: 'Save up to 40% on freshly harvested tropical produce.',
          imageUrl: '',
          sortOrder: 0,
          createdAt: DateTime.now().toUtc().subtract(const Duration(hours: 2)),
        );
        final olderBanner = MarketplaceShopBanner(
          id: 'banner-old',
          title: 'Organic Upcountry Greens',
          subtitle: 'Direct from Kandy growers before sunset expiry.',
          imageUrl: '',
          sortOrder: 1,
          createdAt: DateTime.now().toUtc().subtract(const Duration(days: 10)),
        );

        // 1. Single banner -> full-width layout with Live Promo + NEW DEAL badge
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Center(
                child: SizedBox(
                  width: 320,
                  child: ShopBannerCarousel(
                    banners: [recentBanner],
                    liveDealCount: 6,
                    onShopDealsPressed: () => tapCount++,
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Featured Deals'), findsOneWidget);
        expect(find.text('Live Promo'), findsOneWidget);
        expect(find.text('NEW DEAL'), findsOneWidget);
        expect(find.text('Weekend Harvest Flash Sale'), findsOneWidget);
        expect(find.text('6 rescue deals live nearby'), findsOneWidget);
        expect(find.text('Explore Deals'), findsOneWidget);
        expect(find.text('1 / 1'), findsNothing);

        // Whole-card tap triggers callback
        await tester.tap(find.text('Weekend Harvest Flash Sale'));
        await tester.pumpAndSettle();
        expect(tapCount, 1);

        // 2. Multiple banners -> Active count + 1 / 2 counter pill
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Center(
                child: SizedBox(
                  width: 320,
                  child: ShopBannerCarousel(
                    banners: [recentBanner, olderBanner],
                    liveDealCount: 1,
                    onShopDealsPressed: () => tapCount++,
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('2 Active'), findsOneWidget);
        expect(find.text('1 / 2'), findsOneWidget);
        expect(find.text('FEATURED'), findsOneWidget);
        expect(find.text('1 rescue deal live nearby'), findsWidgets);
        expect(olderBanner.isNew, isFalse);
        expect(recentBanner.isNew, isTrue);
      },
    );
  });
}
