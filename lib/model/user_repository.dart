import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:socialmedia/model/post_model.dart';
import 'package:socialmedia/model/user_model.dart';

class UserRepository {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final String _collectionName = 'users';

  // Create a new user (for registration)
  Future<void> createUser(UserModel user) async {
    try {
      final userMap = user.toMap();

      // Add search keywords for better search
      final searchKeywords = <String>[];

      if (user.firstName != null) {
        searchKeywords.add(user.firstName!.toLowerCase());
      }

      if (user.lastName != null) {
        searchKeywords.add(user.lastName!.toLowerCase());
      }

      if (user.email != null) {
        searchKeywords.add(user.email!.toLowerCase());
      }

      // Add full name combination
      if (user.firstName != null && user.lastName != null) {
        searchKeywords.add('${user.firstName!.toLowerCase()} ${user.lastName!.toLowerCase()}');
      }

      userMap['searchKeywords'] = searchKeywords;

      await _firestore
          .collection(_collectionName)
          .doc(user.uid)
          .set(userMap);
      print('User created successfully in Firestore: ${user.uid}');
    } catch (e) {
      print('Error creating user in Firestore: $e');
      rethrow;
    }
  }

  // Update existing user (for edit profile)
  Future<void> updateUser(UserModel user) async {
    try {
      // Validate that we're not storing base64
      final userMap = user.toMap();

      // Check for base64 in photoUrl
      if (userMap['photoUrl'] != null &&
          userMap['photoUrl'].toString().startsWith('/9j/')) {
        print('WARNING: Attempting to save base64 as photoUrl!');
        // Don't save base64 - you should upload to Storage first
        userMap['photoUrl'] = null;
      }

      // Check for base64 in backgroundUrl
      if (userMap['backgroundUrl'] != null &&
          userMap['backgroundUrl'].toString().startsWith('/9j/')) {
        print('WARNING: Attempting to save base64 as backgroundUrl!');
        userMap['backgroundUrl'] = null;
      }

      await _firestore
          .collection('users')
          .doc(user.uid)
          .update(userMap);
    } catch (e) {
      print('Error updating user: $e');
      rethrow;
    }
  }

  // Get user by UID - FIXED: Add uid to the data map
  Future<UserModel?> getUser(String uid) async {
    try {
      final doc = await _firestore.collection(_collectionName).doc(uid).get();
      if (doc.exists) {
        // Use data() with type casting
        final data = doc.data() as Map<String, dynamic>?;
        if (data == null) return null;

        print('User data retrieved from Firestore: ${data.keys}');

        // Create a new map with uid
        final userData = Map<String, dynamic>.from(data);
        userData['uid'] = uid;

        return UserModel.fromMap(userData);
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
        final data = snapshot.data() as Map<String, dynamic>?;
        if (data == null) return null;

        // Create a new map with uid
        final userData = Map<String, dynamic>.from(data);
        userData['uid'] = uid;

        return UserModel.fromMap(userData);
      }
      return null;
    });
  }

  // Search users by name or email - UPDATED
  Stream<List<UserModel>> searchUsers(String query) {
    if (query.isEmpty) {
      return Stream.value([]);
    }

    try {
      final queryLower = query.toLowerCase();

      return _firestore
          .collection(_collectionName)
          .where('searchKeywords', arrayContains: queryLower)
          .snapshots()
          .map((snapshot) {
        return snapshot.docs.map((doc) {
          final data = doc.data() as Map<String, dynamic>;
          final userData = Map<String, dynamic>.from(data);
          userData['uid'] = doc.id;
          return UserModel.fromMap(userData);
        }).toList();
      });
    } catch (e) {
      print('Error searching users: $e');
      return Stream.value([]);
    }
  }

  Future<List<UserModel>> getUsersBatch(List<String> userIds) async {
    try {
      if (userIds.isEmpty) return [];

      // Split into chunks of 10 (Firestore 'in' query limit)
      final chunks = <List<String>>[];
      for (var i = 0; i < userIds.length; i += 10) {
        chunks.add(userIds.sublist(i, i + 10 > userIds.length ? userIds.length : i + 10));
      }

      final allUsers = <UserModel>[];

      for (final chunk in chunks) {
        final querySnapshot = await FirebaseFirestore.instance
            .collection('users')
            .where(FieldPath.documentId, whereIn: chunk)
            .get();

        for (final doc in querySnapshot.docs) {
          try {
            final user = UserModel.fromMap({
              'uid': doc.id, // Use 'uid' as the field name
              ...doc.data(),
            });
            allUsers.add(user);
          } catch (e) {
            print('Error parsing user ${doc.id}: $e');
          }
        }
      }

      return allUsers;
    } catch (e) {
      print('Error in getUsersBatch: $e');
      return [];
    }
  }

  // Alternative: Search using multiple fields - UPDATED
  Future<List<UserModel>> searchUsersFuture(String query) async {
    if (query.isEmpty) {
      print('Search query is empty');
      return [];
    }

    try {
      final queryLower = query.toLowerCase();
      print('Searching for: $queryLower');

      final users = <UserModel>{};

      // Function to process query results
      void processQueryResults(QuerySnapshot snapshot, String fieldName) {
        print('Found ${snapshot.docs.length} documents in $fieldName query');
        for (final doc in snapshot.docs) {
          final data = doc.data() as Map<String, dynamic>;
          print('Document ID: ${doc.id}, Name: ${data['firstName']} ${data['lastName']}');
          final userData = Map<String, dynamic>.from(data);
          userData['uid'] = doc.id;
          users.add(UserModel.fromMap(userData));
        }
      }

      // Method 1: Search using arrayContains (if you have searchKeywords field)
      try {
        print('Querying searchKeywords...');
        final keywordQuery = await _firestore
            .collection(_collectionName)
            .where('searchKeywords', arrayContains: queryLower)
            .get();
        processQueryResults(keywordQuery, 'searchKeywords');
      } catch (e) {
        print('Error with searchKeywords query: $e');
      }

      // Method 2: Simple get all and filter locally (for small datasets)
      print('Querying all users for local filtering...');
      final allUsersQuery = await _firestore
          .collection(_collectionName)
          .get();

      for (final doc in allUsersQuery.docs) {
        final data = doc.data() as Map<String, dynamic>;
        final firstName = (data['firstName'] as String?)?.toLowerCase() ?? '';
        final lastName = (data['lastName'] as String?)?.toLowerCase() ?? '';
        final email = (data['email'] as String?)?.toLowerCase() ?? '';

        // Check if query matches any field
        final matches = firstName.contains(queryLower) ||
            lastName.contains(queryLower) ||
            email.contains(queryLower) ||
            '${firstName} ${lastName}'.contains(queryLower) ||
            '${lastName} ${firstName}'.contains(queryLower);

        if (matches) {
          print('Local match found: ${data['firstName']} ${data['lastName']}');
          final userData = Map<String, dynamic>.from(data);
          userData['uid'] = doc.id;
          users.add(UserModel.fromMap(userData));
        }
      }

      print('Total unique users found: ${users.length}');
      return users.toList();
    } catch (e) {
      print('Error searching users: $e');
      return [];
    }
  }

  // Get all users (for testing or admin purposes)
  Stream<List<UserModel>> getAllUsers() {
    return _firestore
        .collection(_collectionName)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs.map((doc) {
        final data = doc.data() as Map<String, dynamic>;
        final userData = Map<String, dynamic>.from(data);
        userData['uid'] = doc.id;
        return UserModel.fromMap(userData);
      }).toList();
    });
  }
}