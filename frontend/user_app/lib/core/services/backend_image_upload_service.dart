import 'package:dio/dio.dart';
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
}

class BackendImageUploadService {
  BackendImageUploadService({Dio? dio}) : _dio = dio ?? DioClient.instance;

  final Dio _dio;

  Future<String> uploadImage({
    required XFile file,
    required String purpose,
  }) async {
    final bytes = await file.readAsBytes();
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

    final url = (map['url'] ?? '').toString().trim();
    if (url.isEmpty) {
      throw Exception('Upload succeeded but URL is missing.');
    }
    return url;
  }
}
