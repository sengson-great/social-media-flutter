import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:connectivity_plus/connectivity_plus.dart';

import '../model/post_model.dart';
import '../model/post_repository.dart';
import '../model/user_repository.dart';
import '../services/image_service.dart';

class CreatePostPage extends StatefulWidget {
  final String userId;
  final String userName;
  final String? userProfileImage;

  const CreatePostPage({
    super.key,
    required this.userId,
    required this.userName,
    this.userProfileImage,
  });

  @override
  State<CreatePostPage> createState() => _CreatePostPageState();
}

class _CreatePostPageState extends State<CreatePostPage> {
  final PostRepository _postRepository = PostRepository();
  final TextEditingController _captionController = TextEditingController();
  final TextEditingController _locationController = TextEditingController();

  File? _selectedImage;
  bool _isUploading = false;
  double _uploadProgress = 0.0;
  String? _uploadStatus;
  bool _isDisposed = false;

  // Track upload task for cancellation
  UploadTask? _uploadTask;
  StreamSubscription? _uploadSubscription;

  @override
  void initState() {
    super.initState();
    _isDisposed = false;
  }

  Future<bool> _checkConnectivity() async {
    try {
      final connectivityResult = await Connectivity().checkConnectivity();
      if (connectivityResult == ConnectivityResult.none) {
        return false;
      }
      return true;
    } catch (e) {
      print('Connectivity check error: $e');
      return false;
    }
  }

  Future<void> _pickImage() async {
    if (_isUploading) return;

    try {
      final imageFile = await ImageService.pickImage();

      if (imageFile != null) {
        if (!_isDisposed && mounted) {
          setState(() {
            _selectedImage = imageFile;
            _uploadStatus = null;
          });
        }
      }
    } catch (e) {
      print('Error picking image: $e');
      _showError('Failed to pick image');
    }
  }

  Future<String?> _fetchCurrentUserProfileImage() async {
    try {
      final userRepo = UserRepository();
      final user = await userRepo.getUser(widget.userId);

      if (user != null && user.photoUrl != null && user.photoUrl!.isNotEmpty) {
        // Validate it's a proper URL
        if (user.photoUrl!.startsWith('http')) {
          return user.photoUrl;
        }
      }

      return null;
    } catch (e) {
      print('Error fetching user profile: $e');
      return null;
    }
  }

  Future<void> _createPost() async {
    // Check if we should proceed
    if (!mounted || _isDisposed) {
      print('Widget disposed, skipping post creation');
      return;
    }

    // Validate input
    if (_captionController.text.isEmpty && _selectedImage == null) {
      _showError('Please add a caption or image');
      return;
    }

    // Check for internet connection
    final hasConnection = await _checkConnectivity();
    if (!hasConnection) {
      _showError('No internet connection. Please check your connection and try again.');
      return;
    }

    // Update UI state
    if (!_isDisposed && mounted) {
      setState(() {
        _isUploading = true;
        _uploadProgress = 0.0;
        _uploadStatus = 'Preparing...';
      });
    }

    String? imageUrl;
    String? uploadedFileName;

    try {
      // Upload image to Firebase Storage if selected
      if (_selectedImage != null) {
        if (!mounted || _isDisposed) {
          print('Widget disposed during upload preparation');
          return;
        }

        // Check if file exists
        if (!await _selectedImage!.exists()) {
          throw Exception('Selected image file does not exist');
        }

        // Update status
        if (!_isDisposed && mounted) {
          setState(() => _uploadStatus = 'Uploading image...');
        }

        print('📤 Starting image upload...');
        print('📁 File path: ${_selectedImage!.path}');
        print('📁 File size: ${(await _selectedImage!.length()) / 1024} KB');

        // Upload image with progress tracking
        imageUrl = await _uploadImageToStorage(_selectedImage!);

        if (imageUrl == null) {
          throw Exception('Failed to upload image: No URL returned');
        }

        print('✅ Image uploaded successfully!');
        print('🌐 Image URL: $imageUrl');

        // Check if widget is still valid
        if (!mounted || _isDisposed) {
          print('Widget disposed during upload, cleaning up...');
          return;
        }

        // Update status for next step
        if (!_isDisposed && mounted) {
          setState(() => _uploadStatus = 'Creating post...');
        }
      } else {
        print('📝 Creating text-only post');
      }

      final currentProfileImage = await _fetchCurrentUserProfileImage();

      // Create post object
      final post = Post(
        id: const Uuid().v4(),
        userId: widget.userId,
        userName: widget.userName,
        imageUrl: imageUrl,
        videoUrl: null,
        caption: _captionController.text.trim(),
        likes: [],
        comments: [],
        timestamp: DateTime.now(),
        location: _locationController.text.trim().isNotEmpty
            ? _locationController.text.trim()
            : null,
      );

      print('📝 Post object created');
      print('👤 User: ${widget.userName}');
      print('📝 Caption: ${_captionController.text.trim()}');
      print('📍 Location: ${_locationController.text.trim()}');
      print('🖼️ Has image: ${imageUrl != null}');

      // Save to Firestore
      if (!_isDisposed && mounted) {
        setState(() => _uploadStatus = 'Saving to database...');
      }

      await _postRepository.createPost(post);
      print('✅ Post saved to Firestore successfully!');

      // Return success only if we're still mounted
      if (!_isDisposed && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Post created successfully!'),
            backgroundColor: Colors.green,
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 2),
          ),
        );

        // Delay slightly to show success message
        await Future.delayed(const Duration(milliseconds: 500));

        Navigator.pop(context, true);
      }

    } on TimeoutException catch (e) {
      print('⏰ Upload timeout: $e');

      if (!_isDisposed && mounted) {
        _showError('Upload timed out. Please try again.');
      }
    } on FirebaseException catch (e) {
      print('🔥 Firebase Storage Error: ${e.code} - ${e.message}');
      print('📋 Error details: ${e.stackTrace}');

      if (!_isDisposed && mounted) {
        if (e.code == 'cancelled') {
          print('⏹️ Upload cancelled by user');
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Upload cancelled'),
              backgroundColor: Colors.orange,
              duration: Duration(seconds: 2),
            ),
          );
        } else if (e.code == 'unauthenticated' || e.code == 'unauthorized') {
          _showError('Authentication error. Please log in again.');
        } else if (e.code == 'object-not-found') {
          _showError('Storage bucket not found. Please contact support.');
        } else if (e.code == 'quota-exceeded') {
          _showError('Storage quota exceeded. Please delete some old posts.');
        } else {
          _showError('Upload failed: ${e.message ?? 'Unknown Firebase error'}');
        }
      }
    } catch (e) {
      print('❌ Error creating post: $e');
      print('📋 Stack trace: ${e.toString()}');

      // Don't show error if we're disposing or cancelled
      if (!_isDisposed && mounted) {
        if (e.toString().contains('cancel') || e.toString().contains('dispose')) {
          print('⏹️ Upload cancelled or widget disposed');
        } else {
          // Extract the first line of the error for user display
          final errorLines = e.toString().split('\n');
          final userMessage = errorLines.isNotEmpty ? errorLines[0] : 'Unknown error';
          _showError('Failed to create post: $userMessage');
        }
      }
    } finally {
      print('🔚 Create post process finished');

      // Clean up references
      _uploadTask = null;
      _uploadSubscription?.cancel();
      _uploadSubscription = null;

      // Only update state if we're still mounted and not disposing
      if (!_isDisposed && mounted) {
        setState(() {
          _isUploading = false;
          _uploadProgress = 0.0;
          _uploadStatus = null;
        });
      }
    }
  }

  // ✅ FIXED: Simplified image upload method
  Future<String?> _uploadImageToStorage(File imageFile) async {
    try {
      // Generate unique filename
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final extension = imageFile.path.split('.').last.toLowerCase();
      final fileName = 'post_${widget.userId}_$timestamp.$extension';
      final storagePath = 'posts/${widget.userId}/$fileName';

      print('📤 Uploading to: $storagePath');

      // Create reference with your specific bucket
      final storageRef = FirebaseStorage.instanceFor(
        bucket: 'gs://socialmedia-2213c.firebasestorage.app',
      ).ref().child(storagePath);

      // Set metadata
      final metadata = SettableMetadata(
        contentType: _getContentType(extension),
        customMetadata: {
          'uploadedBy': widget.userId,
          'timestamp': timestamp.toString(),
        },
      );

      // Create upload task
      _uploadTask = storageRef.putFile(imageFile, metadata);

      // Track progress
      _uploadSubscription = _uploadTask!.snapshotEvents.listen((TaskSnapshot snapshot) {
        if (snapshot.bytesTransferred > 0 && snapshot.totalBytes > 0) {
          final progress = snapshot.bytesTransferred / snapshot.totalBytes;
          if (!_isDisposed && mounted) {
            setState(() {
              _uploadProgress = progress;
              _uploadStatus = 'Uploading: ${(progress * 100).toStringAsFixed(0)}%';
            });
          }
        }
      });

      // Wait for upload to complete
      final snapshot = await _uploadTask!;

      if (snapshot.state == TaskState.success) {
        // Get download URL
        final downloadUrl = await storageRef.getDownloadURL();
        return downloadUrl;
      } else {
        throw FirebaseException(
          plugin: 'storage',
          code: 'upload-failed',
          message: 'Upload failed with state: ${snapshot.state}',
        );
      }
    } catch (e) {
      print('❌ Image upload error: $e');
      rethrow;
    }
  }

  String _getContentType(String extension) {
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

  void _showError(String message) {
    if (!mounted || _isDisposed) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.red,
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 3),
      ),
    );
  }

  void _clearImage() {
    if (!mounted || _isDisposed || _isUploading) return;

    setState(() {
      _selectedImage = null;
      _uploadStatus = null;
    });
  }

  void _cancelUpload() {
    print('Cancelling upload...');

    if (_uploadTask != null) {
      _uploadTask!.cancel().then((_) {
        print('Upload task cancelled successfully');
      }).catchError((error) {
        print('Error cancelling upload task: $error');
      });
      _uploadTask = null;
    }

    if (_uploadSubscription != null) {
      _uploadSubscription!.cancel();
      _uploadSubscription = null;
    }

    if (!_isDisposed && mounted) {
      setState(() {
        _isUploading = false;
        _uploadProgress = 0.0;
        _uploadStatus = 'Cancelled';
      });

      // Clear cancellation message after a delay
      Future.delayed(const Duration(seconds: 1), () {
        if (!_isDisposed && mounted) {
          setState(() {
            _uploadStatus = null;
          });
        }
      });
    }
  }

  Widget _buildUploadProgress() {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Stack(
          alignment: Alignment.center,
          children: [
            SizedBox(
              width: 80,
              height: 80,
              child: CircularProgressIndicator(
                value: _uploadProgress > 0 ? _uploadProgress : null,
                strokeWidth: 4,
                valueColor: AlwaysStoppedAnimation<Color>(
                  Theme.of(context).primaryColor,
                ),
                backgroundColor: Colors.grey[200],
              ),
            ),
            if (_uploadProgress > 0)
              Text(
                '${(_uploadProgress * 100).toStringAsFixed(0)}%',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: Colors.black87,
                ),
              ),
          ],
        ),
        const SizedBox(height: 20),
        if (_uploadStatus != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 32),
            child: Text(
              _uploadStatus!,
              style: const TextStyle(
                color: Colors.grey,
                fontSize: 16,
              ),
              textAlign: TextAlign.center,
            ),
          ),
        const SizedBox(height: 24),
        ElevatedButton(
          onPressed: _cancelUpload,
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.red,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 12),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
          ),
          child: const Text(
            'Cancel Upload',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
        ),
      ],
    );
  }

  Widget _buildImagePreview() {
    if (_selectedImage == null) return const SizedBox.shrink();

    return Column(
      children: [
        Stack(
          children: [
            Container(
              width: double.infinity,
              height: 300,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                image: DecorationImage(
                  image: FileImage(_selectedImage!),
                  fit: BoxFit.cover,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.1),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
            ),
            Positioned(
              top: 8,
              right: 8,
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.black.withOpacity(0.6),
                  shape: BoxShape.circle,
                ),
                child: IconButton(
                  icon: const Icon(Icons.close, color: Colors.white, size: 20),
                  onPressed: _isUploading ? null : _clearImage,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Create Post'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: _isUploading
              ? null
              : () {
            if (Navigator.canPop(context)) {
              Navigator.pop(context);
            }
          },
        ),
        actions: [
          if (!_isUploading)
            IconButton(
              icon: const Icon(Icons.check),
              onPressed: _createPost,
              tooltip: 'Create Post',
            ),
        ],
      ),
      body: GestureDetector(
        onTap: () => FocusScope.of(context).unfocus(),
        child: _isUploading
            ? Center(child: _buildUploadProgress())
            : SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // User info
              Row(
                children: [
                  CircleAvatar(
                    radius: 20,
                    backgroundImage: widget.userProfileImage != null
                        ? NetworkImage(widget.userProfileImage!)
                        : null,
                    child: widget.userProfileImage == null
                        ? const Icon(Icons.person)
                        : null,
                  ),
                  const SizedBox(width: 12),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.userName,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                      Text(
                        'Now',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey.shade600,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 20),

              // Image preview
              _buildImagePreview(),

              // Image selection button
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: _pickImage,
                  icon: Icon(
                    _selectedImage != null ? Icons.change_circle : Icons.add_photo_alternate,
                  ),
                  label: Text(
                    _selectedImage != null ? 'Change Image' : 'Add Image',
                    style: const TextStyle(fontSize: 16),
                  ),
                  style: ElevatedButton.styleFrom(
                    minimumSize: const Size(double.infinity, 50),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 24),
              const Divider(),
              const SizedBox(height: 16),

              // Caption field
              Text(
                'Caption',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: Colors.grey.shade700,
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _captionController,
                maxLines: 5,
                maxLength: 500,
                decoration: InputDecoration(
                  hintText: "What's on your mind?",
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide(color: Colors.grey.shade300),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide(color: Colors.grey.shade300),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide(color: Theme.of(context).primaryColor),
                  ),
                  filled: true,
                  fillColor: Colors.grey.shade50,
                ),
              ),

              const SizedBox(height: 20),

              // Location field
              Text(
                'Location (Optional)',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: Colors.grey.shade700,
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _locationController,
                decoration: InputDecoration(
                  hintText: 'Add location',
                  prefixIcon: const Icon(Icons.location_on),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide(color: Colors.grey.shade300),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide(color: Colors.grey.shade300),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide(color: Theme.of(context).primaryColor),
                  ),
                  filled: true,
                  fillColor: Colors.grey.shade50,
                ),
              ),

              const SizedBox(height: 32),

              // Post button
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _isUploading ? null : _createPost,
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    backgroundColor: Theme.of(context).primaryColor,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    elevation: 2,
                  ),
                  child: _isUploading
                      ? const SizedBox(
                    height: 24,
                    width: 24,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                      : const Text(
                    'Post',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 16),

              // Cancel button
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  onPressed: () => Navigator.pop(context),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  child: const Text(
                    'Cancel',
                    style: TextStyle(fontSize: 16),
                  ),
                ),
              ),

              // Debug info
              if (kDebugMode) ...[
                const SizedBox(height: 20),
                const Divider(),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Debug Info:',
                        style: TextStyle(
                          color: Colors.grey.shade600,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        'User ID: ${widget.userId}',
                        style: TextStyle(
                          color: Colors.grey.shade600,
                          fontSize: 12,
                        ),
                      ),
                      Text(
                        'Bucket: socialmedia-2213c.firebasestorage.app',
                        style: TextStyle(
                          color: Colors.grey.shade600,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    print('CreatePostPage disposing...');
    _isDisposed = true;

    // Cancel any ongoing upload
    _cancelUpload();

    // Dispose controllers
    _captionController.dispose();
    _locationController.dispose();

    super.dispose();
  }
}