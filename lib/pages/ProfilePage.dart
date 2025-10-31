import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../model/user_model.dart';
import '../model/user_repository.dart';
import 'EditProfilePage.dart';

class ProfilePage extends StatefulWidget {
  final String userId;
  const ProfilePage({super.key, required this.userId});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  final UserRepository _userRepository = UserRepository();
  UserModel? _user;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadUserData();
  }

  Future<void> _loadUserData() async {
    try {
      final userData = await _userRepository.getUser(widget.userId);
      setState(() {
        _user = userData;
        _isLoading = false;
      });
    } catch (e) {
      print('Error loading user data: $e');
      setState(() => _isLoading = false);
    }
  }

  // Check if this is the current user's profile
  bool get _isCurrentUser {
    final currentUser = FirebaseAuth.instance.currentUser;
    return currentUser != null && currentUser.uid == widget.userId;
  }

  // Helper method for profile image
  ImageProvider _getProfileImage() {
    if (_user?.photoUrl != null && _user!.photoUrl!.isNotEmpty) {
      return NetworkImage(_user!.photoUrl!);
    }
    return const AssetImage('assets/default_profile.png');
  }

  @override
  Widget build(BuildContext context) {
    double avatarRadius = 70;

    if (_isLoading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    if (_user == null) {
      return Scaffold(
        body: Center(child: Text('User not found')),
      );
    }

    return Scaffold(
      body: Stack(
        children: [
          SingleChildScrollView(
            child: Column(
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Image.asset(
                      'assets/default_background.jpg',
                      width: double.infinity,
                      height: 200,
                      fit: BoxFit.cover,
                    ),
                    Positioned(
                      left: MediaQuery.of(context).size.width / 2 - avatarRadius,
                      bottom: -avatarRadius,
                      child: Container(
                        width: avatarRadius * 2,
                        height: avatarRadius * 2,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: Colors.white,
                            width: 6,
                          ),
                        ),
                        child: CircleAvatar(
                          radius: avatarRadius,
                          backgroundImage: _getProfileImage(),
                        ),
                      ),
                    ),
                  ],
                ),
                SizedBox(height: avatarRadius + 16),
                // User name
                Text(
                  '${_user?.firstName ?? ''} ${_user?.lastName ?? ''}'.trim(),
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 16),

                // Only show Edit Profile button if it's the current user
                if (_isCurrentUser)
                  ElevatedButton(
                    onPressed: () => _navigateToEditProfile(),
                    child: const Text('Edit Profile'),
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(30),
                      ),
                    ),
                  ),

                const SizedBox(height: 16),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16.0),
                  child: Text(
                    _user?.bio ?? 'No bio yet',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 14,
                      color: Colors.grey[700],
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // Stats section
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _buildStatColumn('Posts', _user?.posts ?? 0),
                    const SizedBox(width: 32),
                    _buildStatColumn('Followers', _user?.followers ?? 0),
                    const SizedBox(width: 32),
                    _buildStatColumn('Following', _user?.following ?? 0),
                  ],
                ),

                const SizedBox(height: 16),
                const Divider(),
                const SizedBox(height: 16),

                // Recent Posts section
                const Text(
                  'Recent Posts',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),

                // Posts list
                SizedBox(
                  height: 200,
                  child: ListView(
                    physics: const NeverScrollableScrollPhysics(),
                    children: [
                      _buildPostTile(
                        'https://picsum.photos/200/300',
                        'Post Title 1',
                        'This is a description of the first post.',
                      ),
                      _buildPostTile(
                        'https://picsum.photos/200/400',
                        'Post Title 2',
                        'This is a description of the second post.',
                      ),
                      _buildPostTile(
                        'https://picsum.photos/200/500',
                        'Post Title 3',
                        'This is a description of the third post.',
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 16),
                const Divider(),
                const SizedBox(height: 16),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatColumn(String label, int count) {
    return Column(
      children: [
        Text(
          count.toString(),
          style: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
          ),
        ),
        Text(
          label,
          style: const TextStyle(
            fontSize: 14,
            color: Colors.grey,
          ),
        ),
      ],
    );
  }

  Widget _buildPostTile(String imageUrl, String title, String subtitle) {
    return ListTile(
      leading: CircleAvatar(
        backgroundImage: NetworkImage(imageUrl),
      ),
      title: Text(title),
      subtitle: Text(subtitle),
    );
  }

  void _navigateToEditProfile() async {
    if (_user == null) return;

    // Navigate to EditProfilePage and wait for the result
    final updatedUser = await Navigator.push<UserModel>(
      context,
      MaterialPageRoute(
        builder: (context) => EditProfilePage(user: _user!),
      ),
    );

    // If the user updated their profile, refresh the data
    if (updatedUser != null && mounted) {
      setState(() {
        _user = updatedUser;
      });
    }
  }
}