// services/post_repository.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:socialmedia/model/user_repository.dart';
import 'package:uuid/uuid.dart';
import 'post_model.dart';
import 'user_model.dart';

class PostRepository {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final UserRepository? _userRepository;

  // ✅ ADD THIS COLLECTION REFERENCE
  CollectionReference get _postsCollection => _firestore.collection('posts');

  PostRepository({UserRepository? userRepository})
      : _userRepository = userRepository;

  // ========== POST CRUD METHODS ==========

  Future<void> createPost(Post post) async {
    try {
      final postData = post.toMap();

      if (!postData.containsKey('comments')) {
        postData['comments'] = [];
      }

      postData['commentCount'] = 0;

      await _postsCollection.doc(post.id).set(postData);

      if (_userRepository != null) {
        await _updateUserPostCount(post.userId, 1);
      }

      print('✅ Post created successfully!');

    } catch (e) {
      print('❌ Error creating post: $e');
      rethrow;
    }
  }

  Future<Post?> getPost(String postId) async {
    try {
      final doc = await _postsCollection.doc(postId).get();
      if (doc.exists) {
        final data = doc.data() as Map<String, dynamic>;
        return Post.fromMap({
          'id': doc.id,
          ...data,
        });
      }
      return null;
    } catch (e) {
      print('❌ Error getting post: $e');
      return null;
    }
  }

  // ✅ ADD DELETE POST METHOD
  Future<void> deletePost(String postId) async {
    try {
      print('🗑️ Deleting post: $postId');

      final postDoc = await _postsCollection.doc(postId).get();
      if (!postDoc.exists) {
        throw Exception('Post $postId not found');
      }

      final postData = postDoc.data() as Map<String, dynamic>;
      final userId = postData['userId'] as String?;

      if (userId != null && _userRepository != null) {
        await _updateUserPostCount(userId, -1);
      }

      await _postsCollection.doc(postId).delete();

      print('✅ Post deleted successfully!');

    } catch (e) {
      print('❌ Error deleting post: $e');
      rethrow;
    }
  }

  Future<void> updatePost(Post post) async {
    try {
      await _postsCollection.doc(post.id).update(post.toMap());
      print('✅ Post updated successfully!');
    } catch (e) {
      print('❌ Error updating post: $e');
      rethrow;
    }
  }

  // ========== COMMENT METHODS ==========

  Future<void> addComment({
    required String postId,
    required String userId,
    required String userName, // This should be full name
    required String text,
    String? userProfileImage,
  }) async {
    try {
      final comment = {
        'id': const Uuid().v4(),
        'userId': userId,
        'userName': userName, // This should be "John Smith" not "john123"
        'text': text,
        'timestamp': DateTime.now().toUtc().toIso8601String(),
        'userProfileImage': userProfileImage,
      };

      await FirebaseFirestore.instance
          .collection('posts')
          .doc(postId)
          .update({
        'comments': FieldValue.arrayUnion([comment]),
      });
    } catch (e) {
      print('Error adding comment: $e');
      rethrow;
    }
  }

  Stream<List<Comment>> getCommentsStream(String postId) {
    return _postsCollection
        .doc(postId)
        .snapshots()
        .map((snapshot) {
      if (!snapshot.exists) return [];

      final data = snapshot.data() as Map<String, dynamic>;
      final commentsData = data['comments'] as List<dynamic>? ?? [];

      return commentsData
          .map((commentMap) {
        try {
          final map = commentMap as Map<String, dynamic>;
          return Comment(
            id: map['id']?.toString() ?? '',
            userId: map['userId']?.toString() ?? '',
            userName: map['userName']?.toString() ?? 'Unknown',
            text: map['text']?.toString() ?? '',
            timestamp: _parseTimestamp(map['timestamp']),
          );
        } catch (e) {
          print('⚠️ Error parsing comment: $e');
          return null;
        }
      })
          .where((comment) => comment != null)
          .cast<Comment>()
          .toList();
    });
  }

  static DateTime _parseTimestamp(dynamic timestamp) {
    try {
      if (timestamp is Timestamp) {
        return timestamp.toDate();
      } else if (timestamp is String) {
        return DateTime.parse(timestamp);
      } else if (timestamp is int) {
        return DateTime.fromMillisecondsSinceEpoch(timestamp);
      } else if (timestamp is Map) {
        final seconds = timestamp['_seconds'] as int? ?? 0;
        return DateTime.fromMillisecondsSinceEpoch(seconds * 1000);
      } else {
        return DateTime.now();
      }
    } catch (e) {
      return DateTime.now();
    }
  }

  Future<void> deleteComment({
    required String postId,
    required String commentId,
  }) async {
    try {
      print('🗑️ Deleting comment $commentId from post $postId');

      final postDoc = await _postsCollection.doc(postId).get();
      if (!postDoc.exists) return;

      final postData = postDoc.data() as Map<String, dynamic>;
      final currentComments = postData['comments'] as List<dynamic>? ?? [];

      final updatedComments = currentComments.where((commentMap) {
        final map = commentMap as Map<String, dynamic>;
        return map['id']?.toString() != commentId;
      }).toList();

      await _postsCollection.doc(postId).update({
        'comments': updatedComments,
        'commentCount': FieldValue.increment(-1),
      });

      print('✅ Comment deleted successfully!');

    } catch (e) {
      print('❌ Error deleting comment: $e');
      rethrow;
    }
  }

  // ========== LIKE METHODS ==========

  Future<void> toggleLike(String postId, String userId) async {
    try {
      final postRef = _postsCollection.doc(postId);

      await _firestore.runTransaction((transaction) async {
        final postDoc = await transaction.get(postRef);
        if (!postDoc.exists) return;

        final data = postDoc.data() as Map<String, dynamic>;
        final likes = List<String>.from(data['likes'] ?? []);

        if (likes.contains(userId)) {
          likes.remove(userId);
        } else {
          likes.add(userId);
        }

        transaction.update(postRef, {'likes': likes});
      });

      print('✅ Like toggled successfully!');

    } catch (e) {
      print('❌ Error toggling like: $e');
      rethrow;
    }
  }

  // ========== QUERY METHODS ==========

  Stream<List<Post>> getAllPosts() {
    return _postsCollection
        .orderBy('timestamp', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs
        .map((doc) {
      try {
        final data = doc.data() as Map<String, dynamic>;

        if (!data.containsKey('comments')) {
          data['comments'] = [];
        }

        return Post.fromMap({
          'id': doc.id,
          ...data,
        });

      } catch (e) {
        print('❌ Error parsing post ${doc.id}: $e');
        return Post(
          id: doc.id,
          userId: 'error',
          userName: 'Error',
          caption: 'Error loading post',
          timestamp: DateTime.now(),
          likes: [],
          comments: [],
        );
      }
    })
        .toList());
  }

  Stream<List<Post>> getPostsByUser(String userId) {
    return _postsCollection
        .where('userId', isEqualTo: userId)
        .orderBy('timestamp', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs
        .map((doc) => Post.fromMap({
      'id': doc.id,
      ...doc.data() as Map<String, dynamic>,
    }))
        .toList());
  }

  // ========== HELPER METHODS ==========

  Future<void> _updateUserPostCount(String userId, int change) async {
    if (_userRepository == null) {
      print('⚠️ UserRepository not available, skipping post count update');
      return;
    }

    try {
      final user = await _userRepository!.getUser(userId);
      if (user != null) {
        final currentPosts = user.posts ?? 0;
        final updatedPosts = currentPosts + change;

        final updatedUser = UserModel(
          uid: user.uid,
          firstName: user.firstName,
          lastName: user.lastName,
          photoUrl: user.photoUrl,
          backgroundUrl: user.backgroundUrl,
          bio: user.bio,
          posts: updatedPosts,
          followers: user.followers,
          following: user.following,
        );

        await _userRepository!.updateUser(updatedUser);

        print('✅ User post count updated: $updatedPosts');
      }
    } catch (e) {
      print('❌ Error updating user post count: $e');
    }
  }
}