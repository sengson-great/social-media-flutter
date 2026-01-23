// pages/user_profile_page.dart
import 'dart:async';
import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../model/user_model.dart';
import '../model/user_repository.dart';
import '../model/post_model.dart';
import '../model/post_repository.dart';
import '../services/chat_service.dart';
import '../services/follow_service.dart'; // You'll need to create this
import '../components/follow_button.dart'; // You'll need to create this
import 'ChatRoomPage.dart';
import 'PostDetailPage.dart';

class UserProfilePage extends StatefulWidget {
  final String userId;
  const UserProfilePage({super.key, required this.userId});

  @override
  State<UserProfilePage> createState() => _UserProfilePageState();
}

class _UserProfilePageState extends State<UserProfilePage> {
  final UserRepository _userRepository = UserRepository();
  final PostRepository _postRepository = PostRepository();
  final FollowService _followService = FollowService(); // For follow functionality
  final FirebaseAuth _auth = FirebaseAuth.instance;

  UserModel? _user;
  bool _isLoading = true;
  List<Post> _userPosts = [];
  StreamSubscription? _postsSubscription;
  bool _isFollowing = false;
  int _followersCount = 0;
  int _unreadMessagesCount = 0;

  bool get _isCurrentUser => _auth.currentUser?.uid == widget.userId;

  @override
  void initState() {
    super.initState();
    _loadUserData();
    _loadUserPosts();
    _checkFollowStatus();
    _loadFollowersCount();
    _loadUnreadMessagesCount();
  }

  @override
  void dispose() {
    _postsSubscription?.cancel();
    super.dispose();
  }

  Future<void> _loadUnreadMessagesCount() async {
    final chatService = ChatService();
    final chatRoomId = await chatService.getOrCreateChatRoom(widget.userId);

    final chatRoomDoc = await FirebaseFirestore.instance
        .collection('chatRooms')
        .doc(chatRoomId)
        .get();

    if (chatRoomDoc.exists) {
      final data = chatRoomDoc.data();
      final unreadCount = data?['unreadCount']?[chatService.currentUserId] ?? 0;

      setState(() {
        _unreadMessagesCount = unreadCount;
      });
    }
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

  Future<void> _checkFollowStatus() async {
    if (_isCurrentUser) return;

    try {
      final isFollowing = await _followService.isFollowing(widget.userId);
      setState(() {
        _isFollowing = isFollowing;
      });
    } catch (e) {
      print('Error checking follow status: $e');
    }
  }

  Future<void> _loadFollowersCount() async {
    try {
      final count = await _followService.getFollowersCount(widget.userId);
      setState(() {
        _followersCount = count;
      });
    } catch (e) {
      print('Error loading followers count: $e');
    }
  }

  Future<void> _startChat() async {
    final chatService = ChatService();

    try {
      // Show loading
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => const Center(
          child: CircularProgressIndicator(),
        ),
      );

      // Create or get chat room
      final chatRoomId = await chatService.getOrCreateChatRoom(widget.userId);

      // Close loading dialog
      Navigator.pop(context);

      // Navigate to chat room
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => ChatRoomPage(
            chatRoomId: chatRoomId,
            otherUserId: widget.userId,
            otherUserName: '${_user!.firstName} ${_user!.lastName}',
          ),
        ),
      );
    } catch (e) {
      // Close loading dialog
      Navigator.pop(context);

      // Show error
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to start chat: $e')),
      );
    }
  }

  void _onFollowChanged() {
    setState(() {
      _isFollowing = !_isFollowing;
      _followersCount += _isFollowing ? 1 : -1;
    });
  }

  // In your UserProfilePage class, replace these placeholder methods:

// 1. Fix _isBase64Image method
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

    return false; // ✅ ADDED return statement
  }

// 2. Fix _isValidNetworkUrl method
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

    return false; // ✅ ADDED return statement
  }

// 3. Fix _isFilePath method
  bool _isFilePath(String? url) {
    if (url == null || url.isEmpty) return false;
    return url.startsWith('file://'); // ✅ ADDED return statement
  }

// 4. Fix _buildProfileImage method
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
      try {
        String cleanBase64 = photoUrl;
        if (photoUrl.contains(',')) {
          cleanBase64 = photoUrl.split(',').last;
        }
        final bytes = base64Decode(cleanBase64);
        return CircleAvatar(
          radius: 70,
          backgroundImage: MemoryImage(bytes),
        );
      } catch (e) {
        print('Error decoding base64: $e');
        return CircleAvatar(
          radius: 70,
          backgroundColor: Colors.grey.shade300,
          child: const Icon(Icons.error, color: Colors.red),
        );
      }
    }

    // Handle network images
    if (_isValidNetworkUrl(photoUrl)) {
      return CircleAvatar(
        radius: 70,
        backgroundImage: NetworkImage(photoUrl),
        onBackgroundImageError: (exception, stackTrace) {
          print('Error loading profile image: $exception');
        },
      );
    }

    // Default fallback
    return CircleAvatar(
      radius: 70,
      backgroundColor: Colors.grey.shade300,
      child: const Icon(Icons.error_outline, color: Colors.red),
    );
  }

// 5. Fix _buildBackgroundImage method
  Widget _buildBackgroundImage() {
    final backgroundUrl = _user?.backgroundUrl;

    return Container(
      width: double.infinity,
      height: 200,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Colors.blue,
            Colors.purple,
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
        )
            : null,
      ),
    );
  }

// 6. Fix _buildPostGridItem method (complete implementation)
  Widget _buildPostGridItem(Post post, int index) {
    Widget imageWidget;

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
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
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
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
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

  Future<void> _refreshData() async {
    setState(() => _isLoading = true);
    await _loadUserData();
    _loadUserPosts();
    await _checkFollowStatus();
    await _loadFollowersCount();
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
          'No Posts',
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
            'This user hasn\'t shared any posts yet.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.grey.shade500),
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

    return Scaffold(
      appBar: AppBar(
        title: Text(_user?.firstName ?? 'Profile'),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      extendBodyBehindAppBar: true,
      body: RefreshIndicator(
        onRefresh: () async => _refreshData(),
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: Column(
                children: [
                  Stack(
                    clipBehavior: Clip.none,
                    children: [
                      // Background image
                      _buildBackgroundImage(),

                      // Back button overlay
                      Positioned(
                        top: MediaQuery.of(context).padding.top + 8,
                        left: 8,
                        child: Container(
                          decoration: BoxDecoration(
                            color: Colors.black.withOpacity(0.5),
                            shape: BoxShape.circle,
                          ),
                          child: IconButton(
                            icon: const Icon(Icons.arrow_back, color: Colors.white),
                            onPressed: () => Navigator.pop(context),
                          ),
                        ),
                      ),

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

                  const SizedBox(height: 86),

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

                  // Follow/Message buttons
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Expanded(
                          child: FollowButton(
                            targetUserId: widget.userId,
                            onFollowChanged: _onFollowChanged,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Stack(
                          children: [
                            OutlinedButton(
                              onPressed: () => _startChat(),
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
                            if (_unreadMessagesCount > 0)
                              Positioned(
                                top: 0,
                                right: 0,
                                child: Container(
                                  padding: const EdgeInsets.all(4),
                                  decoration: const BoxDecoration(
                                    color: Colors.red,
                                    shape: BoxShape.circle,
                                  ),
                                  child: Text(
                                    '$_unreadMessagesCount',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 10,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        )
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
                        StreamBuilder<int>(
                          stream: _followService.followersCountStream(widget.userId),
                          initialData: _followersCount,
                          builder: (context, snapshot) {
                            return _buildStatColumn('Followers', snapshot.data ?? 0);
                          },
                        ),
                        FutureBuilder<int>(
                          future: _followService.getFollowingCount(widget.userId),
                          builder: (context, snapshot) {
                            return _buildStatColumn('Following', snapshot.data ?? 0);
                          },
                        ),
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
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    crossAxisSpacing: 2,
                    mainAxisSpacing: 2,
                    childAspectRatio: 1,
                  ),
                  delegate: SliverChildBuilderDelegate(
                        (context, index) => _buildPostGridItem(_userPosts[index], index),
                    childCount: _userPosts.length,
                  ),
                ),
              )
            else
              SliverToBoxAdapter(
                child: _buildEmptyPostsState(),
              ),

            const SliverToBoxAdapter(
              child: SizedBox(height: 20),
            ),
          ],
        ),
      ),
    );
  }
}