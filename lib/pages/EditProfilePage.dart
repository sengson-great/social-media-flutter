import 'dart:io';
import 'package:flutter/material.dart';
import 'package:socialmedia/model/user_model.dart';
import 'package:socialmedia/model/user_repository.dart';
import 'package:socialmedia/services/image_service.dart';

class EditProfilePage extends StatefulWidget {
  final UserModel user;
  const EditProfilePage({super.key, required this.user});

  @override
  State<EditProfilePage> createState() => _EditProfilePageState();
}

class _EditProfilePageState extends State<EditProfilePage> {
  late TextEditingController _firstNameController;
  late TextEditingController _lastNameController;
  late TextEditingController _bioController;
  final UserRepository _userRepo = UserRepository();

  File? _profileImage;
  File? _backgroundImage;
  bool _isLoading = false;
  double? _profileImageSizeKB;
  double? _backgroundImageSizeKB;

  @override
  void initState() {
    super.initState();
    _firstNameController = TextEditingController(text: widget.user.firstName);
    _lastNameController = TextEditingController(text: widget.user.lastName);
    _bioController = TextEditingController(text: widget.user.bio ?? '');
  }

  @override
  void dispose() {
    _firstNameController.dispose();
    _lastNameController.dispose();
    _bioController.dispose();
    super.dispose();
  }

  Future<void> _pickProfileImage() async {
    final image = await ImageService.pickImage();
    if (image != null) {
      // Convert to check size
      final base64 = await ImageService.fileToBase64(image);
      if (base64 != null) {
        setState(() {
          _profileImage = image;
          _profileImageSizeKB = ImageService.getBase64SizeKB(base64);
        });
      }
    }
  }

  Future<void> _pickBackgroundImage() async {
    final image = await ImageService.pickImage();
    if (image != null) {
      // Convert to check size
      final base64 = await ImageService.fileToBase64(image);
      if (base64 != null) {
        setState(() {
          _backgroundImage = image;
          _backgroundImageSizeKB = ImageService.getBase64SizeKB(base64);
        });
      }
    }
  }

  Future<void> _saveProfile() async {
    if (_isLoading) return;

    if (_firstNameController.text.trim().isEmpty) {
      _showError('Please enter your first name');
      return;
    }

    setState(() => _isLoading = true);

    try {
      String? profileBase64 = widget.user.photoUrl;
      String? backgroundBase64 = widget.user.backgroundUrl;

      // Convert profile image to Base64 if selected
      if (_profileImage != null) {
        profileBase64 = await ImageService.fileToBase64(_profileImage!);
        if (profileBase64 == null) {
          throw Exception('Failed to process profile image');
        }

        // Check size again before saving
        if (ImageService.getBase64SizeKB(profileBase64) > 900) {
          throw Exception('Profile image is too large. Please choose a smaller image.');
        }
      }

      // Convert background image to Base64 if selected
      if (_backgroundImage != null) {
        backgroundBase64 = await ImageService.fileToBase64(_backgroundImage!);
        if (backgroundBase64 == null) {
          throw Exception('Failed to process background image');
        }

        // Check size again before saving
        if (ImageService.getBase64SizeKB(backgroundBase64) > 900) {
          throw Exception('Background image is too large. Please choose a smaller image.');
        }
      }

      final updatedUser = widget.user.copyWith(
        firstName: _firstNameController.text.trim(),
        lastName: _lastNameController.text.trim(),
        bio: _bioController.text.trim(),
        photoUrl: profileBase64,
        backgroundUrl: backgroundBase64,
      );

      await _userRepo.updateUser(updatedUser);

      if (mounted) {
        Navigator.pop(context, updatedUser);
        _showSuccess('Profile updated successfully!');
      }
    } catch (e) {
      if (mounted) {
        _showError('Failed to update profile: $e');
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.red,
        duration: const Duration(seconds: 5),
      ),
    );
  }

  void _showSuccess(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.green,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Edit Profile'),
        actions: [
          _isLoading
              ? const Padding(
            padding: EdgeInsets.all(16.0),
            child: CircularProgressIndicator(),
          )
              : IconButton(
            icon: const Icon(Icons.save),
            onPressed: _saveProfile,
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            // Size warnings
            if (_profileImageSizeKB != null && _profileImageSizeKB! > 500)
              _buildSizeWarning('Profile image: ${_profileImageSizeKB!.toStringAsFixed(1)} KB'),

            if (_backgroundImageSizeKB != null && _backgroundImageSizeKB! > 500)
              _buildSizeWarning('Background image: ${_backgroundImageSizeKB!.toStringAsFixed(1)} KB'),

            // Background Image
            Stack(
              children: [
                GestureDetector(
                  onTap: _pickBackgroundImage,
                  child: Container(
                    height: 200,
                    width: double.infinity,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      color: Colors.grey[300],
                      image: _getBackgroundDecoration(),
                    ),
                    child: _hasBackgroundImage()
                        ? null
                        : const Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.camera_alt, size: 50, color: Colors.grey),
                        SizedBox(height: 8),
                        Text('Tap to add background', style: TextStyle(color: Colors.grey)),
                      ],
                    ),
                  ),
                ),
                if (_backgroundImage != null)
                  Positioned(
                    top: 8,
                    right: 8,
                    child: Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: Colors.green,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Icon(Icons.check, color: Colors.white, size: 20),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 20),

            // Profile Image
            Stack(
              alignment: Alignment.bottomRight,
              children: [
                GestureDetector(
                  onTap: _pickProfileImage,
                  child: CircleAvatar(
                    radius: 60,
                    backgroundColor: Colors.grey[300],
                    backgroundImage: _getProfileImage(),
                    child: _hasProfileImage()
                        ? null
                        : const Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.camera_alt, size: 40, color: Colors.grey),
                        SizedBox(height: 4),
                        Text('Add', style: TextStyle(color: Colors.grey, fontSize: 12)),
                      ],
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.blue,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 3),
                  ),
                  child: const Icon(
                    Icons.camera_alt,
                    color: Colors.white,
                    size: 20,
                  ),
                ),
                if (_profileImage != null)
                  Positioned(
                    top: 0,
                    right: 0,
                    child: Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: Colors.green,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 2),
                      ),
                      child: const Icon(Icons.check, color: Colors.white, size: 16),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 20),

            // Form Fields
            TextField(
              controller: _firstNameController,
              decoration: const InputDecoration(
                labelText: 'First Name',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.person),
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _lastNameController,
              decoration: const InputDecoration(
                labelText: 'Last Name',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.person_outline),
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _bioController,
              decoration: const InputDecoration(
                labelText: 'Bio',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.info),
                hintText: 'Tell us about yourself...',
              ),
              maxLines: 3,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSizeWarning(String message) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(8),
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: Colors.orange[50],
        border: Border.all(color: Colors.orange),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          const Icon(Icons.warning, color: Colors.orange, size: 16),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(color: Colors.orange, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }

  bool _hasProfileImage() {
    return _profileImage != null ||
        (widget.user.photoUrl != null && widget.user.photoUrl!.isNotEmpty);
  }

  bool _hasBackgroundImage() {
    return _backgroundImage != null ||
        (widget.user.backgroundUrl != null && widget.user.backgroundUrl!.isNotEmpty);
  }

  ImageProvider? _getProfileImage() {
    if (_profileImage != null) return FileImage(_profileImage!);
    if (widget.user.photoUrl != null && widget.user.photoUrl!.isNotEmpty) {
      return ImageService.base64ToMemoryImage(widget.user.photoUrl);
    }
    return null;
  }

  DecorationImage? _getBackgroundDecoration() {
    if (_backgroundImage != null) {
      return DecorationImage(
        image: FileImage(_backgroundImage!),
        fit: BoxFit.cover,
      );
    }
    if (widget.user.backgroundUrl != null && widget.user.backgroundUrl!.isNotEmpty) {
      final memoryImage = ImageService.base64ToMemoryImage(widget.user.backgroundUrl);
      if (memoryImage != null) {
        return DecorationImage(
          image: memoryImage,
          fit: BoxFit.cover,
        );
      }
    }
    return null;
  }
}