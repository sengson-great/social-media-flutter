import 'dart:convert';
import 'dart:io';
import 'dart:ui';
import 'package:image_picker/image_picker.dart';
import 'package:flutter/cupertino.dart';

class ImageService {
  static final ImagePicker _picker = ImagePicker();

  static Future<File?> pickImage() async {
    try {
      final XFile? image = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 800,  // Optimize for Firestore size limits
        maxHeight: 800,
        imageQuality: 70, // Balance between quality and size
      );
      return image != null ? File(image.path) : null;
    } catch (e) {
      print('Error picking image: $e');
      return null;
    }
  }

  static Future<String?> fileToBase64(File image) async {
    try {
      final bytes = await image.readAsBytes();

      // Check file size (Firestore document limit is 1MB)
      if (bytes.length > 900 * 1024) { // Leave room for other fields
        throw Exception('Image too large for Firestore. Please choose a smaller image.');
      }

      final base64String = base64Encode(bytes);
      return base64String; // Store without prefix to save space
    } catch (e) {
      print('Error converting image to Base64: $e');
      return null;
    }
  }

  static Image? base64ToImage(String? base64String) {
    if (base64String == null || base64String.isEmpty) return null;

    try {
      final bytes = base64Decode(base64String);
      return Image.memory(bytes, fit: BoxFit.cover);
    } catch (e) {
      print('Error converting Base64 to image: $e');
      return null;
    }
  }

  static MemoryImage? base64ToMemoryImage(String? base64String) {
    if (base64String == null || base64String.isEmpty) return null;

    try {
      final bytes = base64Decode(base64String);
      return MemoryImage(bytes);
    } catch (e) {
      print('Error converting Base64 to MemoryImage: $e');
      return null;
    }
  }

  // Get image size in KB for debugging
  static double getBase64SizeKB(String base64String) {
    return base64String.length / 1024;
  }
}