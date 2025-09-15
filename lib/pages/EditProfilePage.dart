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

  @override
  void initState() {
    super.initState();
    _firstNameController = TextEditingController(text: widget.user.firstName);
    _lastNameController = TextEditingController(text: widget.user.lastName);
    _bioController = TextEditingController(text: widget.user.bio);
  }

  @override
  void dispose() {
    _firstNameController.dispose();
    _lastNameController.dispose();
    _bioController.dispose();
    super.dispose();
  }

  Future<void> _saveProfile() async {
    setState(() => _isLoading = true);

    String? profileUrl = widget.user.photoUrl;
    String? backgroundUrl = widget.user.backgroundUrl;

    if (_profileImage != null) {
      profileUrl = await ImageService.uploadImage(
        image: _profileImage!,
        userId: widget.user.uid,
        type: 'profile',
      );
    }

    if (_backgroundImage != null) {
      backgroundUrl = await ImageService.uploadImage(
        image: _backgroundImage!,
        userId: widget.user.uid,
        type: 'background',
      );
    }

    final updatedUser = widget.user.copyWith(
      firstName: _firstNameController.text,
      lastName: _lastNameController.text,
      bio: _bioController.text,
      photoUrl: profileUrl,
      backgroundUrl: backgroundUrl,
    );

    await _userRepo.updateUser(updatedUser);
    if (mounted) Navigator.pop(context, updatedUser);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Edit Profile'),
        actions: [
          IconButton(
            icon: _isLoading
                ? const CircularProgressIndicator()
                : const Icon(Icons.save),
            onPressed: _isLoading ? null : _saveProfile,
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            // Background Image
            GestureDetector(
              onTap: () async {
                final image = await ImageService.pickImage();
                if (image != null) setState(() => _backgroundImage = image);
              },
              child: Container(
                height: 200,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(8),
                  image: DecorationImage(
                    image: _getBackgroundImage(),
                    fit: BoxFit.cover,
                  ),
                ),
                child: Stack(
                  children: [
                    if (_backgroundImage != null)
                      Positioned(
                        bottom: 8,
                        right: 8,
                        child: Container(
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            color: Colors.black54,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: const Icon(Icons.check, color: Colors.white),
                        ),
                      ),
                    const Center(
                      child: Icon(Icons.camera_alt, size: 40, color: Colors.white),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),

            // Profile Image
            Stack(
              alignment: Alignment.bottomRight,
              children: [
                GestureDetector(
                  onTap: () async {
                    final image = await ImageService.pickImage();
                    if (image != null) setState(() => _profileImage = image);
                  },
                  child: CircleAvatar(
                    radius: 50,
                    backgroundImage: _getProfileImage(),
                    child: _profileImage == null && widget.user.photoUrl == null
                        ? const Icon(Icons.camera_alt, size: 40)
                        : null,
                  ),
                ),
                if (_profileImage != null)
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: Colors.black54,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Icon(Icons.check, color: Colors.white, size: 16),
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
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _lastNameController,
              decoration: const InputDecoration(
                labelText: 'Last Name',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _bioController,
              decoration: const InputDecoration(
                labelText: 'Bio',
                border: OutlineInputBorder(),
              ),
              maxLines: 3,
            ),
          ],
        ),
      ),
    );
  }

  ImageProvider _getProfileImage() {
    if (_profileImage != null) return FileImage(_profileImage!);
    if (widget.user.photoUrl != null) return NetworkImage(widget.user.photoUrl!);
    return const AssetImage('assets/default_profile.png');
  }

  ImageProvider _getBackgroundImage() {
    if (_backgroundImage != null) return FileImage(_backgroundImage!);
    if (widget.user.backgroundUrl != null) return NetworkImage(widget.user.backgroundUrl!);
    return const AssetImage('assets/default_background.jpg');
  }
}