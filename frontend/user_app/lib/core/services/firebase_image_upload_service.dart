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

    final bytes = await file.readAsBytes();
    final metadata = SettableMetadata(contentType: _contentType(ext));
    final task = await _storage.ref(path).putData(bytes, metadata);
    return task.ref.getDownloadURL();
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
