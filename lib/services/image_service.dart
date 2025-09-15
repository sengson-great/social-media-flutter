import 'dart:io';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:image_picker/image_picker.dart';
import 'package:permission_handler/permission_handler.dart';

class ImageService {
  static final _picker = ImagePicker();
  static final _storage = FirebaseStorage.instance;

  static Future<File?> pickImage() async {
    try {
      if (!await _requestPermissions()) {
        print('Permissions denied');
        return null;
      }
      final pickedFile = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1080,
        maxHeight: 1080,
        imageQuality: 85,
      );
      if (pickedFile == null) {
        print('No image selected');
        return null;
      }
      return File(pickedFile.path);
    } catch (e) {
      print('Image picker error: $e');
      return null;
    }
  }


  static Future<bool> _requestPermissions() async {
    if (Platform.isAndroid) {
      // For Android 13+ (API 33+), prioritize READ_MEDIA_IMAGES
      if (await Permission.photos.isDenied) {
        await Permission.photos.request();
      }
      // Fallback for older Android versions
      if (await Permission.storage.isDenied) {
        await Permission.storage.request();
      }
      if (await Permission.photos.isPermanentlyDenied || await Permission.storage.isPermanentlyDenied) {
        await openAppSettings();
        return false;
      }
      return await Permission.photos.isGranted || await Permission.storage.isGranted;
    } else if (Platform.isIOS) {
      if (await Permission.photos.isDenied) {
        await Permission.photos.request();
      }
      if (await Permission.photos.isPermanentlyDenied) {
        await openAppSettings();
        return false;
      }
      return await Permission.photos.isGranted;
    }
    return false;
  }

  static Future<String?> uploadImage({
    required File image,
    required String userId,
    required String type,
  }) async {
    try {
      final ref = _storage.ref().child('users/$userId/$type-${DateTime.now().millisecondsSinceEpoch}.jpg');
      await ref.putFile(image);
      return await ref.getDownloadURL();
    } catch (e) {
      print('Upload error: $e');
      return null;
    }
  }
}