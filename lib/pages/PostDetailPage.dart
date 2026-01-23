import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';
import 'package:video_player/video_player.dart';
import 'package:chewie/chewie.dart';

import '../components/PostProfileAvatar.dart';
import '../model/post_model.dart';
import '../model/post_repository.dart';
import '../model/user_repository.dart';
import 'MyProfilePage.dart';

class PostDetailPage extends StatefulWidget {
  final Post post;
  const PostDetailPage({super.key, required this.post});

  @override
  State<PostDetailPage> createState() => _PostDetailPageState();
}

class _PostDetailPageState extends State<PostDetailPage> {
  final PostRepository _postRepository = PostRepository();
  final UserRepository _userRepository = UserRepository();
  final TextEditingController _commentController = TextEditingController();

  late Post _post;
  VideoPlayerController? _videoController;
  ChewieController? _chewieController;
  bool _isLiked = false;
  bool _isLoading = true;
  bool _isVideoInitialized = false;

  @override
  void initState() {
    super.initState();
    _post = widget.post;
    _checkIfLiked();
    _initializeVideo();
  }

  void _checkIfLiked() {
    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser != null) {
      setState(() {
        _isLiked = _post.likes.contains(currentUser.uid);
      });
    }
    setState(() => _isLoading = false);
  }

  void _initializeVideo() {
    if (_post.videoUrl != null && _post.videoUrl!.isNotEmpty) {
      _videoController = VideoPlayerController.networkUrl(
        Uri.parse(_post.videoUrl!),
      );

      _videoController!.initialize().then((_) {
        setState(() {
          _isVideoInitialized = true;
          _chewieController = ChewieController(
            videoPlayerController: _videoController!,
            autoPlay: false,
            looping: false,
            showControls: true,
          );
        });
      }).catchError((error) {
        print('Error initializing video: $error');
      });
    }
  }

  Future<void> _toggleLike() async {
    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) return;

    try {
      await _postRepository.toggleLike(_post.id, currentUser.uid);

      // Update local state
      setState(() {
        if (_isLiked) {
          _post = _post.copyWith(
            likes: List<String>.from(_post.likes)..remove(currentUser.uid),
          );
        } else {
          _post = _post.copyWith(
            likes: List<String>.from(_post.likes)..add(currentUser.uid),
          );
        }
        _isLiked = !_isLiked;
      });
    } catch (e) {
      print('Error toggling like: $e');
    }
  }

  Future<void> _addComment() async {
    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('You must be logged in to comment')),
      );
      return;
    }

    final commentText = _commentController.text.trim();
    if (commentText.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Comment cannot be empty')),
      );
      return;
    }

    try {
      // Get user info
      final user = await _userRepository.getUser(currentUser.uid);
      if (user == null) {
        throw Exception('User not found');
      }

      // ✅ CORRECTED: Use named parameters
      await _postRepository.addComment(
        postId: _post.id,
        userId: currentUser.uid,
        userName: '${user.firstName} ${user.lastName}',
        userProfileImage: user.photoUrl, // Can be null
        text: commentText,
      );

      // Create local comment for UI update
      final newComment = Comment(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        userId: currentUser.uid,
        userName: '${user.firstName} ${user.lastName}',
        text: commentText,
        timestamp: DateTime.now(),
      );

      // Update UI
      setState(() {
        _post = _post.copyWith(
          comments: [..._post.comments, newComment],
        );
        _commentController.clear();
      });

      // Hide keyboard
      FocusScope.of(context).unfocus();

      print('✅ Comment added successfully!');

    } catch (e) {
      print('❌ Error adding comment: $e');

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to add comment: ${e.toString()}'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _deleteComment(String commentId) async {
    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) return;

    try {
      // ✅ Use the deleteComment method
      await _postRepository.deleteComment(
        postId: _post.id,
        commentId: commentId,
      );

      // Update local state
      setState(() {
        _post = _post.copyWith(
          comments: _post.comments.where((c) => c.id != commentId).toList(),
        );
      });

      print('✅ Comment deleted successfully!');

    } catch (e) {
      print('❌ Error deleting comment: $e');

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to delete comment: ${e.toString()}'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _deletePost() async {
    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null || currentUser.uid != _post.userId) return;

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Post'),
        content: const Text('Are you sure you want to delete this post?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(context); // Close dialog
              try {
                await _postRepository.deletePost(_post.id);
                Navigator.pop(context, true); // Return to profile
              } catch (e) {
                print('Error deleting post: $e');
              }
            },
            child: const Text('Delete', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  void _navigateToUserProfile() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => MyProfilePage(userId: _post.userId),
      ),
    );
  }

  String _formatDate(DateTime date) {
    final now = DateTime.now();
    final difference = now.difference(date);

    if (difference.inMinutes < 1) return 'Just now';
    if (difference.inHours < 1) return '${difference.inMinutes}m';
    if (difference.inDays < 1) return '${difference.inHours}h';
    if (difference.inDays < 7) return '${difference.inDays}d';

    return DateFormat('MMM d, y').format(date);
  }

  @override
  void dispose() {
    _videoController?.dispose();
    _chewieController?.dispose();
    _commentController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Post'),
        actions: [
          // Delete button (only for post owner)
          if (FirebaseAuth.instance.currentUser?.uid == _post.userId)
            IconButton(
              icon: const Icon(Icons.delete),
              onPressed: _deletePost,
              tooltip: 'Delete Post',
            ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Fixed height media section
            Container(
              height: MediaQuery.of(context).size.height * 0.4,
              child: _post.imageUrl != null && _post.imageUrl!.isNotEmpty
                  ? Image.network(
                _post.imageUrl!,
                width: double.infinity,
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
                    color: Colors.grey[200],
                    child: const Center(
                      child: Icon(Icons.broken_image,
                          size: 50, color: Colors.grey),
                    ),
                  );
                },
              )
                  : _post.videoUrl != null && _post.videoUrl!.isNotEmpty
                  ? _isVideoInitialized && _chewieController != null
                  ? Chewie(controller: _chewieController!)
                  : const Center(child: CircularProgressIndicator())
                  : Container(
                color: Colors.grey[200],
                child: const Center(
                  child: Icon(Icons.image,
                      size: 100, color: Colors.grey),
                ),
              ),
            ),

            // Scrollable content section
            Expanded(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Post header
                    ListTile(
                      leading: GestureDetector(
                        onTap: _navigateToUserProfile,
                        child: PostProfileAvatar(userId: ''),
                      ),
                      title: GestureDetector(
                        onTap: _navigateToUserProfile,
                        child: Text(
                          _post.userName,
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                      subtitle: Row(
                        children: [
                          if (_post.location != null)
                            Row(
                              children: [
                                const Icon(Icons.location_on, size: 14),
                                const SizedBox(width: 4),
                                Text(_post.location!),
                                const SizedBox(width: 8),
                              ],
                            ),
                          Text(_formatDate(_post.timestamp)),
                        ],
                      ),
                    ),

                    // Post caption
                    if (_post.caption.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 8),
                        child: Text(
                          _post.caption,
                          style: const TextStyle(fontSize: 16),
                        ),
                      ),

                    // Post actions
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        children: [
                          // Like button
                          IconButton(
                            icon: Icon(
                              _isLiked
                                  ? Icons.favorite
                                  : Icons.favorite_border,
                              color: _isLiked ? Colors.red : null,
                            ),
                            onPressed: _toggleLike,
                          ),
                          Text('${_post.likes.length}'),
                          const SizedBox(width: 16),
                          // Comment button
                          const Icon(Icons.comment),
                          Text('${_post.comments.length}'),
                          const Spacer(),
                          // Share button
                          IconButton(
                            icon: const Icon(Icons.share),
                            onPressed: () {
                              // Implement share functionality
                            },
                          ),
                        ],
                      ),
                    ),

                    const Divider(),

                    // Comments section
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Comments',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 18,
                            ),
                          ),
                          const SizedBox(height: 16),
                          if (_post.comments.isEmpty)
                            const Center(
                              child: Padding(
                                padding: EdgeInsets.symmetric(vertical: 20),
                                child: Text(
                                  'No comments yet',
                                  style: TextStyle(color: Colors.grey),
                                ),
                              ),
                            )
                          else
                            ..._post.comments.map((comment) {
                              final isCommentOwner =
                                  comment.userId ==
                                      FirebaseAuth.instance.currentUser?.uid;
                              return _buildCommentTile(comment, isCommentOwner);
                            }).toList(),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Add comment input (fixed at bottom)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                border: Border(top: BorderSide(color: Colors.grey.shade300)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _commentController,
                      decoration: InputDecoration(
                        hintText: 'Add a comment...',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(20),
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                      ),
                      onSubmitted: (_) => _addComment(),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.send),
                    onPressed: _addComment,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Helper method to build comment tile
  Widget _buildCommentTile(Comment comment, bool isCommentOwner) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      elevation: 1,
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: Colors.grey[200],
          child: Text(
            comment.userName[0].toUpperCase(),
            style: const TextStyle(color: Colors.black54),
          ),
        ),
        title: Text(
          comment.userName,
          style: const TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 14,
          ),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(comment.text),
            const SizedBox(height: 4),
            Text(
              _formatDate(comment.timestamp),
              style: const TextStyle(
                fontSize: 12,
                color: Colors.grey,
              ),
            ),
          ],
        ),
        trailing: isCommentOwner
            ? IconButton(
          icon: const Icon(Icons.delete, size: 18),
          onPressed: () => _deleteComment(comment.id),
        )
            : null,
      ),
    );
  }
}