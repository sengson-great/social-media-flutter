import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class FirestoreInitializer {
  static final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  static final FirebaseAuth _auth = FirebaseAuth.instance;

  // Create posts collection with sample data
  static Future<void> initializePosts() async {
    try {
      // Get current user
      final user = _auth.currentUser;
      if (user == null) {
        print('No user logged in');
        return;
      }

      // Create sample posts
      final postsCollection = _firestore.collection('posts');

      // Sample post 1
      await postsCollection.doc('post1').set({
        'id': 'post1',
        'userId': user.uid,
        'userName': '${user.displayName ?? 'User'}',
        'userProfileImage': user.photoURL ?? '',
        'imageUrl': 'https://images.unsplash.com/photo-1575936123452-b67c3203c357',
        'videoUrl': null,
        'caption': 'Beautiful sunset at the beach! 🌅',
        'likes': [user.uid], // Start with user liking their own post
        'comments': [
          {
            'id': 'comment1',
            'userId': user.uid,
            'userName': '${user.displayName ?? 'User'}',
            'text': 'First comment!',
            'timestamp': Timestamp.now(),
          }
        ],
        'timestamp': Timestamp.now(),
        'location': 'Miami Beach, FL',
      });

      // Sample post 2
      await postsCollection.doc('post2').set({
        'id': 'post2',
        'userId': user.uid,
        'userName': '${user.displayName ?? 'User'}',
        'userProfileImage': user.photoURL ?? '',
        'imageUrl': 'https://images.unsplash.com/photo-1541963463532-d68292c34b19',
        'videoUrl': null,
        'caption': 'Exploring the mountains today! ⛰️',
        'likes': [],
        'comments': [],
        'timestamp': Timestamp.now(),
        'location': 'Rocky Mountains',
      });

      print('Posts collection initialized successfully');
    } catch (e) {
      print('Error initializing posts: $e');
    }
  }

  // Check if posts collection exists
  static Future<bool> postsCollectionExists() async {
    try {
      final snapshot = await _firestore.collection('posts').limit(1).get();
      return snapshot.docs.isNotEmpty;
    } catch (e) {
      return false;
    }
  }

  // Add a test post
  static Future<void> addTestPost(String userId, String userName) async {
    try {
      final postsCollection = _firestore.collection('posts');
      final postId = DateTime.now().millisecondsSinceEpoch.toString();

      await postsCollection.doc(postId).set({
        'id': postId,
        'userId': userId,
        'userName': userName,
        'userProfileImage': '',
        'imageUrl': 'https://picsum.photos/600/400',
        'videoUrl': null,
        'caption': 'My first post! Welcome to my profile!',
        'likes': [],
        'comments': [],
        'timestamp': Timestamp.now(),
        'location': null,
      });

      print('Test post added successfully');
    } catch (e) {
      print('Error adding test post: $e');
    }
  }
}