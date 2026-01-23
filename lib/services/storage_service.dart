import 'dart:async';
import 'dart:io';
import 'dart:convert'; // Add this import
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart'; // Add this import
import 'package:firebase_storage/firebase_storage.dart';

class StorageService {
  // When picking from gallery/camera
  Future<void> handleImagePick() async {
    final picker = ImagePicker();
    final XFile? pickedFile = await picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 1080,
      maxHeight: 1080,
      imageQuality: 85,
    );

    if (pickedFile != null) {
      File imageFile = File(pickedFile.path);
      String userId = FirebaseAuth.instance.currentUser!.uid;

      // Use the regular upload method
      String? downloadUrl = await StorageService.uploadImage(
        imageFile: imageFile,
        userId: userId,
        folder: 'profile', // or 'background', 'posts'
      );

      if (downloadUrl != null) {
        // Save the URL to Firestore
        await FirebaseFirestore.instance
            .collection('users')
            .doc(userId)
            .update({
          'photoUrl': downloadUrl,
        });
      }
    }
  }

  // When you detect a base64 string, convert and upload it
  Future<String?> handleBase64String(String base64String, String userId) async {
    // Check if it's already a URL (not base64)
    if (base64String.startsWith('http')) {
      return base64String; // Already a URL, return as-is
    }

    // Check if it's base64
    if (StorageService.isBase64Image(base64String)) {
      print('📤 Converting base64 to Storage...');

      // Use your base64 upload method
      String? downloadUrl = await StorageService.uploadBase64Image(
        base64String: base64String,
        userId: userId,
        folder: 'profile',
      );

      return downloadUrl;
    }

    return null; // Not base64, not URL
  }

  // Existing upload method (keep this if other code uses it)
  static Future<String?> uploadImage({
    required File imageFile,
    required String userId,
    required String folder,
  }) async {
    try {
      print('📤 Starting upload for user: $userId, folder: $folder');
      print('📁 File size: ${imageFile.lengthSync()} bytes');
      print('📁 File path: ${imageFile.path}');

      // Check if file exists
      if (!await imageFile.exists()) {
        print('❌ File does not exist at path: ${imageFile.path}');
        return null;
      }

      // Generate unique filename
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final extension = imageFile.path.split('.').last.toLowerCase();
      final fileName = '${folder}_${userId}_$timestamp.$extension';
      final storagePath = '$folder/$userId/$fileName';

      print('📤 Uploading to: $storagePath');

      // Reference to storage
      final ref = FirebaseStorage.instance.ref().child(storagePath);

      // Set metadata
      final metadata = SettableMetadata(
        contentType: _getContentType(extension),
        customMetadata: {
          'uploadedBy': userId,
          'timestamp': timestamp.toString(),
          'originalFileName': imageFile.path.split('/').last,
        },
      );

      // Start upload
      final uploadTask = ref.putFile(imageFile, metadata);

      // Wait for completion
      final snapshot = await uploadTask.whenComplete(() {
        print('✅ Upload task completed');
      });

      // Check for errors
      if (snapshot.state != TaskState.success) {
        print('❌ Upload failed with state: ${snapshot.state}');
        return null;
      }

      // Get download URL
      final downloadUrl = await snapshot.ref.getDownloadURL();
      print('✅ Upload successful! URL: $downloadUrl');

      return downloadUrl;

    } on FirebaseException catch (e) {
      print('🔥 Firebase Storage Error:');
      print('   Code: ${e.code}');
      print('   Message: ${e.message}');
      print('   Details: ${e.stackTrace}');

      // Handle common Firebase errors
      if (e.code == 'unauthorized') {
        print('❌ Unauthorized - Check Firebase Storage rules');
      } else if (e.code == 'canceled') {
        print('❌ Upload cancelled by user');
      } else if (e.code == 'unknown') {
        print('❌ Unknown error - Check internet connection');
      }

      return null;
    } catch (e) {
      print('❌ General upload error: $e');
      return null;
    }
  }

  // New method: Convert base64 to File and upload
  static Future<String?> uploadBase64Image({
    required String base64String,
    required String userId,
    required String folder,
  }) async {
    try {
      // Clean the base64 string
      String cleanBase64 = base64String;
      if (base64String.contains(',')) {
        cleanBase64 = base64String.split(',').last;
      }

      // Decode base64 to bytes
      final bytes = base64Decode(cleanBase64);

      // Create temporary file
      final tempDir = await getTemporaryDirectory();
      final tempFile = File('${tempDir.path}/temp_image_${DateTime.now().millisecondsSinceEpoch}.jpg');
      await tempFile.writeAsBytes(bytes);

      // Upload the file
      final downloadUrl = await uploadImage(
        imageFile: tempFile,
        userId: userId,
        folder: folder,
      );

      // Clean up temp file
      await tempFile.delete();

      return downloadUrl;
    } catch (e) {
      print('Error uploading base64 image: $e');
      return null;
    }
  }

  // Helper method to check if string is base64
  static bool isBase64Image(String? imageString) {
    if (imageString == null || imageString.isEmpty) return false;

    // Check for base64 patterns
    return imageString.startsWith('/9j/') || // JPEG
        imageString.startsWith('iVBORw0KGgo') || // PNG
        imageString.startsWith('data:image/') || // Data URI
        (imageString.length > 100 && !imageString.contains('://') && !imageString.contains('.'));
  }

  // Helper method to extract extension from base64
  static String _getExtensionFromBase64(String base64String) {
    if (base64String.startsWith('/9j/') || base64String.startsWith('data:image/jpeg')) {
      return 'jpg';
    } else if (base64String.startsWith('iVBORw0KGgo') || base64String.startsWith('data:image/png')) {
      return 'png';
    } else if (base64String.startsWith('R0lGOD') || base64String.startsWith('data:image/gif')) {
      return 'gif';
    } else if (base64String.startsWith('UklGR') || base64String.startsWith('data:image/webp')) {
      return 'webp';
    }
    return 'jpg'; // Default
  }

  // New method with progress tracking (keep existing)
  static Future<Map<String, String?>> uploadImageWithProgress({
    required File imageFile,
    required String userId,
    required void Function(double progress) onProgress,
    required void Function(UploadTask task) onTaskCreated,
  }) async {
    UploadTask? uploadTask;
    StreamSubscription? progressSubscription;

    try {
      // Generate unique filename
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final extension = imageFile.path.split('.').last.toLowerCase();
      final fileName = 'post_${userId}_$timestamp.$extension';
      final storagePath = 'posts/$userId/$fileName';

      // Reference to storage
      final ref = FirebaseStorage.instance.ref().child(storagePath);

      // Set metadata
      final metadata = SettableMetadata(
        contentType: _getContentType(extension),
        customMetadata: {
          'uploadedBy': userId,
          'timestamp': timestamp.toString(),
          'originalFileName': imageFile.path.split('/').last,
        },
      );

      // Start upload task
      uploadTask = ref.putFile(imageFile, metadata);

      // Notify caller about the task
      onTaskCreated(uploadTask);

      // Listen for progress
      progressSubscription = uploadTask.snapshotEvents.listen(
            (TaskSnapshot snapshot) {
          if (snapshot.bytesTransferred > 0 && snapshot.totalBytes > 0) {
            final progress = snapshot.bytesTransferred / snapshot.totalBytes;
            onProgress(progress);
          }
        },
        onError: (error) {
          print('Upload progress error: $error');
        },
        cancelOnError: true,
      );

      // Wait for completion
      final snapshot = await uploadTask;

      // Check if task was cancelled
      if (snapshot.state == TaskState.canceled) {
        throw FirebaseException(
          plugin: 'storage',
          code: 'cancelled',
          message: 'Upload was cancelled',
        );
      }

      // Check for errors
      if (snapshot.state != TaskState.success) {
        throw FirebaseException(
          plugin: 'storage',
          code: 'upload-failed',
          message: 'Upload failed with state: ${snapshot.state}',
        );
      }

      // Get download URL
      final downloadUrl = await snapshot.ref.getDownloadURL();

      return {
        'url': downloadUrl,
        'fileName': storagePath,
        'storagePath': storagePath,
      };

    } on FirebaseException catch (e) {
      print('Firebase Storage Error: ${e.code} - ${e.message}');

      // Clean up progress subscription
      await progressSubscription?.cancel();

      // Re-throw the exception
      rethrow;
    } catch (e) {
      print('Storage Error: $e');

      // Clean up progress subscription
      await progressSubscription?.cancel();

      rethrow;
    } finally {
      // Ensure subscription is cancelled
      await progressSubscription?.cancel();
    }
  }

  static String _getContentType(String extension) {
    switch (extension) {
      case 'jpg':
      case 'jpeg':
        return 'image/jpeg';
      case 'png':
        return 'image/png';
      case 'gif':
        return 'image/gif';
      case 'webp':
        return 'image/webp';
      default:
        return 'image/jpeg';
    }
  }

  // Delete image by storage path
  static Future<void> deleteImageByPath(String storagePath) async {
    try {
      final ref = FirebaseStorage.instance.ref().child(storagePath);
      await ref.delete();
      print('Deleted image: $storagePath');
    } catch (e) {
      print('Failed to delete image: $e');
      // Don't throw - this is cleanup, not critical
    }
  }

  // Delete image by URL (keep if you need it)
  static Future<void> deleteImage(String imageUrl) async {
    try {
      final ref = FirebaseStorage.instance.refFromURL(imageUrl);
      await ref.delete();
    } catch (e) {
      print('Failed to delete image: $e');
    }
  }
}