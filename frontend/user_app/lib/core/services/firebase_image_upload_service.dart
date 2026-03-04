import 'dart:async';
import 'dart:math';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:image_picker/image_picker.dart';

class FirebaseImageUploadService {
  FirebaseImageUploadService({
    FirebaseStorage? storage,
    FirebaseAuth? auth,
  })  : _storage = storage ?? FirebaseStorage.instance,
        _auth = auth ?? FirebaseAuth.instance;

  final FirebaseStorage _storage;
  final FirebaseAuth _auth;

  Future<String> uploadImage({
    required XFile file,
    required String directory,
  }) async {
    final currentUser = _auth.currentUser;
    if (currentUser == null) {
      throw Exception('Please sign in before uploading images.');
    }

    final ext = _extension(file.name.isNotEmpty ? file.name : file.path);
    final now = DateTime.now().millisecondsSinceEpoch;
    final suffix = Random().nextInt(999999).toString().padLeft(6, '0');
    final fileName = '$now-$suffix.$ext';
    final path = '$directory/${currentUser.uid}/$fileName';

    try {
      final bytes = await file.readAsBytes().timeout(
        const Duration(seconds: 20),
        onTimeout: () => throw TimeoutException('Reading image file timed out.'),
      );
      final metadata = SettableMetadata(contentType: _contentType(ext));
      final uploadTask = _storage.ref(path).putData(bytes, metadata);
      final snapshot = await uploadTask.timeout(
        const Duration(seconds: 45),
        onTimeout: () {
          uploadTask.cancel();
          throw TimeoutException('Image upload timed out.');
        },
      );

      return await snapshot.ref.getDownloadURL().timeout(
        const Duration(seconds: 20),
        onTimeout: () =>
            throw TimeoutException('Fetching uploaded image URL timed out.'),
      );
    } on FirebaseException catch (e) {
      final message = e.message?.trim();
      throw Exception(
        message == null || message.isEmpty
            ? 'Firebase storage error (${e.code}).'
            : 'Firebase storage error (${e.code}): $message',
      );
    } on TimeoutException catch (e) {
      throw Exception(
        '${e.message} Check internet connection and Firebase Storage rules.',
      );
    }
  }

  String _extension(String source) {
    final sanitized = source.trim();
    final dot = sanitized.lastIndexOf('.');
    if (dot < 0 || dot == sanitized.length - 1) return 'jpg';
    return sanitized.substring(dot + 1).toLowerCase();
  }

  String _contentType(String ext) {
    switch (ext) {
      case 'png':
        return 'image/png';
      case 'webp':
        return 'image/webp';
      case 'heic':
        return 'image/heic';
      default:
        return 'image/jpeg';
    }
  }
}
