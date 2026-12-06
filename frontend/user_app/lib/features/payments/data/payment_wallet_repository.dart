import '../../../core/network/dio_client.dart';
import '../domain/payment_models.dart';

class PaymentWalletRepository {
  PaymentWalletRepository._();
  static final PaymentWalletRepository instance = PaymentWalletRepository._();

  Future<PayHereCheckoutSession> initiatePayHereCheckout(String orderId) async {
    final res = await DioClient.instance.post(
      '/payments/payhere/initiate/$orderId',
    );
    return PayHereCheckoutSession.fromJson(
      Map<String, dynamic>.from(res.data as Map),
    );
  }

  Future<OrderPaymentStatusResponse> getOrderPaymentStatus(
    String orderId,
  ) async {
    final res = await DioClient.instance.get(
      '/payments/orders/$orderId/status',
    );
    return OrderPaymentStatusResponse.fromJson(
      Map<String, dynamic>.from(res.data as Map),
    );
  }

  Future<OrderPaymentStatusResponse> completeSandboxMockPayment(
    String orderId,
  ) async {
    final res = await DioClient.instance.post(
      '/payments/payhere/sandbox-complete/$orderId',
    );
    return OrderPaymentStatusResponse.fromJson(
      Map<String, dynamic>.from(res.data as Map),
    );
  }

  Future<WalletSummary> getMyWalletSummary({required String role}) async {
    final res = await DioClient.instance.get(
      '/wallet/me',
      queryParameters: {'role': role},
    );
    return WalletSummary.fromJson(Map<String, dynamic>.from(res.data as Map));
  }

  Future<WalletSummary> updateBankDetails({
    required String role,
    required String bankName,
    required String bankBranch,
    required String accountHolderName,
    required String accountNumber,
  }) async {
    final res = await DioClient.instance.put(
      '/wallet/bank-details',
      data: {
        'role': role,
        'bankName': bankName.trim(),
        'bankBranch': bankBranch.trim(),
        'accountHolderName': accountHolderName.trim(),
        'accountNumber': accountNumber.trim(),
      },
    );
    return WalletSummary.fromJson(Map<String, dynamic>.from(res.data as Map));
  }

  Future<PayoutRequestItem> requestPayout({
    required String role,
    required double amount,
  }) async {
    final res = await DioClient.instance.post(
      '/wallet/payout-requests',
      data: {'role': role, 'amount': amount},
    );
    return PayoutRequestItem.fromJson(
      Map<String, dynamic>.from(res.data as Map),
    );
  }
}
