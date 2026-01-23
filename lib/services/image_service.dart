import 'dart:convert';
import 'dart:io';
import 'package:image_picker/image_picker.dart';
import 'package:flutter/material.dart';

class ImageService {
  static final ImagePicker _picker = ImagePicker();

  // Pick image from gallery
  static Future<File?> pickImage({
    ImageSource source = ImageSource.gallery,
    double maxWidth = 800,
    double maxHeight = 800,
    int quality = 70,
  }) async {
    try {
      final XFile? image = await _picker.pickImage(
        source: source,
        maxWidth: maxWidth,
        maxHeight: maxHeight,
        imageQuality: quality,
      );
      return image != null ? File(image.path) : null;
    } catch (e) {
      print('Error picking image: $e');
      return null;
    }
  }

  // Take photo with camera
  static Future<File?> takePhoto() async {
    return await pickImage(source: ImageSource.camera);
  }

  // Convert file to Base64 string
  static Future<String?> fileToBase64(File image) async {
    try {
      final bytes = await image.readAsBytes();

      // Check file size (Firestore document limit is 1MB)
      if (bytes.length > 900 * 1024) { // Leave room for other fields
        throw Exception('Image is too large (${(bytes.length / 1024).toStringAsFixed(0)}KB). '
            'Please choose a smaller image.');
      }

      final base64String = base64Encode(bytes);
      return base64String;
    } catch (e) {
      print('Error converting image to Base64: $e');
      rethrow;
    }
  }

  // Check if string is likely Base64
  static bool isBase64(String? imageString) {
    if (imageString == null || imageString.isEmpty) return false;

    // Base64 strings are typically long and contain specific patterns
    return imageString.length > 100 &&
        (imageString.contains('/9j/') || // JPEG
            imageString.contains('iVBORw0') || // PNG
            imageString.contains('R0lGOD') || // GIF
            RegExp(r'^[A-Za-z0-9+/]+={0,2}$').hasMatch(imageString));
  }

  // Convert Base64 to Image widget
  static Image? base64ToImage(String? base64String) {
    if (base64String == null || base64String.isEmpty) return null;

    try {
      // Clean the string if it has data URL prefix
      String cleanedString = base64String;
      if (cleanedString.contains('base64,')) {
        cleanedString = cleanedString.split('base64,').last;
      }

      // Add padding if needed
      cleanedString = cleanedString.trim();
      final padding = 4 - (cleanedString.length % 4);
      if (padding < 4) {
        cleanedString += '=' * padding;
      }

      final bytes = base64Decode(cleanedString);
      return Image.memory(bytes, fit: BoxFit.cover);
    } catch (e) {
      print('Error converting Base64 to image: $e');
      return null;
    }
  }

  // Convert Base64 to MemoryImage
  static MemoryImage? base64ToMemoryImage(String? base64String) {
    if (base64String == null || base64String.isEmpty) return null;

    try {
      // Clean the string if it has data URL prefix
      String cleanedString = base64String;
      if (cleanedString.contains('base64,')) {
        cleanedString = cleanedString.split('base64,').last;
      }

      // Add padding if needed
      cleanedString = cleanedString.trim();
      final padding = 4 - (cleanedString.length % 4);
      if (padding < 4) {
        cleanedString += '=' * padding;
      }

      final bytes = base64Decode(cleanedString);
      return MemoryImage(bytes);
    } catch (e) {
      print('Error converting Base64 to MemoryImage: $e');
      return null;
    }
  }

  // Get image size in KB
  static double getBase64SizeKB(String base64String) {
    return base64String.length / 1024;
  }

  // Get estimated file size from Base64
  static double getEstimatedFileSizeKB(String base64String) {
    // Base64 overhead is about 33%
    return (base64String.length * 3 / 4) / 1024;
  }

  // Validate if Base64 string is valid
  static bool isValidBase64(String base64String) {
    try {
      // Clean the string
      String cleanedString = base64String;
      if (cleanedString.contains('base64,')) {
        cleanedString = cleanedString.split('base64,').last;
      }

      // Add padding if needed
      cleanedString = cleanedString.trim();
      final padding = 4 - (cleanedString.length % 4);
      if (padding < 4) {
        cleanedString += '=' * padding;
      }

      base64Decode(cleanedString);
      return true;
    } catch (e) {
      return false;
    }
  }
}