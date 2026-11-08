class CurrencyFormatter {
  const CurrencyFormatter._();

  /// Formats [amount] in Sri Lankan Rupees (`LKR 1,250` or `LKR 1,250.00`).
  static String lkr(num amount, {int decimals = 0, bool includePrefix = true}) {
    final safeValue = amount.isFinite ? amount.toDouble() : 0.0;
    final isNegative = safeValue < 0;
    final absValue = safeValue.abs();

    final fixed = absValue.toStringAsFixed(decimals.clamp(0, 4));
    final parts = fixed.split('.');
    final intPart = parts[0];
    final decPart = parts.length > 1 ? parts[1] : '';

    final buffer = StringBuffer();
    for (var i = 0; i < intPart.length; i++) {
      final posFromRight = intPart.length - i;
      buffer.write(intPart[i]);
      if (posFromRight > 1 && posFromRight % 3 == 1) {
        buffer.write(',');
      }
    }

    final formattedNumber = decPart.isNotEmpty
        ? '${buffer.toString()}.$decPart'
        : buffer.toString();

    final prefix = includePrefix ? 'LKR ' : '';
    return isNegative ? '-$prefix$formattedNumber' : '$prefix$formattedNumber';
  }
}
