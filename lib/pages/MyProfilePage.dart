import 'dart:async';
import 'dart:convert'; // Add this import for base64
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../model/user_model.dart';
import '../model/user_repository.dart';
import '../model/post_model.dart';
import '../model/post_repository.dart';
import 'EditProfilePage.dart';
import 'PostDetailPage.dart';
import 'CreatePostPage.dart';

class MyProfilePage extends StatefulWidget {
  final String userId;
  const MyProfilePage({super.key, required this.userId});

  @override
  State<MyProfilePage> createState() => _MyProfilePageState();
}

class _MyProfilePageState extends State<MyProfilePage> {
  final UserRepository _userRepository = UserRepository();
  final PostRepository _postRepository = PostRepository();

  UserModel? _user;
  bool _isLoading = true;
  List<Post> _userPosts = [];
  StreamSubscription? _postsSubscription;

  @override
  void initState() {
    super.initState();
    _loadUserData();
    _loadUserPosts();
  }

  @override
  void dispose() {
    _postsSubscription?.cancel();
    super.dispose();
  }

  Future<void> _loadUserData() async {
    try {
      final userData = await _userRepository.getUser(widget.userId);
      setState(() {
        _user = userData;
      });
    } catch (e) {
      print('Error loading user data: $e');
    }
  }

  void _loadUserPosts() {
    _postsSubscription = _postRepository
        .getPostsByUser(widget.userId)
        .listen((posts) {
      setState(() {
        _userPosts = posts;
        _isLoading = false;
      });
    }, onError: (error) {
      print('Error loading posts: $error');
      setState(() => _isLoading = false);
    });
  }

  // Check if this is the current user's profile
  bool get _isCurrentUser {
    final currentUser = FirebaseAuth.instance.currentUser;
    return currentUser != null && currentUser.uid == widget.userId;
  }

  // Check if a string is a base64 image
  bool _isBase64Image(String? url) {
    if (url == null || url.isEmpty) return false;

    // Base64 JPEG starts with /9j/
    if (url.startsWith('/9j/') || url.startsWith('data:image/jpeg;base64,/9j/')) {
      return true;
    }

    // Base64 PNG starts with iVBORw0KGgo
    if (url.startsWith('iVBORw0KGgo') || url.startsWith('data:image/png;base64,iVBORw0KGgo')) {
      return true;
    }

    // Check for data URI pattern
    if (url.startsWith('data:image/')) {
      return true;
    }

    // Long string without protocol might be base64
    if (url.length > 100 && !url.contains('://') && !url.contains('.')) {
      return true;
    }

    return false;
  }

  // Check if a string is a valid network URL
  bool _isValidNetworkUrl(String? url) {
    if (url == null || url.isEmpty) return false;

    // Valid URL patterns
    if (url.startsWith('http://') ||
        url.startsWith('https://') ||
        url.startsWith('gs://') ||
        url.contains('firebasestorage.googleapis.com') ||
        url.contains('firebaseapp.com')) {
      return true;
    }

    return false;
  }

  // Check if a string is a file path
  bool _isFilePath(String? url) {
    if (url == null || url.isEmpty) return false;
    return url.startsWith('file://');
  }

  // Build profile image widget with proper error handling
  Widget _buildProfileImage() {
    final photoUrl = _user?.photoUrl;

    if (photoUrl == null || photoUrl.isEmpty) {
      return CircleAvatar(
        radius: 70,
        backgroundColor: Colors.grey.shade300,
        child: Icon(
          Icons.person,
          size: 60,
          color: Colors.grey.shade600,
        ),
      );
    }

    // Handle base64 images
    if (_isBase64Image(photoUrl)) {
      return CircleAvatar(
        radius: 70,
        backgroundColor: Colors.grey.shade300,
        child: _buildBase64Image(photoUrl),
      );
    }

    // Handle file paths
    if (_isFilePath(photoUrl)) {
      return CircleAvatar(
        radius: 70,
        backgroundColor: Colors.grey.shade300,
        child: Icon(
          Icons.warning,
          size: 40,
          color: Colors.orange.shade600,
        ),
      );
    }

    // Handle network images with proper error handling
    if (_isValidNetworkUrl(photoUrl)) {
      return CircleAvatar(
        radius: 70,
        backgroundImage: NetworkImage(photoUrl),
        onBackgroundImageError: (exception, stackTrace) {
          print('Error loading network profile image: $exception');
          print('URL: $photoUrl');
        },
        child: photoUrl.isNotEmpty ? null : const Icon(Icons.person),
      );
    }

    // Default fallback
    return CircleAvatar(
      radius: 70,
      backgroundColor: Colors.grey.shade300,
      child: const Icon(Icons.error_outline, color: Colors.red),
    );
  }

  // Widget for displaying base64 images
  Widget _buildBase64Image(String base64String) {
    try {
      // Clean the base64 string
      String cleanBase64 = base64String;

      // Remove data URI prefix if present
      if (base64String.contains(',')) {
        cleanBase64 = base64String.split(',').last;
      }

      // Decode base64
      final bytes = base64Decode(cleanBase64);

      return CircleAvatar(
        radius: 70,
        backgroundImage: MemoryImage(bytes),
        child: const SizedBox.shrink(),
      );
    } catch (e) {
      print('Error decoding base64 image: $e');
      return Icon(
        Icons.broken_image,
        size: 50,
        color: Colors.grey.shade600,
      );
    }
  }

  // Build background image widget with proper error handling
  Widget _buildBackgroundImage() {
    final backgroundUrl = _user?.backgroundUrl;

    return Container(
      width: double.infinity,
      height: 200,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Colors.blue.shade300,
            Colors.purple.shade300,
          ],
        ),
        image: backgroundUrl != null &&
            backgroundUrl.isNotEmpty &&
            _isValidNetworkUrl(backgroundUrl)
            ? DecorationImage(
          image: NetworkImage(backgroundUrl),
          fit: BoxFit.cover,
          colorFilter: ColorFilter.mode(
            Colors.black.withOpacity(0.3),
            BlendMode.darken,
          ),
          onError: (exception, stackTrace) {
            print('Error loading background image: $exception');
          },
        )
            : null,
      ),
    );
  }

  // Build post grid item with proper image URL handling
  Widget _buildPostGridItem(Post post, int index) {
    Widget? imageWidget;

    // Check if imageUrl is valid
    if (post.imageUrl != null && post.imageUrl!.isNotEmpty) {
      if (_isValidNetworkUrl(post.imageUrl)) {
        imageWidget = Image.network(
          post.imageUrl!,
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
            return Container(
              color: Colors.grey.shade100,
              child: const Icon(
                Icons.broken_image,
                size: 40,
                color: Colors.grey,
              ),
            );
          },
        );
      } else {
        // Invalid URL - show placeholder
        imageWidget = Container(
          color: Colors.grey.shade100,
          child: const Icon(
            Icons.error_outline,
            size: 40,
            color: Colors.red,
          ),
        );
      }
    } else {
      // No image
      imageWidget = Container(
        color: Colors.grey.shade100,
        child: const Icon(
          Icons.photo,
          size: 40,
          color: Colors.grey,
        ),
      );
    }

    return GestureDetector(
      onTap: () => _navigateToPostDetail(post),
      child: Container(
        decoration: BoxDecoration(
          border: Border.all(color: Colors.grey.shade300),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Post image
            imageWidget,

            // Video indicator
            if (post.videoUrl != null && post.videoUrl!.isNotEmpty)
              Positioned(
                top: 4,
                right: 4,
                child: Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: Colors.black.withOpacity(0.6),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.videocam,
                    color: Colors.white,
                    size: 16,
                  ),
                ),
              ),

            // Like count overlay
            if (post.likes.isNotEmpty)
              Positioned(
                bottom: 4,
                left: 4,
                child: Container(
                  padding:
                  const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: Colors.black.withOpacity(0.6),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.favorite,
                        color: Colors.white,
                        size: 12,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '${post.likes.length}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ),

            // Comment count overlay
            if (post.comments.isNotEmpty)
              Positioned(
                bottom: 4,
                right: 4,
                child: Container(
                  padding:
                  const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: Colors.black.withOpacity(0.6),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.comment,
                        color: Colors.white,
                        size: 12,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '${post.comments.length}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  void _navigateToPostDetail(Post post) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => PostDetailPage(post: post),
      ),
    );
  }

  void _navigateToCreatePost() async {
    if (_user == null) return;

    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => CreatePostPage(
          userId: widget.userId,
          userName: '${_user!.firstName} ${_user!.lastName}',
          userProfileImage: _user!.photoUrl,
        ),
      ),
    );

    if (result == true && mounted) {
      // Refresh posts
      _loadUserPosts();
      // Refresh user data (post count might have changed)
      _loadUserData();
    }
  }

  void _navigateToEditProfile() async {
    if (_user == null) return;

    // Log the current photoUrl for debugging
    print('Current photoUrl before edit: ${_user!.photoUrl}');

    final updatedUser = await Navigator.push<UserModel>(
      context,
      MaterialPageRoute(
        builder: (context) => EditProfilePage(user: _user!),
      ),
    );

    if (updatedUser != null && mounted) {
      print('Updated photoUrl: ${updatedUser.photoUrl}');
      setState(() {
        _user = updatedUser;
      });
    }
  }

  Future<void> _refreshData() async {
    setState(() => _isLoading = true);
    await _loadUserData();
    _loadUserPosts();
  }

  Widget _buildLoadingState() {
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(
              valueColor: AlwaysStoppedAnimation<Color>(
                Theme.of(context).primaryColor,
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Loading profile...',
              style: TextStyle(color: Colors.grey),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatColumn(String label, int count) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          _formatNumber(count),
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: Theme.of(context).primaryColor,
          ),
        ),
        const SizedBox(height: 4),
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

  String _formatNumber(int number) {
    if (number < 1000) return number.toString();
    if (number < 1000000) return '${(number / 1000).toStringAsFixed(1)}K';
    return '${(number / 1000000).toStringAsFixed(1)}M';
  }

  Widget _buildEmptyPostsState() {
    return Column(
      children: [
        const SizedBox(height: 20),
        Icon(
          Icons.photo_library,
          size: 80,
          color: Colors.grey.shade300,
        ),
        const SizedBox(height: 16),
        Text(
          _isCurrentUser ? 'No Posts Yet' : 'No Posts',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: Colors.grey.shade600,
          ),
        ),
        const SizedBox(height: 8),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 40),
          child: Text(
            _isCurrentUser
                ? 'Share your first moment with the world!'
                : 'This user hasn\'t shared any posts yet.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.grey.shade500),
          ),
        ),
        const SizedBox(height: 20),
        if (_isCurrentUser)
          ElevatedButton.icon(
            onPressed: _navigateToCreatePost,
            icon: const Icon(Icons.add_a_photo),
            label: const Text('Create Your First Post'),
            style: ElevatedButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
            ),
          ),
        const SizedBox(height: 20),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return _buildLoadingState();
    }

    if (_user == null) {
      return _buildLoadingState();
    }

    // Log user data for debugging
    print('User photoUrl: ${_user!.photoUrl}');
    print('Is base64: ${_isBase64Image(_user!.photoUrl)}');
    print('Is valid network URL: ${_isValidNetworkUrl(_user!.photoUrl)}');
    print('Is file path: ${_isFilePath(_user!.photoUrl)}');

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      extendBodyBehindAppBar: true,
      body: RefreshIndicator(
        onRefresh: () async => _refreshData(),
        child: CustomScrollView(
          slivers: [
            // Header section
            SliverToBoxAdapter(
              child: Column(
                children: [
                  Stack(
                    clipBehavior: Clip.none,
                    children: [
                      // Background image
                      _buildBackgroundImage(),

                      // Profile picture overlay
                      Positioned(
                        left: MediaQuery.of(context).size.width / 2 - 70,
                        bottom: -70,
                        child: Container(
                          width: 140,
                          height: 140,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: Colors.white,
                              width: 6,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withOpacity(0.2),
                                blurRadius: 8,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: _buildProfileImage(),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 86), // Space for profile image

                  // User name
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Text(
                      '${_user!.firstName} ${_user!.lastName}',
                      style: const TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.bold,
                      ),
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),

                  const SizedBox(height: 8),

                  // Bio
                  if (_user!.bio != null && _user!.bio!.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      child: Text(
                        _user!.bio!,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 15,
                          color: Colors.grey.shade700,
                          height: 1.4,
                        ),
                      ),
                    ),

                  const SizedBox(height: 20),

                  // Action buttons
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (_isCurrentUser)
                          Expanded(
                            child: ElevatedButton.icon(
                              onPressed: _navigateToEditProfile,
                              icon: const Icon(Icons.edit, size: 18),
                              label: const Text('Edit Profile'),
                              style: ElevatedButton.styleFrom(
                                padding:
                                const EdgeInsets.symmetric(vertical: 12),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(25),
                                ),
                              ),
                            ),
                          ),

                        if (_isCurrentUser) const SizedBox(width: 12),

                        if (_isCurrentUser)
                          Expanded(
                            child: ElevatedButton.icon(
                              onPressed: _navigateToCreatePost,
                              icon: const Icon(Icons.add, size: 18),
                              label: const Text('New Post'),
                              style: ElevatedButton.styleFrom(
                                padding:
                                const EdgeInsets.symmetric(vertical: 12),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(25),
                                ),
                                backgroundColor: Theme.of(context).primaryColor,
                                foregroundColor: Colors.white,
                              ),
                            ),
                          ),

                        if (!_isCurrentUser)
                          Expanded(
                            child: ElevatedButton(
                              onPressed: () {
                                // Follow/Unfollow functionality
                              },
                              child: Text(_user!.followers != null &&
                                  _user!.followers! > 0
                                  ? 'Following'
                                  : 'Follow'),
                              style: ElevatedButton.styleFrom(
                                padding:
                                const EdgeInsets.symmetric(vertical: 12),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(25),
                                ),
                              ),
                            ),
                          ),

                        if (!_isCurrentUser) const SizedBox(width: 12),

                        if (!_isCurrentUser)
                          OutlinedButton(
                            onPressed: () {
                              // Message functionality
                            },
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 24,
                                vertical: 12,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(25),
                              ),
                            ),
                            child: const Text('Message'),
                          ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 24),

                  // Stats section
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 40),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        _buildStatColumn('Posts', _userPosts.length),
                        _buildStatColumn(
                            'Followers', _user?.followers ?? 0),
                        _buildStatColumn(
                            'Following', _user?.following ?? 0),
                      ],
                    ),
                  ),

                  const SizedBox(height: 24),
                  const Divider(height: 1),
                  const SizedBox(height: 16),
                ],
              ),
            ),

            // Posts grid section
            if (_userPosts.isNotEmpty)
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                sliver: SliverGrid(
                  gridDelegate:
                  const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    crossAxisSpacing: 2,
                    mainAxisSpacing: 2,
                    childAspectRatio: 1,
                  ),
                  delegate: SliverChildBuilderDelegate(
                        (context, index) =>
                        _buildPostGridItem(_userPosts[index], index),
                    childCount: _userPosts.length,
                  ),
                ),
              )
            else
              SliverToBoxAdapter(
                child: _buildEmptyPostsState(),
              ),

            // Bottom padding
            const SliverToBoxAdapter(
              child: SizedBox(height: 20),
            ),
          ],
        ),
      ),

      // Floating action button for creating posts (only for current user)
      floatingActionButton: _isCurrentUser
          ? FloatingActionButton(
        onPressed: _navigateToCreatePost,
        backgroundColor: Theme.of(context).primaryColor,
        child: const Icon(Icons.add, color: Colors.white),
      )
          : null,
    );
  }
}