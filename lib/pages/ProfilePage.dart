import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../model/user_model.dart';
import '../model/user_repository.dart';
import 'EditProfilePage.dart';


class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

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
    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      final userData = await _userRepository.getUser(user.uid);
      setState(() {
        _user = userData;
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    double avatarRadius = 70;

    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_user == null) {
      return const Center(child: Text('User not found'));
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
                Image.asset('assets/default_background.jpg',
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
                      backgroundImage: _user?.photoUrl == null
                          ? NetworkImage(_user!.photoUrl!)
                          : const AssetImage('assets/default_profile.png')
                    ),
                  ),
                ),
              ],
            ),
            SizedBox(height: avatarRadius + 16),
                // Replace the current name Text widget with this:
                Text(
                  '${_user?.firstName ?? ''} ${_user?.lastName ?? ''}'.trim(),
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                  ),
                ),
            const SizedBox(height: 16),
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
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Column(
                    children: [
                      Text(
                        '${_user?.posts ?? 0}',
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const Text('Posts'),
                    ],
                  ),
                  const SizedBox(width: 32),
                  Column(
                    children: [
                      Text(
                        '${_user?.followers ?? 0}',
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const Text('Followers'),
                    ],
                  ),
                  const SizedBox(width: 32),
                  Column(
                    children: [
                      Text(
                        '${_user?.following ?? 0}',
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const Text('Following'),
                    ],
                  ),
                ],
              ),
              SizedBox(height: 16),
              Divider(),
              SizedBox(height: 16),
              Text(
                'Recent Posts',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              SizedBox(height: 8),
              // Removed Expanded and replaced with a Column with fixed height
              SizedBox(
                height: 200, // Fixed height for the posts section
                child: ListView(
                  physics: NeverScrollableScrollPhysics(), // Disable scrolling inside the list
                  children: [
                    ListTile(
                      leading: CircleAvatar(
                        backgroundImage: NetworkImage('https://picsum.photos/200/300'),
                      ),
                      title: Text('Post Title 1'),
                      subtitle: Text('This is a description of the first post.'),
                    ),
                    ListTile(
                      leading: CircleAvatar(
                        backgroundImage: NetworkImage('https://picsum.photos/200/400'),
                      ),
                      title: Text('Post Title 2'),
                      subtitle: Text('This is a description of the second post.'),
                    ),
                    ListTile(
                      leading: CircleAvatar(
                        backgroundImage: NetworkImage('https://picsum.photos/200/500'),
                      ),
                      title: Text('Post Title 3'),
                      subtitle: Text('This is a description of the third post.'),
                    ),
                  ],
                ),
              ),
              SizedBox(height: 16),
              Divider(),
              SizedBox(height: 16),
              ],
            ),
          ),
        ],
      ),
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