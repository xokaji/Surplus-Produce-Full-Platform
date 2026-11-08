import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:surplify/core/network/api_error_formatter.dart';
import 'package:surplify/core/utils/currency_formatter.dart';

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
  });
}
