// services/post_service.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../model/post_model.dart';

class PostService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  // Helper method to convert DocumentSnapshot to Post
  Post _documentToPost(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    return Post.fromMap({'id': doc.id, ...data});
  }

  // ========== POST CRUD METHODS ==========

  // Get all posts from all users, sorted by timestamp (newest first)
  Stream<List<Post>> getAllPosts() {
    return _firestore
        .collection('posts')
        .orderBy('timestamp', descending: true)
        .snapshots()
        .map((snapshot) =>
        snapshot.docs.map(_documentToPost).toList());
  }

  // Alternative: Get posts with pagination
  Future<List<Post>> getPostsPaginated({int limit = 10, DocumentSnapshot? lastDoc}) async {
    Query query = _firestore
        .collection('posts')
        .orderBy('timestamp', descending: true)
        .limit(limit);

    if (lastDoc != null) {
      query = query.startAfterDocument(lastDoc);
    }

    final snapshot = await query.get();
    return snapshot.docs.map(_documentToPost).toList();
  }

  // Get posts from specific users
  Stream<List<Post>> getPostsByUserIds(List<String> userIds) {
    if (userIds.isEmpty) return Stream.value([]);

    return _firestore
        .collection('posts')
        .where('userId', whereIn: userIds)
        .orderBy('timestamp', descending: true)
        .snapshots()
        .map((snapshot) =>
        snapshot.docs.map(_documentToPost).toList());
  }

  // Add a new post
  Future<String> addPost(Post post) async {
    try {
      final docRef = await _firestore.collection('posts').add(post.toMap());
      return docRef.id;
    } catch (e) {
      print('❌ Error adding post: $e');
      rethrow;
    }
  }

  // Update a post
  Future<void> updatePost(String postId, Map<String, dynamic> updates) async {
    try {
      await _firestore.collection('posts').doc(postId).update(updates);
      print('✅ Post updated: $postId');
    } catch (e) {
      print('❌ Error updating post: $e');
      rethrow;
    }
  }

  // Delete a post (with owner validation)
  Future<void> deletePost(String postId, String ownerUserId) async {
    try {
      final currentUser = _auth.currentUser;
      if (currentUser == null) {
        throw Exception('User must be logged in');
      }

      if (currentUser.uid != ownerUserId) {
        throw Exception('You can only delete your own posts');
      }

      await _firestore.collection('posts').doc(postId).delete();
      print('✅ Post deleted: $postId');
    } catch (e) {
      print('❌ Error deleting post: $e');
      rethrow;
    }
  }

  // Get single post by ID
  Stream<Post> getPostById(String postId) {
    return _firestore
        .collection('posts')
        .doc(postId)
        .snapshots()
        .map((doc) => _documentToPost(doc));
  }

  // ========== LIKE/UNLIKE FUNCTIONALITY ==========

  // Like or unlike a post
  Future<void> toggleLike(String postId, String uid) async {
    final currentUser = _auth.currentUser;
    if (currentUser == null) {
      throw Exception('User must be logged in');
    }

    try {
      final postRef = _firestore.collection('posts').doc(postId);

      await _firestore.runTransaction((transaction) async {
        final postDoc = await transaction.get(postRef);
        if (!postDoc.exists) {
          throw Exception('Post not found');
        }

        final data = postDoc.data() as Map<String, dynamic>;
        final likes = List<String>.from(data['likes'] ?? []);

        if (likes.contains(currentUser.uid)) {
          // Unlike
          likes.remove(currentUser.uid);
        } else {
          // Like
          likes.add(currentUser.uid);
        }

        transaction.update(postRef, {'likes': likes});
      });

      print('✅ Like toggled for post: $postId');
    } catch (e) {
      print('❌ Error toggling like: $e');
      rethrow;
    }
  }

  // Check if current user has liked a post
  Future<bool> hasUserLiked(String postId) async {
    final currentUser = _auth.currentUser;
    if (currentUser == null) return false;

    try {
      final postDoc = await _firestore.collection('posts').doc(postId).get();
      if (!postDoc.exists) return false;

      final data = postDoc.data() as Map<String, dynamic>;
      final likes = List<String>.from(data['likes'] ?? []);

      return likes.contains(currentUser.uid);
    } catch (e) {
      print('❌ Error checking like status: $e');
      return false;
    }
  }

  // Get like count for a post
  Future<int> getLikeCount(String postId) async {
    try {
      final postDoc = await _firestore.collection('posts').doc(postId).get();
      if (!postDoc.exists) return 0;

      final data = postDoc.data() as Map<String, dynamic>;
      final likes = List<String>.from(data['likes'] ?? []);

      return likes.length;
    } catch (e) {
      print('❌ Error getting like count: $e');
      return 0;
    }
  }

  // ========== COMMENT FUNCTIONALITY ==========

  // Add a comment to a post
  Future<void> addCommentToPost(String postId, Comment comment) async {
    try {
      final postRef = _firestore.collection('posts').doc(postId);

      await postRef.update({
        'comments': FieldValue.arrayUnion([comment.toMap()]),
        'commentCount': FieldValue.increment(1),
      });

      print('✅ Comment added to post: $postId');
    } catch (e) {
      print('❌ Error adding comment: $e');
      rethrow;
    }
  }

  // Get comments stream for a post
  Stream<List<Comment>> getCommentsStream(String postId) {
    return _firestore
        .collection('posts')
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
            timestamp: (map['timestamp'] as Timestamp).toDate(),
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

  // Delete a comment from a post
  Future<void> deleteCommentFromPost(String postId, String commentId) async {
    try {
      final postRef = _firestore.collection('posts').doc(postId);
      final postDoc = await postRef.get();

      if (!postDoc.exists) {
        throw Exception('Post not found');
      }

      final data = postDoc.data() as Map<String, dynamic>;
      final comments = data['comments'] as List<dynamic>? ?? [];

      final updatedComments = comments.where((comment) {
        final map = comment as Map<String, dynamic>;
        return map['id'] != commentId;
      }).toList();

      await postRef.update({
        'comments': updatedComments,
        'commentCount': FieldValue.increment(-1),
      });

      print('✅ Comment deleted: $commentId');
    } catch (e) {
      print('❌ Error deleting comment: $e');
      rethrow;
    }
  }

  // ========== SHARE/ANALYTICS ==========

  // Increment share count (call when user shares a post)
  Future<void> incrementShareCount(String postId) async {
    try {
      await _firestore.collection('posts').doc(postId).update({
        'shareCount': FieldValue.increment(1),
      });
      print('✅ Share count incremented for post: $postId');
    } catch (e) {
      print('❌ Error incrementing share count: $e');
      // Don't rethrow - sharing shouldn't fail if analytics fails
    }
  }

  // Increment view count (call when user views a post)
  Future<void> incrementViewCount(String postId) async {
    try {
      await _firestore.collection('posts').doc(postId).update({
        'viewCount': FieldValue.increment(1),
      });
    } catch (e) {
      print('❌ Error incrementing view count: $e');
    }
  }

  // ========== USER-SPECIFIC QUERIES ==========

  // Get posts by a specific user
  Stream<List<Post>> getPostsByUser(String userId) {
    return _firestore
        .collection('posts')
        .where('userId', isEqualTo: userId)
        .orderBy('timestamp', descending: true)
        .snapshots()
        .map((snapshot) =>
        snapshot.docs.map(_documentToPost).toList());
  }

  // Get posts liked by current user
  Stream<List<Post>> getPostsLikedByUser() {
    final currentUser = _auth.currentUser;
    if (currentUser == null) return Stream.value([]);

    return _firestore
        .collection('posts')
        .where('likes', arrayContains: currentUser.uid)
        .orderBy('timestamp', descending: true)
        .snapshots()
        .map((snapshot) =>
        snapshot.docs.map(_documentToPost).toList());
  }

  // Get posts with user's friends (if you have friends system)
  Stream<List<Post>> getPostsFromFriends(List<String> friendIds) {
    if (friendIds.isEmpty) return Stream.value([]);

    return _firestore
        .collection('posts')
        .where('userId', whereIn: friendIds)
        .orderBy('timestamp', descending: true)
        .limit(50) // Limit to prevent too many reads
        .snapshots()
        .map((snapshot) =>
        snapshot.docs.map(_documentToPost).toList());
  }
}