import 'package:dio/dio.dart';
import 'package:firebase_auth/firebase_auth.dart';

class ApiErrorFormatter {
  const ApiErrorFormatter._();

  static const Set<int> _gatewayUnavailableCodes = {
    502,
    503,
    504,
    520,
    521,
    522,
    523,
    524,
    530,
  };

  /// Safely formats any exception (including [DioException] with Cloudflare HTML
  /// bodies or suspended account codes, and [FirebaseAuthException]) into a
  /// clean, human-readable message without ever throwing a [TypeError].
  static String format(
    Object? error, {
    String fallback = 'Something went wrong. Please try again.',
  }) {
    if (error == null) return fallback;

    if (error is FirebaseAuthException) {
      switch (error.code) {
        case 'user-not-found':
        case 'wrong-password':
        case 'invalid-credential':
          return 'Invalid email or password.';
        case 'invalid-email':
          return 'Invalid email address.';
        case 'email-already-in-use':
          return 'This email is already in use.';
        case 'weak-password':
          return 'Password is too weak. Use at least 8 characters.';
        case 'too-many-requests':
          return 'Too many attempts. Please try again shortly.';
        case 'network-request-failed':
          return 'Unable to reach authentication servers. Check your internet connection.';
        default:
          final msg = (error.message ?? '').trim();
          return msg.isNotEmpty ? msg : fallback;
      }
    }

    if (error is DioException) {
      if (error.type == DioExceptionType.connectionTimeout ||
          error.type == DioExceptionType.sendTimeout ||
          error.type == DioExceptionType.receiveTimeout ||
          error.type == DioExceptionType.connectionError) {
        return 'Unable to reach Surplify servers. Check your internet connection and try again.';
      }

      final statusCode = error.response?.statusCode;
      final data = error.response?.data;

      if (statusCode != null && _gatewayUnavailableCodes.contains(statusCode)) {
        if (data is Map) {
          final extracted = _extractMapMessage(data);
          if (extracted != null && !_looksLikeHtml(extracted)) {
            return extracted;
          }
        }
        return 'Service is temporarily unavailable. Please try again shortly.';
      }

      if (data is Map) {
        final code = (data['code'] ?? data['Code'] ?? '').toString().trim();
        if (statusCode == 403 &&
            code.toUpperCase() == 'ACCOUNT_SUSPENDED') {
          return 'Your account has been suspended. Please contact Surplify support.';
        }

        final extracted = _extractMapMessage(data);
        if (extracted != null && !_looksLikeHtml(extracted)) {
          return extracted;
        }
      }

      if (data is String) {
        final trimmed = data.trim();
        if (_looksLikeHtml(trimmed)) {
          return 'Service is temporarily unavailable. Please try again shortly.';
        }
        if (trimmed.isNotEmpty && trimmed.length <= 240) {
          return trimmed;
        }
      }

      if (statusCode == 401) {
        return 'Your session has expired. Please sign in again.';
      }
      if (statusCode == 403) {
        return 'You do not have permission to perform this action.';
      }
      if (statusCode == 404) {
        return 'The requested resource could not be found.';
      }
      if (statusCode == 413) {
        return 'Image must be smaller than 2 MB. Please choose a smaller photo.';
      }
      if (statusCode != null && statusCode >= 500) {
        return 'Service is temporarily unavailable. Please try again shortly.';
      }

      return fallback;
    }

    final raw = error.toString().trim();
    if (raw.startsWith('Exception:')) {
      final stripped = raw.substring('Exception:'.length).trim();
      if (stripped.isNotEmpty && !_looksLikeHtml(stripped)) {
        return stripped;
      }
    }
    if (raw.isNotEmpty &&
        !raw.startsWith('Instance of ') &&
        !raw.startsWith('DioException') &&
        !_looksLikeHtml(raw) &&
        raw.length <= 240) {
      return raw;
    }

    return fallback;
  }

  static String? _extractMapMessage(Map<dynamic, dynamic> map) {
    for (final key in const [
      'message',
      'Message',
      'error',
      'Error',
      'detail',
      'Detail',
      'title',
      'Title',
    ]) {
      final val = map[key];
      if (val is String && val.trim().isNotEmpty) {
        return val.trim();
      }
    }

    final errors = map['errors'] ?? map['Errors'];
    if (errors is Map) {
      for (final entry in errors.values) {
        if (entry is List && entry.isNotEmpty) {
          final first = entry.first?.toString().trim() ?? '';
          if (first.isNotEmpty) return first;
        } else if (entry is String && entry.trim().isNotEmpty) {
          return entry.trim();
        }
      }
    }
    return null;
  }

  static bool _looksLikeHtml(String value) {
    final lower = value.trimLeft().toLowerCase();
    return lower.startsWith('<!doctype') ||
        lower.startsWith('<html') ||
        lower.contains('<head>') ||
        lower.contains('cloudflare');
  }
}
