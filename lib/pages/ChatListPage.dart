// pages/chat_list_page.dart
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';

import '../services/chat_service.dart';
import '../model/user_repository.dart';
import 'ChatRoomPage.dart';

class ChatListPage extends StatefulWidget {
  const ChatListPage({super.key});

  @override
  State<ChatListPage> createState() => _ChatListPageState();
}

class _ChatListPageState extends State<ChatListPage> {
  final ChatService _chatService = ChatService();
  final UserRepository _userRepository = UserRepository();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Messages'),
        actions: [
          IconButton(
            icon: const Icon(Icons.search),
            onPressed: () {
              // Implement search
            },
          ),
        ],
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: _chatService.getUserChatRooms(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return Center(child: Text('Error: ${snapshot.error}'));
          }

          final chatRooms = snapshot.data!.docs;

          if (chatRooms.isEmpty) {
            return const Center(
              child: Text('No messages yet'),
            );
          }

          return ListView.builder(
            itemCount: chatRooms.length,
            itemBuilder: (context, index) {
              final chatRoom = chatRooms[index];
              final data = chatRoom.data() as Map<String, dynamic>;
              final participants = List<String>.from(data['participants']);
              final otherUserId = participants.firstWhere(
                    (id) => id != _chatService.currentUserId,
              );

              DateTime? _parseTimestamp(dynamic timestamp) {
                if (timestamp == null) return null;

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
                  }
                } catch (e) {
                  return null;
                }

                return null;
              }

              return FutureBuilder(
                future: _userRepository.getUser(otherUserId),
                builder: (context, userSnapshot) {
                  if (userSnapshot.connectionState == ConnectionState.waiting) {
                    return const ListTile(
                      leading: CircleAvatar(child: Icon(Icons.person)),
                      title: Text('Loading...'),
                    );
                  }

                  if (userSnapshot.hasError) {
                    return const ListTile(
                      title: Text('Error loading user'),
                    );
                  }

                  final user = userSnapshot.data!;
                  final unreadCount = data['unreadCount']?[_chatService.currentUserId] ?? 0;
                  final lastMessage = data['lastMessage'] ?? '';
                  final lastMessageTime = _parseTimestamp(data['lastMessageTime']);


                  return ListTile(
                    leading: CircleAvatar(
                      backgroundImage: user.photoUrl?.isNotEmpty == true
                          ? NetworkImage(user.photoUrl!)
                          : null,
                      child: user.photoUrl?.isEmpty == true
                          ? const Icon(Icons.person)
                          : null,
                    ),
                    title: Text('${user.firstName} ${user.lastName}'),
                    subtitle: Text(
                      lastMessage,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (lastMessageTime != null)
                          Text(
                            DateFormat('HH:mm').format(lastMessageTime),
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey.shade600,
                            ),
                          ),
                        if (unreadCount > 0)
                          Container(
                            margin: const EdgeInsets.only(top: 4),
                            padding: const EdgeInsets.all(4),
                            decoration: const BoxDecoration(
                              color: Colors.red,
                              shape: BoxShape.circle,
                            ),
                            child: Text(
                              unreadCount.toString(),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 10,
                              ),
                            ),
                          ),
                      ],
                    ),
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => ChatRoomPage(
                            chatRoomId: chatRoom.id,
                            otherUserId: otherUserId,
                            otherUserName: '${user.firstName} ${user.lastName}',
                          ),
                        ),
                      );
                    },
                  );
                },
              );
            },
          );
        },
      ),
    );
  }
}