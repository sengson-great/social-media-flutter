// services/chat_service.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class ChatService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  // Get current user ID
  String get currentUserId => _auth.currentUser!.uid;

  // Create or get existing chat room
  Future<String> getOrCreateChatRoom(String otherUserId) async {
    final users = [currentUserId, otherUserId];
    users.sort(); // Sort to ensure consistency

    final chatRoomId = '${users[0]}_${users[1]}';

    // Check if chat room exists
    final chatRoomDoc = await _firestore
        .collection('chatRooms')
        .doc(chatRoomId)
        .get();

    if (!chatRoomDoc.exists) {
      // Create new chat room
      await _firestore.collection('chatRooms').doc(chatRoomId).set({
        'participants': users,
        'createdAt': FieldValue.serverTimestamp(),
        'lastMessage': '',
        'lastMessageTime': FieldValue.serverTimestamp(),
        'unreadCount': {
          currentUserId: 0,
          otherUserId: 0,
        },
      });

      // Create participants info subcollection
      for (final userId in users) {
        await _firestore
            .collection('chatRooms')
            .doc(chatRoomId)
            .collection('participants')
            .doc(userId)
            .set({
          'userId': userId,
          'joinedAt': FieldValue.serverTimestamp(),
        });
      }
    }

    return chatRoomId;
  }

  // Get messages stream
  Stream<QuerySnapshot> getMessagesStream(String chatRoomId) {
    return _firestore
        .collection('chatRooms')
        .doc(chatRoomId)
        .collection('messages')
        .orderBy('timestamp', descending: false)
        .snapshots();
  }

  // Get chat room stream
  Stream<DocumentSnapshot> getChatRoomStream(String chatRoomId) {
    return _firestore
        .collection('chatRooms')
        .doc(chatRoomId)
        .snapshots();
  }

  // Delete chat room
  Future<void> deleteChatRoom(String chatRoomId) async {
    await _firestore.collection('chatRooms').doc(chatRoomId).delete();
  }

  // Get total unread messages count
  // In ChatService class, update these methods:

// 1. Fix getTotalUnreadCount method
  Future<int> getTotalUnreadCount() async {
    try {
      final chatRooms = await _firestore
          .collection('chatRooms')
          .where('participants', arrayContains: currentUserId)
          .get();

      int total = 0;
      for (final doc in chatRooms.docs) {
        final data = doc.data() as Map<String, dynamic>;
        final unreadCount = data['unreadCount']?[currentUserId];

        // Safely convert to int
        if (unreadCount != null) {
          if (unreadCount is int) {
            total += unreadCount;
          } else if (unreadCount is double) {
            total += unreadCount.toInt();
          } else if (unreadCount is String) {
            total += int.tryParse(unreadCount) ?? 0;
          }
        }
      }

      return total;
    } catch (e) {
      print('Error getting total unread count: $e');
      return 0;
    }
  }

// 2. Fix getTotalUnreadCountStream method
  Stream<int> getTotalUnreadCountStream() {
    return _firestore
        .collection('chatRooms')
        .where('participants', arrayContains: currentUserId)
        .snapshots()
        .map((snapshot) {
      int total = 0;
      for (final doc in snapshot.docs) {
        final data = doc.data() as Map<String, dynamic>;
        final unreadCount = data['unreadCount']?[currentUserId];

        // Safely convert to int
        if (unreadCount != null) {
          if (unreadCount is int) {
            total += unreadCount;
          } else if (unreadCount is double) {
            total += unreadCount.toInt();
          } else if (unreadCount is String) {
            total += int.tryParse(unreadCount) ?? 0;
          }
        }
      }
      return total;
    })
        .handleError((error) {
      print('Error in unread count stream: $error');
      return 0;
    });
  }

// 3. Update sendMessage method to ensure unreadCount is int
  Future<void> sendMessage({
    required String chatRoomId,
    required String text,
    required String receiverId,
  }) async {
    try {
      final messageId = _firestore.collection('chatRooms').doc().id;
      final timestamp = FieldValue.serverTimestamp();

      final batch = _firestore.batch();
      final messagesRef = _firestore
          .collection('chatRooms')
          .doc(chatRoomId)
          .collection('messages')
          .doc(messageId);

      final chatRoomRef = _firestore.collection('chatRooms').doc(chatRoomId);

      // Add message
      batch.set(messagesRef, {
        'id': messageId,
        'text': text,
        'senderId': currentUserId,
        'receiverId': receiverId,
        'timestamp': timestamp,
        'read': false,
        'type': 'text',
      });

      // Get current unread count first
      final chatRoomDoc = await chatRoomRef.get();
      int currentUnread = 0;

      if (chatRoomDoc.exists) {
        final data = chatRoomDoc.data() as Map<String, dynamic>;
        final unreadValue = data['unreadCount']?[receiverId];

        // Safely convert to int
        if (unreadValue is int) {
          currentUnread = unreadValue;
        } else if (unreadValue is double) {
          currentUnread = unreadValue.toInt();
        } else if (unreadValue is String) {
          currentUnread = int.tryParse(unreadValue) ?? 0;
        }
      }

      // Update chat room with new unread count
      batch.update(chatRoomRef, {
        'lastMessage': text,
        'lastMessageTime': timestamp,
        'lastMessageSender': currentUserId,
        'unreadCount.$receiverId': currentUnread + 1, // Explicitly set as int
        'updatedAt': timestamp,
      });

      // Update sender's last seen
      final senderParticipantRef = chatRoomRef
          .collection('participants')
          .doc(currentUserId);

      batch.set(senderParticipantRef, {
        'lastSeen': timestamp,
      }, SetOptions(merge: true));

      await batch.commit();

    } catch (e) {
      print('Error sending message: $e');
      rethrow;
    }
  }

// 4. Add helper method to safely parse Firestore numbers
  int _safeParseFirestoreNumber(dynamic value) {
    if (value == null) return 0;

    if (value is int) {
      return value;
    } else if (value is double) {
      return value.toInt();
    } else if (value is String) {
      return int.tryParse(value) ?? 0;
    } else if (value is num) {
      return value.toInt();
    }

    return 0;
  }

// 5. Update getUnreadCount method
  Future<int> getUnreadCount(String chatRoomId) async {
    try {
      final doc = await _firestore
          .collection('chatRooms')
          .doc(chatRoomId)
          .get();

      if (doc.exists) {
        final data = doc.data() as Map<String, dynamic>;
        final unreadCount = data['unreadCount']?[currentUserId];
        return _safeParseFirestoreNumber(unreadCount);
      }
    } catch (e) {
      print('Error getting unread count: $e');
    }
    return 0;
  }

// 6. Update getUnreadCountStream method
  Stream<int> getUnreadCountStream(String chatRoomId) {
    return _firestore
        .collection('chatRooms')
        .doc(chatRoomId)
        .snapshots()
        .map((snapshot) {
      if (snapshot.exists) {
        final data = snapshot.data() as Map<String, dynamic>;
        final unreadCount = data['unreadCount']?[currentUserId];
        return _safeParseFirestoreNumber(unreadCount);
      }
      return 0;
    });
  }

// 7. Update markMessagesAsRead method
  Future<void> markMessagesAsRead(String chatRoomId) async {
    try {
      final unreadMessages = await _firestore
          .collection('chatRooms')
          .doc(chatRoomId)
          .collection('messages')
          .where('receiverId', isEqualTo: currentUserId)
          .where('read', isEqualTo: false)
          .get();

      if (unreadMessages.docs.isNotEmpty) {
        final batch = _firestore.batch();
        for (final doc in unreadMessages.docs) {
          batch.update(doc.reference, {'read': true});
        }

        // Update unread count to 0 (int)
        final chatRoomRef = _firestore.collection('chatRooms').doc(chatRoomId);
        batch.update(chatRoomRef, {
          'unreadCount.$currentUserId': 0, // Explicit int
        });

        await batch.commit();
      }
    } catch (e) {
      print('Error marking messages as read: $e');
    }
  }

  // Get all chat rooms for current user
  Stream<QuerySnapshot> getUserChatRooms() {
    return _firestore
        .collection('chatRooms')
        .where('participants', arrayContains: currentUserId)
        .orderBy('lastMessageTime', descending: true)
        .snapshots();
  }
}