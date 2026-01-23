import 'dart:io';
import 'package:flutter/material.dart';

import '../model/user_model.dart';
import '../model/user_repository.dart';
import '../services/image_service.dart';
import '../services/storage_service.dart';

class EditProfilePage extends StatefulWidget {
  final UserModel user;
  const EditProfilePage({super.key, required this.user});

  @override
  State<EditProfilePage> createState() => _EditProfilePageState();
}

class _EditProfilePageState extends State<EditProfilePage> {
  late UserModel _editedUser;
  final UserRepository _userRepository = UserRepository();
  final TextEditingController _firstNameController = TextEditingController();
  final TextEditingController _lastNameController = TextEditingController();
  final TextEditingController _bioController = TextEditingController();

  File? _selectedProfileImage;
  File? _selectedBackgroundImage;
  bool _isUploading = false;
  String? _uploadStatus;

  // NEW: Check if existing URLs are actually base64
  bool _isBase64Profile = false;
  bool _isBase64Background = false;

  @override
  void initState() {
    super.initState();
    _editedUser = widget.user;
    _firstNameController.text = widget.user.firstName ?? '';
    _lastNameController.text = widget.user.lastName ?? '';
    _bioController.text = widget.user.bio ?? '';

    // NEW: Check existing image URLs
    _checkExistingImages();
  }

  // NEW: Check if existing images are base64
  void _checkExistingImages() {
    if (_editedUser.photoUrl != null) {
      _isBase64Profile = StorageService.isBase64Image(_editedUser.photoUrl);
      if (_isBase64Profile) {
        print('⚠️ Existing profile image is base64');
      }
    }

    if (_editedUser.backgroundUrl != null) {
      _isBase64Background = StorageService.isBase64Image(_editedUser.backgroundUrl);
      if (_isBase64Background) {
        print('⚠️ Existing background image is base64');
      }
    }
  }

  Future<void> _pickProfileImage() async {
    if (_isUploading) return;

    try {
      final image = await ImageService.pickImage();
      if (image != null && mounted) {
        setState(() {
          _selectedProfileImage = image;
          _isBase64Profile = false; // New image is a file, not base64
        });
      }
    } catch (e) {
      print('Error picking profile image: $e');
      _showError('Failed to pick image: ${e.toString()}');
    }
  }

  Future<void> _pickBackgroundImage() async {
    if (_isUploading) return;

    try {
      final image = await ImageService.pickImage();
      if (image != null && mounted) {
        setState(() {
          _selectedBackgroundImage = image;
          _isBase64Background = false; // New image is a file, not base64
        });
      }
    } catch (e) {
      print('Error picking background image: $e');
      _showError('Failed to pick image: ${e.toString()}');
    }
  }

  // NEW: Fix base64 strings by uploading them to Storage
  Future<String?> _fixBase64Image(String base64String, String folder) async {
    try {
      print('🔄 Converting base64 to Storage...');

      // Check if it's really base64
      if (!StorageService.isBase64Image(base64String)) {
        print('❌ Not a valid base64 string');
        return null;
      }

      // Upload using StorageService
      final downloadUrl = await StorageService.uploadBase64Image(
        base64String: base64String,
        userId: _editedUser.uid!,
        folder: folder,
      );

      if (downloadUrl != null) {
        print('✅ Base64 converted to URL: $downloadUrl');
      } else {
        print('❌ Failed to convert base64');
      }

      return downloadUrl;
    } catch (e) {
      print('Error converting base64: $e');
      return null;
    }
  }

  Future<void> _saveProfile() async {
    if (!mounted) return;

    if (_firstNameController.text.isEmpty || _lastNameController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter your name')),
      );
      return;
    }

    setState(() {
      _isUploading = true;
      _uploadStatus = 'Saving changes...';
    });

    try {
      String? finalProfileUrl = _editedUser.photoUrl;
      String? finalBackgroundUrl = _editedUser.backgroundUrl;

      // NEW: Fix existing base64 profile image
      if (_isBase64Profile && _editedUser.photoUrl != null) {
        if (!mounted) return;
        setState(() => _uploadStatus = 'Processing profile image...');

        final fixedUrl = await _fixBase64Image(
            _editedUser.photoUrl!,
            'profile_pictures'
        );

        if (fixedUrl != null) {
          finalProfileUrl = fixedUrl;
          print('✅ Fixed base64 profile image');
        }
      }

      // NEW: Fix existing base64 background image
      if (_isBase64Background && _editedUser.backgroundUrl != null) {
        if (!mounted) return;
        setState(() => _uploadStatus = 'Processing background image...');

        final fixedUrl = await _fixBase64Image(
            _editedUser.backgroundUrl!,
            'backgrounds'
        );

        if (fixedUrl != null) {
          finalBackgroundUrl = fixedUrl;
          print('✅ Fixed base64 background image');
        }
      }

      // Upload NEW profile picture if selected
      if (_selectedProfileImage != null) {
        if (!mounted) return;
        setState(() => _uploadStatus = 'Uploading profile picture...');

        final profileUrl = await StorageService.uploadImage(
          imageFile: _selectedProfileImage!,
          userId: _editedUser.uid!,
          folder: 'profile_pictures',
        );

        if (profileUrl != null) {
          finalProfileUrl = profileUrl;
          print('✅ Uploaded new profile image');
        }
      }

      // Upload NEW background image if selected
      if (_selectedBackgroundImage != null) {
        if (!mounted) return;
        setState(() => _uploadStatus = 'Uploading background image...');

        final backgroundUrl = await StorageService.uploadImage(
          imageFile: _selectedBackgroundImage!,
          userId: _editedUser.uid!,
          folder: 'backgrounds',
        );

        if (backgroundUrl != null) {
          finalBackgroundUrl = backgroundUrl;
          print('✅ Uploaded new background image');
        }
      }

      // Update user info
      _editedUser = _editedUser.copyWith(
        firstName: _firstNameController.text,
        lastName: _lastNameController.text,
        bio: _bioController.text.isNotEmpty ? _bioController.text : null,
        photoUrl: finalProfileUrl,
        backgroundUrl: finalBackgroundUrl,
      );

      // Save to Firestore
      await _userRepository.updateUser(_editedUser);

      // Return updated user
      if (mounted) {
        Navigator.pop(context, _editedUser);
      }

    } catch (e) {
      print('Error saving profile: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isUploading = false;
          _uploadStatus = null;
        });
      }
    }
  }

  void _showError(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.red,
        duration: const Duration(seconds: 3),
      ),
    );
  }

  Widget _buildImagePreview(String? imageUrl, File? selectedFile, String label, VoidCallback onPick, bool isBase64) {
    return Column(
      children: [
        Text(
          label,
          style: const TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 14,
          ),
        ),

        // NEW: Warning for base64 images
        if (isBase64 && imageUrl != null && selectedFile == null)
          Container(
            margin: const EdgeInsets.only(bottom: 4),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: Colors.orange.shade100,
              borderRadius: BorderRadius.circular(4),
            ),
            child: Text(
              'Will be fixed',
              style: TextStyle(
                color: Colors.orange.shade800,
                fontSize: 10,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),

        const SizedBox(height: 4),

        GestureDetector(
          onTap: _isUploading ? null : onPick,
          child: Container(
            width: 120,
            height: 120,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              color: Colors.grey.shade200,
              border: Border.all(
                color: _isUploading ? Colors.grey.shade400 : Colors.grey.shade300,
              ),
            ),
            child: Stack(
              fit: StackFit.expand,
              children: [
                // Image
                if (selectedFile != null)
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.file(
                      selectedFile,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) {
                        return const Center(
                          child: Icon(Icons.error, color: Colors.red),
                        );
                      },
                    ),
                  )
                else if (imageUrl != null && imageUrl.isNotEmpty)
                  _buildImageWidget(imageUrl, isBase64)
                else
                  const Center(
                    child: Icon(Icons.add_a_photo, size: 40, color: Colors.grey),
                  ),

                // Overlay for clickability
                if (!_isUploading)
                  Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      color: Colors.black.withOpacity(0.3),
                    ),
                    child: const Center(
                      child: Icon(Icons.edit, color: Colors.white, size: 24),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // NEW: Build image widget with base64 support
  Widget _buildImageWidget(String imageUrl, bool isBase64) {
    if (isBase64) {
      // Show placeholder for base64 images
      return ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Container(
          color: Colors.orange.shade50,
          child: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.warning, color: Colors.orange.shade600, size: 30),
                const SizedBox(height: 8),
                Text(
                  'Base64',
                  style: TextStyle(
                    color: Colors.orange.shade800,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    } else {
      // Show network image for URLs
      return ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Image.network(
          imageUrl,
          fit: BoxFit.cover,
          loadingBuilder: (context, child, loadingProgress) {
            if (loadingProgress == null) return child;
            return Center(
              child: CircularProgressIndicator(
                value: loadingProgress.expectedTotalBytes != null
                    ? loadingProgress.cumulativeBytesLoaded /
                    loadingProgress.expectedTotalBytes!
                    : null,
              ),
            );
          },
          errorBuilder: (context, error, stackTrace) {
            return const Center(
              child: Icon(Icons.broken_image, color: Colors.grey),
            );
          },
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Edit Profile'),
        actions: [
          IconButton(
            icon: _isUploading
                ? const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
                : const Icon(Icons.check),
            onPressed: _isUploading ? null : _saveProfile,
            tooltip: 'Save Changes',
          ),
        ],
      ),
      body: _isUploading
          ? Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const CircularProgressIndicator(),
            const SizedBox(height: 16),
            if (_uploadStatus != null)
              Text(
                _uploadStatus!,
                style: const TextStyle(
                  color: Colors.grey,
                  fontSize: 16,
                ),
              ),
          ],
        ),
      )
          : SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Profile images section
            Center(
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      _buildImagePreview(
                        _editedUser.photoUrl,
                        _selectedProfileImage,
                        'Profile Picture',
                        _pickProfileImage,
                        _isBase64Profile,
                      ),
                      _buildImagePreview(
                        _editedUser.backgroundUrl,
                        _selectedBackgroundImage,
                        'Background',
                        _pickBackgroundImage,
                        _isBase64Background,
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Tap to change images',
                    style: TextStyle(
                      color: Colors.grey.shade600,
                      fontSize: 12,
                    ),
                  ),

                  // NEW: Base64 warning
                  if (_isBase64Profile || _isBase64Background)
                    Container(
                      margin: const EdgeInsets.only(top: 8),
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.orange.shade50,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.orange.shade200),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.info, color: Colors.orange.shade600, size: 16),
                          const SizedBox(width: 8),
                          Text(
                            'Base64 images will be converted to URLs',
                            style: TextStyle(
                              color: Colors.orange.shade800,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),

            const SizedBox(height: 24),
            const Divider(),
            const SizedBox(height: 16),

            // Name fields
            Text(
              'Personal Information',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: Colors.grey.shade700,
              ),
            ),
            const SizedBox(height: 12),

            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _firstNameController,
                    decoration: const InputDecoration(
                      labelText: 'First Name *',
                      border: OutlineInputBorder(),
                      prefixIcon: Icon(Icons.person),
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: TextField(
                    controller: _lastNameController,
                    decoration: const InputDecoration(
                      labelText: 'Last Name *',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 16),

            // Bio field
            TextField(
              controller: _bioController,
              maxLines: 4,
              maxLength: 200,
              decoration: const InputDecoration(
                labelText: 'Bio',
                border: OutlineInputBorder(),
                hintText: 'Tell us about yourself...',
                prefixIcon: Icon(Icons.description),
                alignLabelWithHint: true,
              ),
            ),

            const SizedBox(height: 32),

            // Save button
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _saveProfile,
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  backgroundColor: Theme.of(context).primaryColor,
                  foregroundColor: Colors.white,
                ),
                child: const Text(
                  'Save Changes',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ),
            ),

            const SizedBox(height: 16),

            // Cancel button
            SizedBox(
              width: double.infinity,
              child: TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text(
                  'Cancel',
                  style: TextStyle(color: Colors.grey),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    _firstNameController.dispose();
    _lastNameController.dispose();
    _bioController.dispose();
    super.dispose();
  }
}