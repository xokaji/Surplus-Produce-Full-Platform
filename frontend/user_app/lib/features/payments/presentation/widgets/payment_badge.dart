import 'package:flutter/material.dart';

import '../../domain/payment_models.dart';

class PaymentBadge extends StatelessWidget {
  const PaymentBadge({
    super.key,
    required this.paymentMethod,
    this.paymentStatus,
    this.compact = false,
  });

  final String paymentMethod;
  final String? paymentStatus;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final method = PaymentMethodOption.parse(paymentMethod);
    final status = OrderPaymentStatus.parse(paymentStatus);

    IconData icon;
    String label;
    Color bgColor;
    Color borderColor;
    Color fgColor;

    if (method == PaymentMethodOption.onlinePayHere) {
      if (status == OrderPaymentStatus.pending) {
        icon = Icons.schedule_rounded;
        label = compact ? 'Payment Pending' : 'PayHere · Payment Pending';
        bgColor = const Color(0xFFFFFBEB);
        borderColor = const Color(0xFFFDE68A);
        fgColor = const Color(0xFFB45309);
      } else if (status == OrderPaymentStatus.failed) {
        icon = Icons.error_outline_rounded;
        label = compact ? 'Payment Failed' : 'PayHere · Failed';
        bgColor = const Color(0xFFFEF2F2);
        borderColor = const Color(0xFFFECACA);
        fgColor = const Color(0xFFB91C1C);
      } else if (status.isRefundRelated) {
        icon = Icons.currency_exchange_outlined;
        label = status.label;
        bgColor = const Color(0xFFEFF6FF);
        borderColor = const Color(0xFFBFDBFE);
        fgColor = const Color(0xFF1D4ED8);
      } else {
        icon = Icons.verified_rounded;
        label = compact ? 'Paid Online' : 'Paid Online (PayHere)';
        bgColor = const Color(0xFFEAF6EE);
        borderColor = const Color(0xFFB7E4C7);
        fgColor = const Color(0xFF15803D);
      }
    } else {
      icon = Icons.payments_outlined;
      label = compact ? 'COD' : 'Cash on Delivery';
      bgColor = const Color(0xFFF8FAFC);
      borderColor = const Color(0xFFCBD5E1);
      fgColor = const Color(0xFF334155);
    }

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 8 : 10,
        vertical: compact ? 4 : 5,
      ),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: compact ? 13 : 14, color: fgColor),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              fontSize: compact ? 11 : 12,
              fontWeight: FontWeight.w700,
              color: fgColor,
            ),
          ),
        ],
      ),
    );
  }
}
