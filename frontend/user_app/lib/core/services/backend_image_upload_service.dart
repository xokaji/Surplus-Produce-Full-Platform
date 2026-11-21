import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:http_parser/http_parser.dart';
import 'package:image_picker/image_picker.dart';

import '../network/dio_client.dart';

class BackendUploadPurpose {
  static const String product = 'product';
  static const String sellerLogo = 'sellerLogo';
  static const String sellerBanner = 'sellerBanner';
  static const String buyerProfile = 'buyerProfile';
  static const String driverVehicle = 'driverVehicle';
  static const String driverNicFront = 'driverNicFront';
  static const String driverNicBack = 'driverNicBack';
  static const String supportAttachment = 'supportAttachment';
}

class BackendImageUploadService {
  BackendImageUploadService({Dio? dio}) : _dio = dio ?? DioClient.instance;

  static const int maxImageBytes = 2 * 1024 * 1024; // 2 MB

  final Dio _dio;

  /// Resolves relative `/uploads/...` or legacy `http://` media URLs against
  /// the active [DioClient.apiBaseUrl] origin.
  static String resolveMediaUrl(String? rawUrl) {
    final trimmed = (rawUrl ?? '').trim();
    if (trimmed.isEmpty) return '';

    final apiUri = Uri.tryParse(DioClient.apiBaseUrl);
    final apiOrigin = apiUri != null && apiUri.hasScheme && apiUri.host.isNotEmpty
        ? '${apiUri.scheme}://${apiUri.hasPort ? '${apiUri.host}:${apiUri.port}' : apiUri.host}'
        : 'https://api.surplify.dpdns.org';

    if (trimmed.startsWith('/')) {
      return '$apiOrigin$trimmed';
    }

    final parsed = Uri.tryParse(trimmed);
    if (parsed != null &&
        parsed.hasScheme &&
        parsed.scheme == 'http' &&
        apiUri != null &&
        apiUri.scheme == 'https' &&
        parsed.host.toLowerCase() == apiUri.host.toLowerCase()) {
      return parsed.replace(scheme: 'https').toString();
    }

    return trimmed;
  }

  /// Fetches protected image bytes (e.g. `/uploads/driver/nic_front/...` or
  /// `/uploads/driver/nic_back/...`) using [DioClient.instance] so the
  /// `Authorization: Bearer <idToken>` header is attached automatically.
  static Future<Uint8List> fetchAuthenticatedImageBytes(String url) async {
    final resolved = resolveMediaUrl(url);
    if (resolved.isEmpty) {
      throw Exception('Image URL is empty.');
    }

    final response = await DioClient.instance.get<List<int>>(
      resolved,
      options: Options(
        responseType: ResponseType.bytes,
        receiveTimeout: const Duration(seconds: 20),
      ),
    );

    final data = response.data;
    if (data == null || data.isEmpty) {
      throw Exception('Empty image response.');
    }
    return Uint8List.fromList(data);
  }

  Future<String> uploadImage({
    required XFile file,
    required String purpose,
  }) async {
    final bytes = await file.readAsBytes();
    if (bytes.isEmpty) {
      throw Exception('Selected image file is empty.');
    }
    if (bytes.length > maxImageBytes) {
      throw Exception(
        'Image must be smaller than 2 MB. Please choose a smaller photo.',
      );
    }

    final filename = file.name.isEmpty ? 'upload.jpg' : file.name;
    final ext = filename.split('.').last.toLowerCase();
    String mimeType = 'image/jpeg';
    if (ext == 'png') mimeType = 'image/png';
    if (ext == 'webp') mimeType = 'image/webp';

    final multipart = MultipartFile.fromBytes(
      bytes,
      filename: filename,
      contentType: MediaType.parse(mimeType),
    );

    final response = await _dio.post(
      '/uploads/images',
      data: FormData.fromMap({
        'file': multipart,
        'purpose': purpose,
      }),
      options: Options(
        sendTimeout: const Duration(seconds: 30),
        receiveTimeout: const Duration(seconds: 30),
      ),
    );

    final map = response.data is Map
        ? Map<String, dynamic>.from(response.data as Map)
        : <String, dynamic>{};

    final url = resolveMediaUrl((map['url'] ?? '').toString());
    if (url.isEmpty) {
      throw Exception('Upload succeeded but URL is missing.');
    }
    return url;
  }

  /// Uploads a support ticket evidence screenshot/photo. Uses
  /// [BackendUploadPurpose.supportAttachment] and gracefully falls back to
  /// [BackendUploadPurpose.product] if the target server has not yet been
  /// redeployed with the new purpose key.
  Future<String> uploadSupportAttachment({required XFile file}) async {
    try {
      return await uploadImage(
        file: file,
        purpose: BackendUploadPurpose.supportAttachment,
      );
    } on DioException catch (e) {
      if (e.response?.statusCode == 400) {
        return uploadImage(
          file: file,
          purpose: BackendUploadPurpose.product,
        );
      }
      rethrow;
    }
  }
}

/// Renders an image that requires the `Authorization: Bearer <idToken>` header
/// (such as protected Driver NIC front/back KYC uploads).
class AuthenticatedNetworkImage extends StatefulWidget {
  const AuthenticatedNetworkImage({
    super.key,
    required this.imageUrl,
    this.height = 140,
    this.width = double.infinity,
    this.fit = BoxFit.cover,
    this.borderRadius = const BorderRadius.all(Radius.circular(12)),
  });

  final String imageUrl;
  final double height;
  final double width;
  final BoxFit fit;
  final BorderRadius borderRadius;

  @override
  State<AuthenticatedNetworkImage> createState() =>
      _AuthenticatedNetworkImageState();
}

class _AuthenticatedNetworkImageState extends State<AuthenticatedNetworkImage> {
  Future<Uint8List>? _bytesFuture;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant AuthenticatedNetworkImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.imageUrl != widget.imageUrl) {
      _load();
    }
  }

  void _load() {
    final trimmed = widget.imageUrl.trim();
    if (trimmed.isEmpty) {
      _bytesFuture = null;
      return;
    }
    _bytesFuture = BackendImageUploadService.fetchAuthenticatedImageBytes(
      trimmed,
    );
  }

  @override
  Widget build(BuildContext context) {
    final future = _bytesFuture;
    if (future == null) {
      return _placeholder(
        icon: Icons.image_not_supported_outlined,
        label: 'No document uploaded',
      );
    }

    return ClipRRect(
      borderRadius: widget.borderRadius,
      child: FutureBuilder<Uint8List>(
        future: future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return Container(
              height: widget.height,
              width: widget.width,
              color: const Color(0xFFF1F5F9),
              alignment: Alignment.center,
              child: const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            );
          }

          if (snapshot.hasError || !snapshot.hasData) {
            return _placeholder(
              icon: Icons.verified_user_outlined,
              label: 'Document uploaded securely',
              onRetry: () => setState(_load),
            );
          }

          return Image.memory(
            snapshot.data!,
            height: widget.height,
            width: widget.width,
            fit: widget.fit,
          );
        },
      ),
    );
  }

  Widget _placeholder({
    required IconData icon,
    required String label,
    VoidCallback? onRetry,
  }) {
    return Container(
      height: widget.height,
      width: widget.width,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: widget.borderRadius,
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, color: const Color(0xFF1F7A4D), size: 26),
          const SizedBox(height: 6),
          Text(
            label,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: Color(0xFF475569),
            ),
          ),
          if (onRetry != null) ...[
            const SizedBox(height: 4),
            TextButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh, size: 14),
              label: const Text('Reload preview'),
              style: TextButton.styleFrom(
                minimumSize: Size.zero,
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
