// services/follow_service.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class FollowService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  // Helper method to safely extract list from Firestore data
  List<String> _extractUserList(dynamic data, String fieldName) {
    if (data == null) return [];

    // If it's already a List, convert to List<String>
    if (data is List<dynamic>) {
      return data.map((item) => item.toString()).toList();
    }

    // If it's a number (like followersCount or followingCount), return empty list
    if (data is int || data is double) {
      return [];
    }

    // If it's a Map, try to get the list
    if (data is Map<String, dynamic>) {
      final fieldData = data[fieldName];
      if (fieldData is List<dynamic>) {
        return fieldData.map((item) => item.toString()).toList();
      }
      return [];
    }

    return [];
  }

  Future<bool> isFollowing(String targetUserId) async {
    final currentUserId = _auth.currentUser?.uid;
    if (currentUserId == null) return false;

    try {
      final userDoc = await _firestore.collection('users').doc(currentUserId).get();
      if (!userDoc.exists) return false;

      final data = userDoc.data() ?? {};
      final following = _extractUserList(data, 'following');
      return following.contains(targetUserId);
    } catch (e) {
      print('Error checking follow status: $e');
      return false;
    }
  }

  Future<int> getFollowersCount(String userId) async {
    try {
      final userDoc = await _firestore.collection('users').doc(userId).get();
      if (!userDoc.exists) return 0;

      final data = userDoc.data() ?? {};

      // First try to get the count from 'followersCount' field
      final followersCount = data['followersCount'] ?? data['followers_count'];
      if (followersCount != null) {
        return (followersCount as num).toInt();
      }

      // If count field doesn't exist, use the length of followers list
      final followers = _extractUserList(data, 'followers');
      return followers.length;
    } catch (e) {
      print('Error getting followers count: $e');
      return 0;
    }
  }

  Future<int> getFollowingCount(String userId) async {
    try {
      final userDoc = await _firestore.collection('users').doc(userId).get();
      if (!userDoc.exists) return 0;

      final data = userDoc.data() ?? {};

      // First try to get the count from 'followingCount' field
      final followingCount = data['followingCount'] ?? data['following_count'];
      if (followingCount != null) {
        return (followingCount as num).toInt();
      }

      // If count field doesn't exist, use the length of following list
      final following = _extractUserList(data, 'following');
      return following.length;
    } catch (e) {
      print('Error getting following count: $e');
      return 0;
    }
  }

  Future<void> followUser(String targetUserId) async {
    final currentUserId = _auth.currentUser?.uid;
    if (currentUserId == null || currentUserId == targetUserId) return;

    try {
      final batch = _firestore.batch();

      // Current user document reference
      final currentUserRef = _firestore.collection('users').doc(currentUserId);
      final currentUserDoc = await currentUserRef.get();

      // Target user document reference
      final targetUserRef = _firestore.collection('users').doc(targetUserId);
      final targetUserDoc = await targetUserRef.get();

      if (!currentUserDoc.exists || !targetUserDoc.exists) {
        throw Exception('User document not found');
      }

      final currentUserData = currentUserDoc.data() ?? {};
      final targetUserData = targetUserDoc.data() ?? {};

      // Get current following list or create empty one
      List<String> currentFollowing = _extractUserList(currentUserData, 'following');

      // Get target followers list or create empty one
      List<String> targetFollowers = _extractUserList(targetUserData, 'followers');

      // Check if already following
      if (currentFollowing.contains(targetUserId)) {
        return; // Already following, nothing to do
      }

      // Add to following list
      currentFollowing.add(targetUserId);

      // Add to followers list
      targetFollowers.add(currentUserId);

      // Update both documents
      batch.update(currentUserRef, {
        'following': currentFollowing,
        'followingCount': FieldValue.increment(1),
      });

      batch.update(targetUserRef, {
        'followers': targetFollowers,
        'followersCount': FieldValue.increment(1),
      });

      await batch.commit();
    } catch (e) {
      print('Error following user: $e');
      rethrow;
    }
  }

  Future<void> unfollowUser(String targetUserId) async {
    final currentUserId = _auth.currentUser?.uid;
    if (currentUserId == null || currentUserId == targetUserId) return;

    try {
      final batch = _firestore.batch();

      final currentUserRef = _firestore.collection('users').doc(currentUserId);
      final currentUserDoc = await currentUserRef.get();

      final targetUserRef = _firestore.collection('users').doc(targetUserId);
      final targetUserDoc = await targetUserRef.get();

      if (!currentUserDoc.exists || !targetUserDoc.exists) {
        throw Exception('User document not found');
      }

      final currentUserData = currentUserDoc.data() ?? {};
      final targetUserData = targetUserDoc.data() ?? {};

      List<String> currentFollowing = _extractUserList(currentUserData, 'following');
      List<String> targetFollowers = _extractUserList(targetUserData, 'followers');

      // Check if actually following
      if (!currentFollowing.contains(targetUserId)) {
        return; // Not following, nothing to do
      }

      // Remove from following list
      currentFollowing.remove(targetUserId);

      // Remove from followers list
      targetFollowers.remove(currentUserId);

      // Update both documents
      batch.update(currentUserRef, {
        'following': currentFollowing,
        'followingCount': FieldValue.increment(-1),
      });

      batch.update(targetUserRef, {
        'followers': targetFollowers,
        'followersCount': FieldValue.increment(-1),
      });

      await batch.commit();
    } catch (e) {
      print('Error unfollowing user: $e');
      rethrow;
    }
  }

  Stream<bool> followStatusStream(String targetUserId) {
    final currentUserId = _auth.currentUser?.uid;
    if (currentUserId == null) return Stream.value(false);

    return _firestore
        .collection('users')
        .doc(currentUserId)
        .snapshots()
        .map((snapshot) {
      if (!snapshot.exists) return false;
      final data = snapshot.data() ?? {};
      final following = _extractUserList(data, 'following');
      return following.contains(targetUserId);
    });
  }

  Stream<int> followersCountStream(String userId) {
    return _firestore
        .collection('users')
        .doc(userId)
        .snapshots()
        .map((snapshot) {
      if (!snapshot.exists) return 0;
      final data = snapshot.data() ?? {};

      // Try to get from count field first
      final followersCount = data['followersCount'] ?? data['followers_count'];
      if (followersCount != null) {
        return (followersCount as num).toInt();
      }

      // Fall back to list length
      final followers = _extractUserList(data, 'followers');
      return followers.length;
    });
  }
}