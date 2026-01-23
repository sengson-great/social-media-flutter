import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import '../components/comments_bottom_sheet.dart';
import '../model/post_model.dart';
import '../services/post_service.dart';
import '../components/post_card.dart';
import 'MyProfilePage.dart';
import 'UserProfilePage.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {

  @override
  Widget build(BuildContext context) {
    final String? currentUserId = FirebaseAuth.instance.currentUser?.uid;
    return Scaffold(
      body: StreamBuilder<List<Post>>(
        stream: PostService().getAllPosts(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.error, color: Colors.red, size: 50),
                  const SizedBox(height: 16),
                  Text('Error: ${snapshot.error}'),
                ],
              ),
            );
          }

          if (!snapshot.hasData || snapshot.data!.isEmpty) {
            return const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.post_add, size: 64, color: Colors.grey),
                  SizedBox(height: 16),
                  Text('No posts yet'),
                  Text('Be the first to post!'),
                ],
              ),
            );
          }

          final posts = snapshot.data!;

          return ListView.builder(
            itemCount: posts.length,
            itemBuilder: (context, index) {
              final post = posts[index];
              final isLiked = currentUserId != null &&
                  post.likes.contains(currentUserId);

              return PostCard(
                post: post,
                onLike: () => _likePost(context, post),
                onComment: () => _showComments(context, post),
                onShare: () => _sharePost(context, post),
                onTap: () => _viewPostDetails(context, post),
                onUserTap: () => _viewUserProfile(context, post.userId),
                isLiked: isLiked,
              );
            },
          );
        },
      ),
    );
  }

  void _viewUserProfile(BuildContext context, String userId) {
    final currentUserId = FirebaseAuth.instance.currentUser?.uid;

    if (userId == currentUserId) {
      // Navigate to own profile (MyProfilePage)
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => const MyProfilePage(userId: '',),
        ),
      );
    } else {
      // Navigate to other user's profile (UserProfilePage)
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => UserProfilePage(userId: userId),
        ),
      );
    }
  }

  Future<void> _likePost(BuildContext context, Post post) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      _showLoginPrompt(context);
      return;
    }

    final bool wasLiked = post.likes.contains(user.uid);

    try {
      await PostService().toggleLike(post.id, user.uid);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(wasLiked ? 'Post unliked' : 'Post liked!'),
          backgroundColor: wasLiked ? Colors.grey : Colors.pink,
          duration: const Duration(seconds: 1),
        ),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _sharePost(BuildContext context, Post post) async {
    try {
      // Share using share_plus package
      await Share.share(
        'Check out this post by ${post.userName}: ${post.caption}',
        subject: 'Post by ${post.userName}',
      );

      // Optional: Track share in Firebase
      await PostService().incrementShareCount(post.id);
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to share: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  void _showComments(BuildContext context, Post post) {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      _showLoginPrompt(context);
      return;
    }

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (context) => CommentsBottomSheet(postId: post.id),
    );
  }

  void _viewPostDetails(BuildContext context, Post post) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => Scaffold(
          appBar: AppBar(
            title: const Text('Post Details'),
          ),
          body: SingleChildScrollView(
            child: PostCard(
              post: post,
              onLike: () => _likePost(context, post),
              onComment: () => _showComments(context, post),
              onShare: () => _sharePost(context, post),
            ),
          ),
        ),
      ),
    );
  }

  void _showLoginPrompt(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Login Required'),
        content: const Text('You need to log in to perform this action.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              // Navigate to login screen
              // Navigator.push(context, MaterialPageRoute(builder: (context) => LoginPage()));
            },
            child: const Text('Log In'),
          ),
        ],
      ),
    );
  }

  void _navigateToCreatePost(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      _showLoginPrompt(context);
      return;
    }

    // Navigate to create post screen
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Create post screen coming soon!'),
        duration: Duration(seconds: 2),
      ),
    );
  }
}