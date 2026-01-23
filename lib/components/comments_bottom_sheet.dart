import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../model/post_repository.dart';
import '../model/post_model.dart';
import '../model/user_repository.dart';
import '../model/user_model.dart';
import '../widgets/comment_widget.dart';

class CommentsBottomSheet extends StatefulWidget {
  final String postId;

  const CommentsBottomSheet({super.key, required this.postId});

  @override
  State<CommentsBottomSheet> createState() => _CommentsBottomSheetState();
}

class _CommentsBottomSheetState extends State<CommentsBottomSheet> {
  final TextEditingController _commentController = TextEditingController();
  final PostRepository _postRepository = PostRepository();
  final UserRepository _userRepository = UserRepository();
  final FirebaseAuth _auth = FirebaseAuth.instance;
  late Stream<List<Comment>> _commentsStream;

  // State variables
  User? _currentAuthUser;
  UserModel? _currentUserData;
  final Map<String, UserModel> _userCache = {};
  List<String> _loadingUserIds = [];

  @override
  void initState() {
    super.initState();
    print('🚀 CommentsBottomSheet initialized for post: ${widget.postId}');

    // Get current auth user
    _currentAuthUser = _auth.currentUser;

    // Load current user's full data from Firestore
    _loadCurrentUserData();

    // Listen for auth state changes
    _auth.authStateChanges().listen((user) {
      if (mounted) {
        setState(() {
          _currentAuthUser = user;
          print('👤 Auth state changed: ${user?.uid ?? "Logged out"}');
        });
        _loadCurrentUserData();
      }
    });

    _commentsStream = _postRepository.getCommentsStream(widget.postId);
  }

  Future<void> _loadCurrentUserData() async {
    if (_currentAuthUser == null) {
      setState(() => _currentUserData = null);
      return;
    }

    try {
      final userData = await _userRepository.getUser(_currentAuthUser!.uid);
      if (mounted) {
        setState(() => _currentUserData = userData);
        print('✅ Loaded user data: ${userData?.firstName} ${userData?.lastName}');
        print('✅ Profile image: ${userData?.photoUrl}');
      }
    } catch (e) {
      print('❌ Error loading user data: $e');
    }
  }

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: DraggableScrollableSheet(
        initialChildSize: 0.7,
        minChildSize: 0.4,
        maxChildSize: 0.9,
        expand: false,
        builder: (context, scrollController) {
          return Container(
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.only(
                topLeft: Radius.circular(20),
                topRight: Radius.circular(20),
              ),
            ),
            child: Column(
              children: [
                // Header
                _buildHeader(),

                // Comments List
                Expanded(
                  child: StreamBuilder<List<Comment>>(
                    stream: _commentsStream,
                    builder: (context, snapshot) {
                      if (snapshot.connectionState == ConnectionState.waiting) {
                        return const Center(child: CircularProgressIndicator());
                      }

                      if (snapshot.hasError) {
                        return _buildErrorState(snapshot.error!);
                      }

                      if (!snapshot.hasData || snapshot.data!.isEmpty) {
                        return _buildEmptyState();
                      }

                      return _buildCommentsList(snapshot.data!, scrollController);
                    },
                  ),
                ),

                // Comment Input
                _buildCommentInput(),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildHeader() {
    return Column(
      children: [
        Row(
          children: [
            const Text(
              'Comments',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(width: 8),
            StreamBuilder<List<Comment>>(
              stream: _commentsStream,
              builder: (context, snapshot) {
                final count = snapshot.hasData ? snapshot.data!.length : 0;
                return Text(
                  '($count)',
                  style: const TextStyle(fontSize: 18, color: Colors.grey),
                );
              },
            ),
            const Spacer(),

            IconButton(
              icon: const Icon(Icons.close),
              onPressed: () => Navigator.pop(context),
            ),
          ],
        ),

        // Status message
        StreamBuilder<List<Comment>>(
          stream: _commentsStream,
          builder: (context, snapshot) {
            if (!snapshot.hasData) return const SizedBox();

            final hasUsernames = snapshot.data!.any(
                    (comment) => !comment.userName.contains(' ') && comment.userName.isNotEmpty
            );

            if (hasUsernames) {
              return Container(
                margin: const EdgeInsets.only(top: 8),
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.orange.shade50,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    Icon(Icons.warning, color: Colors.orange.shade700, size: 16),
                    const SizedBox(width: 8),
                    Expanded(
                      child: const Text(
                        'Comments show usernames. Tap the wrench icon to fix.',
                        style: TextStyle(fontSize: 12),
                      ),
                    ),
                  ],
                ),
              );
            }
            return const SizedBox();
          },
        ),
      ],
    );
  }

  Future<void> fixAllCommentNames() async {
    print('🔄 Fixing all comment names...');

    final postsSnapshot = await FirebaseFirestore.instance
        .collection('posts')
        .get();

    int fixedCount = 0;

    for (final postDoc in postsSnapshot.docs) {
      final postData = postDoc.data();
      final comments = postData['comments'] as List<dynamic>?;

      if (comments == null || comments.isEmpty) continue;

      bool updated = false;
      final newComments = <Map<String, dynamic>>[];

      for (final comment in comments) {
        final commentMap = Map<String, dynamic>.from(comment);
        final userId = commentMap['userId'] as String?;

        if (userId != null) {
          try {
            final userDoc = await FirebaseFirestore.instance
                .collection('users')
                .doc(userId)
                .get();

            if (userDoc.exists) {
              final userData = userDoc.data()!;
              final firstName = userData['firstName'] as String? ?? '';
              final lastName = userData['lastName'] as String? ?? '';
              final fullName = '$firstName $lastName'.trim();

              // Check if comment has username instead of full name
              final currentName = commentMap['userName'] as String? ?? '';
              final isUsername = !currentName.contains(' ') && currentName.isNotEmpty;

              if (fullName.isNotEmpty && isUsername) {
                print('🔄 Fixing comment:');
                print('   User: $userId');
                print('   Old name: "$currentName"');
                print('   New name: "$fullName"');

                commentMap['userName'] = fullName;
                commentMap['userProfileImage'] = userData['photoUrl'];
                updated = true;
                fixedCount++;
              }
            }
          } catch (e) {
            print('❌ Error processing user $userId: $e');
          }
        }

        newComments.add(commentMap);
      }

      if (updated) {
        await postDoc.reference.update({
          'comments': newComments,
          'updatedAt': FieldValue.serverTimestamp(),
        });
        print('✅ Updated post: ${postDoc.id}');
      }
    }

    print('🎉 Fixed $fixedCount comments!');

    // Force refresh
    if (mounted) {
      setState(() {
        _commentsStream = _postRepository.getCommentsStream(widget.postId);
      });
    }
  }

  Widget _buildCommentsList(List<Comment> comments, ScrollController scrollController) {
    // SIMPLE: Just show comments without fetching users
    return ListView.builder(
      controller: scrollController,
      itemCount: comments.length,
      itemBuilder: (context, index) {
        final comment = comments[index];
        final isOwnComment = comment.userId == _currentAuthUser?.uid;

        return CommentWidget(
          comment: comment,
          isOwnComment: isOwnComment,
          onDelete: isOwnComment ? () => _deleteComment(comment.id) : null,
        );
      },
    );
  }

  String _getUserName(UserModel? user, Comment comment) {
    if (user != null) {
      final fullName = '${user.firstName ?? ''} ${user.lastName ?? ''}'.trim();
      if (fullName.isNotEmpty) return fullName;
    }
    return '';
  }

  Widget _buildErrorState(Object error) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error_outline, color: Colors.red, size: 50),
            const SizedBox(height: 16),
            const Text(
              'Error loading comments',
              style: TextStyle(fontSize: 16, color: Colors.red),
            ),
            const SizedBox(height: 8),
            Text(
              error.toString(),
              style: const TextStyle(color: Colors.grey, fontSize: 12),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return const Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.comment_outlined, size: 64, color: Colors.grey),
          SizedBox(height: 16),
          Text(
            'No comments yet',
            style: TextStyle(fontSize: 16, color: Colors.grey),
          ),
          Text(
            'Be the first to comment!',
            style: TextStyle(color: Colors.grey),
          ),
        ],
      ),
    );
  }

  Widget _buildCommentInput() {
    if (_currentAuthUser == null) {
      return _buildLoginPrompt();
    }

    if (_currentUserData == null) {
      return _buildLoadingUserData();
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: Colors.grey.shade300)),
      ),
      child: Row(
        children: [
          _buildUserAvatar(),
          const SizedBox(width: 12),
          Expanded(
            child: TextField(
              controller: _commentController,
              decoration: InputDecoration(
                hintText: 'Add a comment...',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(30),
                  borderSide: BorderSide.none,
                ),
                filled: true,
                fillColor: Colors.grey[100],
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              ),
              maxLines: null,
              textInputAction: TextInputAction.send,
              onSubmitted: (value) => _addComment(value.trim()),
            ),
          ),
          const SizedBox(width: 12),
          ValueListenableBuilder<TextEditingValue>(
            valueListenable: _commentController,
            builder: (context, value, child) {
              final hasText = value.text.trim().isNotEmpty;
              return ElevatedButton(
                onPressed: hasText ? () => _addComment(value.text.trim()) : null,
                style: ElevatedButton.styleFrom(
                  shape: const CircleBorder(),
                  padding: const EdgeInsets.all(12),
                  backgroundColor: hasText ? Colors.blue : Colors.grey[300],
                ),
                child: Icon(
                  Icons.send,
                  color: hasText ? Colors.white : Colors.grey[500],
                  size: 20,
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildLoginPrompt() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: Colors.grey.shade300)),
      ),
      child: Column(
        children: [
          Text('You need to log in to comment', style: TextStyle(color: Colors.grey[700])),
          const SizedBox(height: 12),
          ElevatedButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Log In'),
          ),
        ],
      ),
    );
  }

  Widget _buildLoadingUserData() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: Colors.grey.shade300)),
      ),
      child: const Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)),
          SizedBox(width: 12),
          Text('Loading user data...'),
        ],
      ),
    );
  }

  Widget _buildUserAvatar() {
    final photoUrl = _currentUserData?.photoUrl;

    return CircleAvatar(
      radius: 18,
      backgroundColor: Colors.grey[200],
      backgroundImage: photoUrl != null &&
          photoUrl.isNotEmpty &&
          photoUrl.startsWith('http')
          ? NetworkImage(photoUrl)
          : null,
      child: _buildAvatarChild(),
    );
  }

  Widget _buildAvatarChild() {
    final photoUrl = _currentUserData?.photoUrl;

    if (photoUrl != null &&
        photoUrl.isNotEmpty &&
        photoUrl.startsWith('http')) {
      return const SizedBox.shrink();
    }

    return Text(
      _getAvatarInitials(),
      style: const TextStyle(color: Colors.black54, fontWeight: FontWeight.bold),
    );
  }

  String _getAvatarInitials() {
    if (_currentUserData != null) {
      final firstName = _currentUserData!.firstName ?? '';
      final lastName = _currentUserData!.lastName ?? '';

      if (firstName.isNotEmpty && lastName.isNotEmpty) {
        return '${firstName[0]}${lastName[0]}'.toUpperCase();
      } else if (firstName.isNotEmpty) {
        return firstName[0].toUpperCase();
      } else if (lastName.isNotEmpty) {
        return lastName[0].toUpperCase();
      }
    }

    // Fallback to email or display name
    final emailFirstChar = _currentAuthUser?.email?.isNotEmpty == true
        ? _currentAuthUser!.email![0].toUpperCase()
        : 'U';

    return emailFirstChar;
  }

  Future<void> _addComment(String text) async {
    if (text.trim().isEmpty || _currentUserData == null) return;

    print('🎯 ADDING NEW COMMENT');
    print('   Current user: ${_currentAuthUser!.uid}');
    print('   UserModel: ${_currentUserData!.toMap()}');

    try {
      final commentText = text.trim();
      _commentController.clear();

      // FORCE get full name - check all possibilities
      String fullName = '';

      // Try UserModel first
      if (_currentUserData!.firstName != null || _currentUserData!.lastName != null) {
        fullName = '${_currentUserData!.firstName ?? ""} ${_currentUserData!.lastName ?? ""}'.trim();
        print('   Full name from UserModel: "$fullName"');
      }

      // If still empty, try to create from email
      if (fullName.isEmpty && _currentAuthUser!.email != null) {
        final emailParts = _currentAuthUser!.email!.split('@');
        fullName = emailParts[0];
        print('   Created name from email: "$fullName"');
      }

      // Last resort
      if (fullName.isEmpty) {
        fullName = 'User';
        print('   Using fallback: "$fullName"');
      }

      // Ensure it's saved as a proper name (not "User username")
      if (fullName == 'User' || !fullName.contains(' ')) {
        print('⚠️ WARNING: Not a proper full name: "$fullName"');
        // Try to update UserModel
        await _updateUserProfile();
        // Reload and try again
        await _loadCurrentUserData();
        return _addComment(text);
      }

      print('✅ FINAL name to save: "$fullName"');

      await _postRepository.addComment(
        postId: widget.postId,
        userId: _currentAuthUser!.uid,
        userName: fullName, // This MUST be a full name
        text: commentText,
        userProfileImage: _currentUserData!.photoUrl,
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Comment added as "$fullName"'),
            backgroundColor: Colors.green,
            duration: const Duration(seconds: 2),
          ),
        );
      }

    } catch (e) {
      print('❌ CRITICAL ERROR adding comment: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
      _commentController.text = text;
    }
  }

  Future<void> _updateUserProfile() async {
    try {
      print('🔄 Updating user profile...');

      // Get user's email to extract name
      final email = _currentAuthUser!.email;
      String firstName = 'User';
      String lastName = '';

      if (email != null) {
        final emailName = email.split('@')[0];
        final nameParts = emailName.split('.');
        if (nameParts.length >= 2) {
          firstName = nameParts[0];
          lastName = nameParts[1];
        } else {
          firstName = emailName;
        }
      }

      print('   Setting name to: $firstName $lastName');

      await FirebaseFirestore.instance
          .collection('users')
          .doc(_currentAuthUser!.uid)
          .update({
        'firstName': firstName,
        'lastName': lastName,
        'updatedAt': FieldValue.serverTimestamp(),
      });

      print('✅ User profile updated');
    } catch (e) {
      print('❌ Error updating profile: $e');
    }
  }

// Helper method to update UserModel with name
  Future<void> _updateUserWithName(String name) async {
    try {
      final nameParts = name.split(' ');
      final firstName = nameParts.isNotEmpty ? nameParts[0] : '';
      final lastName = nameParts.length > 1 ? nameParts.sublist(1).join(' ') : '';

      await FirebaseFirestore.instance
          .collection('users')
          .doc(_currentAuthUser!.uid)
          .update({
        'firstName': firstName,
        'lastName': lastName,
        'updatedAt': FieldValue.serverTimestamp(),
      });

      print('✅ Updated user with name: $firstName $lastName');
    } catch (e) {
      print('❌ Error updating user name: $e');
    }
  }

  Future<void> _deleteComment(String commentId) async {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Comment'),
        content: const Text('Are you sure?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(context);
              try {
                await _postRepository.deleteComment(
                  postId: widget.postId,
                  commentId: commentId,
                );
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Comment deleted'),
                      backgroundColor: Colors.green,
                    ),
                  );
                }
              } catch (e) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Failed: ${e.toString()}'),
                      backgroundColor: Colors.red,
                    ),
                  );
                }
              }
            },
            child: const Text('Delete', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }
}