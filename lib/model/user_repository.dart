import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:socialmedia/model/user_model.dart';

class UserRepository {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final String _collectionName = 'users';

  // Create a new user (for registration)
  Future<void> createUser(UserModel user) async {
    try {
      await _firestore
          .collection(_collectionName)
          .doc(user.uid)
          .set(user.toMap());
      print('User created successfully in Firestore: ${user.uid}');
    } catch (e) {
      print('Error creating user in Firestore: $e');
      rethrow;
    }
  }

  // Update existing user (for edit profile)
  Future<void> updateUser(UserModel user) async {
    try {
      await _firestore
          .collection(_collectionName)
          .doc(user.uid)
          .set(user.toMap(), SetOptions(merge: true));
      print('User updated successfully in Firestore');
    } catch (e) {
      print('Error updating user in Firestore: $e');
      rethrow;
    }
  }

  // Get user by UID - FIXED: Add uid to the data map
  Future<UserModel?> getUser(String uid) async {
    try {
      final doc = await _firestore.collection(_collectionName).doc(uid).get();
      if (doc.exists) {
        final data = doc.data()!;
        print('User data retrieved from Firestore: ${data.keys}');

        // Add the uid to the data map before passing to fromMap
        data['uid'] = uid;

        return UserModel.fromMap(data);
      }
      print('User document does not exist for uid: $uid');
      return null;
    } catch (e) {
      print('Error getting user from Firestore: $e');
      return null;
    }
  }

  // Stream for real-time updates - FIXED: Add uid to the data map
  Stream<UserModel?> getUserStream(String uid) {
    return _firestore
        .collection(_collectionName)
        .doc(uid)
        .snapshots()
        .map((snapshot) {
      if (snapshot.exists) {
        final data = snapshot.data()!;

        // Add the uid to the data map before passing to fromMap
        data['uid'] = uid;

        return UserModel.fromMap(data);
      }
      return null;
    });
  }
}