enum PaymentMethodOption {
  cashOnDelivery('CashOnDelivery', 'Cash on Delivery'),
  onlinePayHere('OnlinePayHere', 'Online Payment (PayHere)');

  const PaymentMethodOption(this.apiValue, this.label);
  final String apiValue;
  final String label;

  static PaymentMethodOption parse(dynamic raw) {
    final s = (raw ?? '').toString().trim().toLowerCase();
    if (s == '1' ||
        s == 'onlinepayhere' ||
        s == 'payhere' ||
        s == 'online') {
      return PaymentMethodOption.onlinePayHere;
    }
    return PaymentMethodOption.cashOnDelivery;
  }
}

enum OrderPaymentStatus {
  notRequired('NotRequired', 'COD'),
  pending('Pending', 'Payment Pending'),
  paid('Paid', 'Paid Online'),
  failed('Failed', 'Payment Failed'),
  refundPending('RefundPending', 'Refund Pending'),
  refunded('Refunded', 'Refunded'),
  partialRefundPending('PartialRefundPending', 'Fee Refund Pending'),
  partiallyRefunded('PartiallyRefunded', 'Fee Refunded');

  const OrderPaymentStatus(this.apiValue, this.label);
  final String apiValue;
  final String label;

  bool get isPaidOnline =>
      this == OrderPaymentStatus.paid ||
      this == OrderPaymentStatus.partialRefundPending ||
      this == OrderPaymentStatus.partiallyRefunded;

  bool get isRefundRelated =>
      this == OrderPaymentStatus.refundPending ||
      this == OrderPaymentStatus.refunded ||
      this == OrderPaymentStatus.partialRefundPending ||
      this == OrderPaymentStatus.partiallyRefunded;

  static OrderPaymentStatus parse(dynamic raw) {
    final s = (raw ?? '').toString().trim().toLowerCase();
    switch (s) {
      case '1':
      case 'pending':
        return OrderPaymentStatus.pending;
      case '2':
      case 'paid':
        return OrderPaymentStatus.paid;
      case '3':
      case 'failed':
        return OrderPaymentStatus.failed;
      case '4':
      case 'refundpending':
        return OrderPaymentStatus.refundPending;
      case '5':
      case 'refunded':
        return OrderPaymentStatus.refunded;
      case '6':
      case 'partialrefundpending':
        return OrderPaymentStatus.partialRefundPending;
      case '7':
      case 'partiallyrefunded':
        return OrderPaymentStatus.partiallyRefunded;
      default:
        return OrderPaymentStatus.notRequired;
    }
  }
}

class PayHereCheckoutSession {
  const PayHereCheckoutSession({
    required this.orderId,
    required this.shortOrderCode,
    required this.sandbox,
    required this.allowSandboxMock,
    required this.checkoutActionUrl,
    required this.hostedCheckoutBridgeUrl,
    required this.merchantId,
    required this.amount,
    required this.amountFormatted,
    required this.currency,
    required this.hash,
    required this.itemsSummary,
    this.mobileMerchantSecret,
    this.items,
    this.notifyUrl = '',
    this.firstName = 'Surplify',
    this.lastName = 'Customer',
    this.email = 'buyer@surplify.lk',
    this.phone = '+94770000000',
    this.address = 'Colombo',
    this.city = 'Colombo',
    this.country = 'Sri Lanka',
  });

  final String orderId;
  final String shortOrderCode;
  final bool sandbox;
  final bool allowSandboxMock;
  final String checkoutActionUrl;
  final String hostedCheckoutBridgeUrl;
  final String merchantId;
  final String? mobileMerchantSecret;
  final double amount;
  final String amountFormatted;
  final String currency;
  final String hash;
  final String itemsSummary;
  final String? items;
  final String notifyUrl;
  final String firstName;
  final String lastName;
  final String email;
  final String phone;
  final String address;
  final String city;
  final String country;

  factory PayHereCheckoutSession.fromJson(Map<String, dynamic> json) {
    final rawMobileSecret =
        (json['mobileMerchantSecret'] ?? json['MobileMerchantSecret'])
            ?.toString()
            .trim();
    final rawItems = (json['items'] ?? json['Items'])?.toString().trim();
    final itemsSummary =
        (json['itemsSummary'] ?? json['ItemsSummary'] ?? 'Produce Order')
            .toString();

    return PayHereCheckoutSession(
      orderId: (json['orderId'] ?? json['OrderId'] ?? '').toString(),
      shortOrderCode:
          (json['shortOrderCode'] ?? json['ShortOrderCode'] ?? '#A0000')
              .toString(),
      sandbox: (json['sandbox'] ?? json['Sandbox'] ?? true) == true,
      allowSandboxMock:
          (json['allowSandboxMock'] ?? json['AllowSandboxMock'] ?? false) ==
              true,
      checkoutActionUrl:
          (json['checkoutActionUrl'] ?? json['CheckoutActionUrl'] ?? '')
              .toString(),
      hostedCheckoutBridgeUrl: (json['hostedCheckoutBridgeUrl'] ??
              json['HostedCheckoutBridgeUrl'] ??
              '')
          .toString(),
      merchantId: (json['merchantId'] ?? json['MerchantId'] ?? '').toString(),
      mobileMerchantSecret:
          (rawMobileSecret != null && rawMobileSecret.isNotEmpty)
              ? rawMobileSecret
              : null,
      amount: _toDouble(json['amount'] ?? json['Amount']),
      amountFormatted:
          (json['amountFormatted'] ?? json['AmountFormatted'] ?? '0.00')
              .toString(),
      currency: (json['currency'] ?? json['Currency'] ?? 'LKR').toString(),
      hash: (json['hash'] ?? json['Hash'] ?? '').toString(),
      itemsSummary: itemsSummary,
      items: (rawItems != null && rawItems.isNotEmpty) ? rawItems : itemsSummary,
      notifyUrl: (json['notifyUrl'] ?? json['NotifyUrl'] ?? '').toString(),
      firstName:
          (json['firstName'] ?? json['FirstName'] ?? 'Surplify').toString(),
      lastName:
          (json['lastName'] ?? json['LastName'] ?? 'Customer').toString(),
      email:
          (json['email'] ?? json['Email'] ?? 'buyer@surplify.lk').toString(),
      phone: (json['phone'] ?? json['Phone'] ?? '+94770000000').toString(),
      address: (json['address'] ?? json['Address'] ?? 'Colombo').toString(),
      city: (json['city'] ?? json['City'] ?? 'Colombo').toString(),
      country: (json['country'] ?? json['Country'] ?? 'Sri Lanka').toString(),
    );
  }
}

class OrderPaymentStatusResponse {
  const OrderPaymentStatusResponse({
    required this.orderId,
    required this.paymentMethod,
    required this.paymentStatus,
    required this.produceSubtotal,
    required this.deliveryFee,
    required this.totalAmount,
    required this.isSettled,
    this.payHerePaymentId,
    this.paidAt,
    this.settledAt,
  });

  final String orderId;
  final PaymentMethodOption paymentMethod;
  final OrderPaymentStatus paymentStatus;
  final double produceSubtotal;
  final double deliveryFee;
  final double totalAmount;
  final bool isSettled;
  final String? payHerePaymentId;
  final DateTime? paidAt;
  final DateTime? settledAt;

  factory OrderPaymentStatusResponse.fromJson(Map<String, dynamic> json) {
    return OrderPaymentStatusResponse(
      orderId: (json['orderId'] ?? json['OrderId'] ?? '').toString(),
      paymentMethod: PaymentMethodOption.parse(
        json['paymentMethod'] ?? json['PaymentMethod'],
      ),
      paymentStatus: OrderPaymentStatus.parse(
        json['paymentStatus'] ?? json['PaymentStatus'],
      ),
      produceSubtotal:
          _toDouble(json['produceSubtotal'] ?? json['ProduceSubtotal']),
      deliveryFee: _toDouble(json['deliveryFee'] ?? json['DeliveryFee']),
      totalAmount: _toDouble(json['totalAmount'] ?? json['TotalAmount']),
      isSettled: (json['isSettled'] ?? json['IsSettled'] ?? false) == true,
      payHerePaymentId:
          (json['payHerePaymentId'] ?? json['PayHerePaymentId'])?.toString(),
      paidAt: _toDate(json['paidAt'] ?? json['PaidAt']),
      settledAt: _toDate(json['settledAt'] ?? json['SettledAt']),
    );
  }
}

class WalletTransactionItem {
  const WalletTransactionItem({
    required this.id,
    required this.type,
    required this.amount,
    required this.balanceAfter,
    required this.description,
    required this.createdAt,
    this.orderId,
    this.payoutRequestId,
  });

  final String id;
  final String type;
  final double amount;
  final double balanceAfter;
  final String description;
  final DateTime createdAt;
  final String? orderId;
  final String? payoutRequestId;

  factory WalletTransactionItem.fromJson(Map<String, dynamic> json) {
    return WalletTransactionItem(
      id: (json['id'] ?? json['Id'] ?? '').toString(),
      type: (json['type'] ?? json['Type'] ?? '').toString(),
      amount: _toDouble(json['amount'] ?? json['Amount']),
      balanceAfter: _toDouble(json['balanceAfter'] ?? json['BalanceAfter']),
      description:
          (json['description'] ?? json['Description'] ?? '').toString(),
      createdAt: _toDate(json['createdAt'] ?? json['CreatedAt']) ??
          DateTime.now(),
      orderId: (json['orderId'] ?? json['OrderId'])?.toString(),
      payoutRequestId:
          (json['payoutRequestId'] ?? json['PayoutRequestId'])?.toString(),
    );
  }
}

class PayoutRequestItem {
  const PayoutRequestItem({
    required this.id,
    required this.role,
    required this.amount,
    required this.bankName,
    required this.bankBranch,
    required this.accountHolderName,
    required this.accountNumber,
    required this.status,
    required this.requestedAt,
    this.adminReferenceNumber,
    this.adminNote,
    this.processedAt,
  });

  final String id;
  final String role;
  final double amount;
  final String bankName;
  final String bankBranch;
  final String accountHolderName;
  final String accountNumber;
  final String status;
  final DateTime requestedAt;
  final String? adminReferenceNumber;
  final String? adminNote;
  final DateTime? processedAt;

  factory PayoutRequestItem.fromJson(Map<String, dynamic> json) {
    return PayoutRequestItem(
      id: (json['id'] ?? json['Id'] ?? '').toString(),
      role: (json['role'] ?? json['Role'] ?? 'Seller').toString(),
      amount: _toDouble(json['amount'] ?? json['Amount']),
      bankName: (json['bankName'] ?? json['BankName'] ?? '').toString(),
      bankBranch: (json['bankBranch'] ?? json['BankBranch'] ?? '').toString(),
      accountHolderName:
          (json['accountHolderName'] ?? json['AccountHolderName'] ?? '')
              .toString(),
      accountNumber:
          (json['accountNumber'] ?? json['AccountNumber'] ?? '').toString(),
      status: (json['status'] ?? json['Status'] ?? 'Pending').toString(),
      requestedAt: _toDate(json['requestedAt'] ?? json['RequestedAt']) ??
          DateTime.now(),
      adminReferenceNumber:
          (json['adminReferenceNumber'] ?? json['AdminReferenceNumber'])
              ?.toString(),
      adminNote: (json['adminNote'] ?? json['AdminNote'])?.toString(),
      processedAt: _toDate(json['processedAt'] ?? json['ProcessedAt']),
    );
  }
}

class WalletSummary {
  const WalletSummary({
    required this.walletAccountId,
    required this.role,
    required this.availableBalance,
    required this.pendingPayoutBalance,
    required this.lifetimeOnlineEarned,
    required this.lifetimeCodEarned,
    required this.completedOnlineOrdersCount,
    required this.completedCodOrdersCount,
    required this.minimumPayoutAmountLkr,
    required this.hasBankDetails,
    required this.recentTransactions,
    required this.payoutRequests,
    this.bankName,
    this.bankBranch,
    this.accountHolderName,
    this.accountNumber,
  });

  final String walletAccountId;
  final String role;
  final double availableBalance;
  final double pendingPayoutBalance;
  final double lifetimeOnlineEarned;
  final double lifetimeCodEarned;
  final int completedOnlineOrdersCount;
  final int completedCodOrdersCount;
  final double minimumPayoutAmountLkr;
  final bool hasBankDetails;
  final String? bankName;
  final String? bankBranch;
  final String? accountHolderName;
  final String? accountNumber;
  final List<WalletTransactionItem> recentTransactions;
  final List<PayoutRequestItem> payoutRequests;

  factory WalletSummary.fromJson(Map<String, dynamic> json) {
    final txList = (json['recentTransactions'] ??
            json['RecentTransactions'] ??
            const <dynamic>[]) as List<dynamic>;
    final poList = (json['payoutRequests'] ??
            json['PayoutRequests'] ??
            const <dynamic>[]) as List<dynamic>;

    return WalletSummary(
      walletAccountId:
          (json['walletAccountId'] ?? json['WalletAccountId'] ?? '').toString(),
      role: (json['role'] ?? json['Role'] ?? 'Seller').toString(),
      availableBalance:
          _toDouble(json['availableBalance'] ?? json['AvailableBalance']),
      pendingPayoutBalance: _toDouble(
        json['pendingPayoutBalance'] ?? json['PendingPayoutBalance'],
      ),
      lifetimeOnlineEarned: _toDouble(
        json['lifetimeOnlineEarned'] ?? json['LifetimeOnlineEarned'],
      ),
      lifetimeCodEarned:
          _toDouble(json['lifetimeCodEarned'] ?? json['LifetimeCodEarned']),
      completedOnlineOrdersCount: _toInt(
        json['completedOnlineOrdersCount'] ??
            json['CompletedOnlineOrdersCount'],
      ),
      completedCodOrdersCount: _toInt(
        json['completedCodOrdersCount'] ?? json['CompletedCodOrdersCount'],
      ),
      minimumPayoutAmountLkr: _toDouble(
        json['minimumPayoutAmountLkr'] ??
            json['MinimumPayoutAmountLkr'] ??
            500,
      ),
      hasBankDetails:
          (json['hasBankDetails'] ?? json['HasBankDetails'] ?? false) == true,
      bankName: (json['bankName'] ?? json['BankName'])?.toString(),
      bankBranch: (json['bankBranch'] ?? json['BankBranch'])?.toString(),
      accountHolderName:
          (json['accountHolderName'] ?? json['AccountHolderName'])?.toString(),
      accountNumber:
          (json['accountNumber'] ?? json['AccountNumber'])?.toString(),
      recentTransactions: txList
          .whereType<Map>()
          .map(
            (m) => WalletTransactionItem.fromJson(Map<String, dynamic>.from(m)),
          )
          .toList(),
      payoutRequests: poList
          .whereType<Map>()
          .map((m) => PayoutRequestItem.fromJson(Map<String, dynamic>.from(m)))
          .toList(),
    );
  }
}

double _toDouble(dynamic value) {
  if (value is num) return value.toDouble();
  return double.tryParse((value ?? '').toString()) ?? 0.0;
}

int _toInt(dynamic value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse((value ?? '').toString()) ?? 0;
}

DateTime? _toDate(dynamic value) {
  if (value == null) return null;
  return DateTime.tryParse(value.toString());
}
