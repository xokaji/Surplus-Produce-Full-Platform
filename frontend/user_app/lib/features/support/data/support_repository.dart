import 'package:flutter/material.dart';
import '../../../core/network/dio_client.dart';

enum SupportCenterRole {
  buyer('buyer', 'Buyer Mode', Icons.shopping_bag_outlined, Color(0xFF1F7A4D)),
  seller('seller', 'Seller Mode', Icons.storefront_outlined, Color(0xFF0F766E)),
  driver(
    'driver',
    'Driver Mode',
    Icons.delivery_dining_outlined,
    Color(0xFF0284C7),
  );

  const SupportCenterRole(this.key, this.label, this.icon, this.accentColor);

  final String key;
  final String label;
  final IconData icon;
  final Color accentColor;

  static SupportCenterRole fromRaw(String? raw, {SupportCenterRole fallback = SupportCenterRole.buyer}) {
    final normalized = (raw ?? '').trim().toLowerCase();
    if (normalized.contains('seller')) return SupportCenterRole.seller;
    if (normalized.contains('driver')) return SupportCenterRole.driver;
    if (normalized.contains('buyer')) return SupportCenterRole.buyer;
    return fallback;
  }
}

class SupportPresetOption {
  const SupportPresetOption({
    required this.id,
    required this.role,
    required this.label,
    required this.subtitle,
    required this.category,
    required this.priority,
    required this.defaultTitle,
    required this.promptHint,
    required this.icon,
  });

  final String id;
  final SupportCenterRole role;
  final String label;
  final String subtitle;
  final int category;
  final int priority;
  final String defaultTitle;
  final String promptHint;
  final IconData icon;
}

class SupportFaqItem {
  const SupportFaqItem({
    required this.question,
    required this.answer,
  });

  final String question;
  final String answer;
}

class SupportOrderContextItem {
  const SupportOrderContextItem({
    required this.id,
    required this.shortCode,
    required this.summary,
    required this.statusLabel,
  });

  final String id;
  final String shortCode;
  final String summary;
  final String statusLabel;
}

class SupportRoleContextData {
  const SupportRoleContextData({
    required this.activeRole,
    this.orders = const [],
    this.storeId,
    this.storeName,
    this.driverProfileId,
    this.driverSummary,
  });

  final SupportCenterRole activeRole;
  final List<SupportOrderContextItem> orders;
  final String? storeId;
  final String? storeName;
  final String? driverProfileId;
  final String? driverSummary;
}

class SupportRepository {
  SupportRepository();

  static final RegExp _uuidRegex = RegExp(
    r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
  );

  static bool isValidUuid(String? value) {
    final trimmed = (value ?? '').trim();
    return trimmed.isNotEmpty && _uuidRegex.hasMatch(trimmed);
  }

  static List<SupportPresetOption> presetsForRole(SupportCenterRole role) {
    switch (role) {
      case SupportCenterRole.buyer:
        return const [
          SupportPresetOption(
            id: 'buyer_spoiled',
            role: SupportCenterRole.buyer,
            label: 'Spoiled / Wrong Produce',
            subtitle: 'Quality or item mismatch',
            category: 1, // Order Issue
            priority: 2, // High
            defaultTitle: 'Received produce quality / item mismatch',
            promptHint:
                'Describe which produce item had a quality or weight issue and attach a clear photo if available.',
            icon: Icons.eco_outlined,
          ),
          SupportPresetOption(
            id: 'buyer_driver',
            role: SupportCenterRole.buyer,
            label: 'Driver Delayed / No Rider',
            subtitle: 'Delivery or dispatch delay',
            category: 1, // Order Issue
            priority: 3, // Urgent
            defaultTitle: 'Delivery delayed or driver unreachable',
            promptHint:
                'Let us know how long the order has been waiting and whether you tried Retry Driver or Switch Pickup.',
            icon: Icons.delivery_dining_outlined,
          ),
          SupportPresetOption(
            id: 'buyer_payment',
            role: SupportCenterRole.buyer,
            label: 'Fee / Rescue Discount',
            subtitle: 'Billing or 50% rescue pricing',
            category: 2, // Payment
            priority: 1, // Medium
            defaultTitle: 'Delivery fee or rescue discount discrepancy',
            promptHint:
                'Explain the expected price/delivery fee vs. the checkout total shown on your order.',
            icon: Icons.payments_outlined,
          ),
        ];
      case SupportCenterRole.seller:
        return const [
          SupportPresetOption(
            id: 'seller_pickup',
            role: SupportCenterRole.seller,
            label: 'Driver Didn\'t Pick Up',
            subtitle: 'Assigned rider delayed',
            category: 1, // Order Issue
            priority: 3, // Urgent
            defaultTitle: 'Assigned driver has not arrived for store pickup',
            promptHint:
                'Share when the order was accepted and whether the assigned driver responded to your phone call.',
            icon: Icons.local_shipping_outlined,
          ),
          SupportPresetOption(
            id: 'seller_kyc',
            role: SupportCenterRole.seller,
            label: 'Store Verification Help',
            subtitle: 'Approval & Food Safety check',
            category: 4, // Account
            priority: 2, // High
            defaultTitle: 'Seller store verification / approval assistance',
            promptHint:
                'Provide details about your store application, registration number, or Food Safety verification.',
            icon: Icons.verified_user_outlined,
          ),
          SupportPresetOption(
            id: 'seller_ai',
            role: SupportCenterRole.seller,
            label: 'AI Price / Spoilage Alert',
            subtitle: 'ML recommendation feedback',
            category: 0, // Bug
            priority: 0, // Low
            defaultTitle: 'Feedback on AI price or spoilage recommendation',
            promptHint:
                'Tell us which crop you listed and how the recommended price or freshness risk differed from local market conditions.',
            icon: Icons.auto_graph_outlined,
          ),
        ];
      case SupportCenterRole.driver:
        return const [
          SupportPresetOption(
            id: 'driver_kyc',
            role: SupportCenterRole.driver,
            label: 'KYC / NIC Appeal',
            subtitle: 'Document or vehicle review',
            category: 4, // Account
            priority: 2, // High
            defaultTitle: 'Driver KYC / NIC verification review request',
            promptHint:
                'Explain what was updated on your NIC front/back, driving licence, or vehicle registration photo.',
            icon: Icons.badge_outlined,
          ),
          SupportPresetOption(
            id: 'driver_breakdown',
            role: SupportCenterRole.driver,
            label: 'Breakdown After Pickup',
            subtitle: 'Urgent active delivery help',
            category: 1, // Order Issue
            priority: 3, // Urgent
            defaultTitle: 'Vehicle breakdown during active produce delivery',
            promptHint:
                'State your current location and whether you already picked up the produce so Admin can assist the buyer and seller.',
            icon: Icons.build_circle_outlined,
          ),
          SupportPresetOption(
            id: 'driver_unreachable',
            role: SupportCenterRole.driver,
            label: 'Buyer Unreachable',
            subtitle: 'No answer at drop-off pin',
            category: 1, // Order Issue
            priority: 3, // Urgent
            defaultTitle: 'Buyer unreachable at delivery drop-off location',
            promptHint:
                'Confirm how many times you called the buyer contact phone and how long you waited at the GPS pin.',
            icon: Icons.phone_missed_outlined,
          ),
        ];
    }
  }

  static List<SupportFaqItem> faqsForRole(SupportCenterRole role) {
    switch (role) {
      case SupportCenterRole.buyer:
        return const [
          SupportFaqItem(
            question: 'How does the 50% Near-Expiry Rescue discount work?',
            answer:
                'Produce lots within 36 hours of expiry automatically receive up to a 50% rescue discount in the shop feed and at checkout to prevent household food waste.',
          ),
          SupportFaqItem(
            question: 'What if no nearby driver accepts within 60 seconds?',
            answer:
                'The 60-second delivery broadcast expires automatically and unlocks "Retry Driver" and "Switch Pickup (No Delivery Fee)" directly on your Orders tab.',
          ),
        ];
      case SupportCenterRole.seller:
        return const [
          SupportFaqItem(
            question: 'When does driver dispatch start (Accept vs. Ready for Pickup)?',
            answer:
                'For Home Delivery orders, tapping "Accept" immediately broadcasts a 60-second offer to approved riders within 5 km. "Ready for Pickup" appears only for Store Pickup orders.',
          ),
          SupportFaqItem(
            question: 'How do I get my store verified faster?',
            answer:
                'Ensure your store address, contact phone, and Food Safety agreement are complete. You can attach supporting store photos in a Store Verification ticket.',
          ),
        ];
      case SupportCenterRole.driver:
        return const [
          SupportFaqItem(
            question: 'Why was my Driver KYC application rejected?',
            answer:
                'Check the rejection reason banner on your Driver Hub. Most rejections happen when NIC numbers or vehicle plates are blurry—re-upload clear photos and tap Resubmit.',
          ),
          SupportFaqItem(
            question: 'What happens if I cancel before vs. after pickup?',
            answer:
                'Cancelling before pickup automatically re-broadcasts the order to other nearby drivers. Cancelling after pickup flags the order for Admin Dispute review.',
          ),
        ];
    }
  }

  Future<void> createTicket({
    required int category,
    required int priority,
    required String title,
    required String description,
    String? attachmentUrl,
    String? relatedOrderId,
    String? relatedStoreId,
    String? relatedDriverProfileId,
  }) async {
    final payload = <String, dynamic>{
      'category': category,
      'priority': priority,
      'title': title.trim(),
      'description': description.trim(),
    };

    if (attachmentUrl != null && attachmentUrl.trim().isNotEmpty) {
      payload['attachmentUrl'] = attachmentUrl.trim();
    }
    if (isValidUuid(relatedOrderId)) {
      payload['relatedOrderId'] = relatedOrderId!.trim();
    }
    if (isValidUuid(relatedStoreId)) {
      payload['relatedStoreId'] = relatedStoreId!.trim();
    }
    if (isValidUuid(relatedDriverProfileId)) {
      payload['relatedDriverProfileId'] = relatedDriverProfileId!.trim();
    }

    await DioClient.instance.post('/support/tickets', data: payload);
  }

  Future<void> closeTicket(String ticketId) async {
    await DioClient.instance.put('/support/tickets/${ticketId.trim()}/close');
  }

  Future<List<Map<String, dynamic>>> getMyTickets() async {
    final response = await DioClient.instance.get('/support/tickets/my');
    final data = response.data;

    if (data is List) {
      return data
          .whereType<Map>()
          .map((e) => e.cast<String, dynamic>())
          .toList();
    }

    if (data is Map<String, dynamic>) {
      final nested =
          data['data'] ?? data['items'] ?? data['results'] ?? data['tickets'];
      if (nested is List) {
        return nested
            .whereType<Map>()
            .map((e) => e.cast<String, dynamic>())
            .toList();
      }
    }

    return const [];
  }

  Future<SupportRoleContextData> loadRoleContext({
    SupportCenterRole? preferredRole,
  }) async {
    SupportCenterRole resolvedRole = preferredRole ?? SupportCenterRole.buyer;

    if (preferredRole == null) {
      try {
        final meRes = await DioClient.instance.get('/users/me');
        if (meRes.data is Map) {
          final map = Map<String, dynamic>.from(meRes.data as Map);
          final modeRaw =
              (map['lastActiveMode'] ?? map['LastActiveMode'] ?? '').toString();
          resolvedRole = SupportCenterRole.fromRaw(modeRaw);
        }
      } catch (_) {}
    }

    final orders = <SupportOrderContextItem>[];
    String? storeId;
    String? storeName;
    String? driverProfileId;
    String? driverSummary;

    try {
      if (resolvedRole == SupportCenterRole.buyer) {
        final res = await DioClient.instance.get('/orders/my');
        orders.addAll(_parseOrdersList(res.data));
      } else if (resolvedRole == SupportCenterRole.seller) {
        try {
          final storeRes = await DioClient.instance.get('/seller/my-store');
          if (storeRes.data is Map) {
            final storeMap = Map<String, dynamic>.from(storeRes.data as Map);
            final rawId = (storeMap['id'] ?? storeMap['Id'] ?? '').toString().trim();
            if (isValidUuid(rawId)) storeId = rawId;
            storeName =
                (storeMap['storeName'] ?? storeMap['StoreName'] ?? '').toString().trim();
          }
        } catch (_) {}
        final res = await DioClient.instance.get('/orders/store');
        orders.addAll(_parseOrdersList(res.data));
      } else if (resolvedRole == SupportCenterRole.driver) {
        try {
          final driverRes = await DioClient.instance.get('/driver/me');
          if (driverRes.data is Map) {
            final dMap = Map<String, dynamic>.from(driverRes.data as Map);
            final rawId = (dMap['id'] ?? dMap['Id'] ?? '').toString().trim();
            if (isValidUuid(rawId)) driverProfileId = rawId;
            final reg = (dMap['vehicleRegistrationNumber'] ?? '').toString().trim();
            final status = (dMap['status'] ?? '').toString().trim();
            driverSummary = [
              if (reg.isNotEmpty) reg,
              if (status.isNotEmpty) 'Status: $status',
            ].join(' • ');
          }
        } catch (_) {}
        final res = await DioClient.instance.get('/driver/orders');
        orders.addAll(_parseOrdersList(res.data));
      }
    } catch (_) {}

    return SupportRoleContextData(
      activeRole: resolvedRole,
      orders: orders.take(10).toList(),
      storeId: storeId,
      storeName: storeName,
      driverProfileId: driverProfileId,
      driverSummary: driverSummary,
    );
  }

  List<SupportOrderContextItem> _parseOrdersList(dynamic rawData) {
    List<dynamic> list = const [];
    if (rawData is List) {
      list = rawData;
    } else if (rawData is Map) {
      final nested = rawData['items'] ?? rawData['data'] ?? rawData['orders'];
      if (nested is List) list = nested;
    }

    final result = <SupportOrderContextItem>[];
    for (final item in list) {
      if (item is! Map) continue;
      final map = Map<String, dynamic>.from(item);
      final id = (map['id'] ?? map['orderId'] ?? map['Id'] ?? '').toString().trim();
      if (!isValidUuid(id)) continue;

      final shortCode =
          '#ORD-${id.substring(0, id.length >= 6 ? 6 : id.length).toUpperCase()}';
      final storeName =
          (map['sellerStoreName'] ?? map['storeName'] ?? '').toString().trim();
      final totalRaw = map['totalAmount'] ?? map['total'] ?? 0;
      final totalNum = totalRaw is num
          ? totalRaw.toDouble()
          : (double.tryParse('$totalRaw') ?? 0);
      final statusRaw = (map['status'] ?? map['deliveryStatus'] ?? '').toString().trim();

      String itemSummary = '';
      final itemsRaw = map['items'];
      if (itemsRaw is List && itemsRaw.isNotEmpty) {
        final first = itemsRaw.first;
        if (first is Map) {
          final title =
              (first['produceTitle'] ?? first['title'] ?? first['name'] ?? '')
                  .toString()
                  .trim();
          final qty = first['quantity'] ?? 1;
          if (title.isNotEmpty) {
            itemSummary = '$title ×$qty';
            if (itemsRaw.length > 1) {
              itemSummary += ' +${itemsRaw.length - 1}';
            }
          }
        }
      }

      final parts = <String>[
        shortCode,
        if (itemSummary.isNotEmpty) itemSummary,
        if (storeName.isNotEmpty && itemSummary.isEmpty) storeName,
        if (totalNum > 0) 'LKR ${totalNum.toStringAsFixed(0)}',
      ];

      result.add(
        SupportOrderContextItem(
          id: id,
          shortCode: shortCode,
          summary: parts.join(' • '),
          statusLabel: statusRaw.isEmpty ? 'Order' : statusRaw,
        ),
      );
    }
    return result;
  }
}
