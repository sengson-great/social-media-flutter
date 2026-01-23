import 'package:cloud_firestore/cloud_firestore.dart';

class Post {
  final String id;
  final String userId;
  final String userName;
  final String? imageUrl;
  final String? videoUrl;
  final String caption;
  final List<String> likes;
  final List<Comment> comments;
  final DateTime timestamp;
  final String? location;

  Post({
    required this.id,
    required this.userId,
    required this.userName,
    this.imageUrl,
    this.videoUrl,
    required this.caption,
    this.likes = const [],
    this.comments = const [],
    required this.timestamp,
    this.location,
  });

  factory Post.fromMap(Map<String, dynamic> map) {
    // Parse timestamp
    DateTime timestamp;
    final ts = map['timestamp'];

    if (ts is Timestamp) {
      timestamp = ts.toDate();
    } else if (ts is String) {
      timestamp = DateTime.parse(ts);
    } else if (ts is int) {
      timestamp = DateTime.fromMillisecondsSinceEpoch(ts);
    } else {
      timestamp = DateTime.now();
    }

    return Post(
      id: map['id'] ?? '',
      userId: map['userId'] ?? '',
      userName: map['userName'] ?? '',
      imageUrl: map['imageUrl'],
      videoUrl: map['videoUrl'],
      caption: map['caption'] ?? '',
      likes: List<String>.from(map['likes'] ?? []),
      comments: (map['comments'] as List<dynamic>?)
          ?.map((comment) => Comment.fromMap(comment))
          .toList() ??
          [],
      timestamp: timestamp, // Use parsed timestamp
      location: map['location'],
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'userId': userId,
      'userName': userName,
      'imageUrl': imageUrl,
      'videoUrl': videoUrl,
      'caption': caption,
      'likes': likes,
      'comments': comments.map((comment) => comment.toMap()).toList(),
      'timestamp': timestamp.toUtc().toIso8601String(), // Save as String
      'location': location,
    };
  }

  Post copyWith({
    String? id,
    String? userId,
    String? userName,
    String? userProfileImage,
    String? imageUrl,
    String? videoUrl,
    String? caption,
    List<String>? likes,
    List<Comment>? comments,
    DateTime? timestamp,
    String? location,
  }) {
    return Post(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      userName: userName ?? this.userName,
      imageUrl: imageUrl ?? this.imageUrl,
      videoUrl: videoUrl ?? this.videoUrl,
      caption: caption ?? this.caption,
      likes: likes ?? this.likes,
      comments: comments ?? this.comments,
      timestamp: timestamp ?? this.timestamp,
      location: location ?? this.location,
    );
  }
}

class Comment {
  final String id;
  final String userId;
  final String userName;
  final String text;
  final DateTime timestamp;

  Comment({
    required this.id,
    required this.userId,
    required this.userName,
    required this.text,
    required this.timestamp,
  });

  factory Comment.fromMap(Map<String, dynamic> map) {
    DateTime timestamp;

    // Handle ALL possible timestamp formats
    try {
      if (map['timestamp'] is Timestamp) {
        timestamp = (map['timestamp'] as Timestamp).toDate();
      } else if (map['timestamp'] is int) {
        timestamp = DateTime.fromMillisecondsSinceEpoch(map['timestamp'] as int);
      } else if (map['timestamp'] is String) {
        // Try parsing as ISO string
        timestamp = DateTime.parse(map['timestamp'] as String);
      } else if (map['timestamp'] is Map) {
        // Handle Firestore timestamp map
        final tsMap = map['timestamp'] as Map<String, dynamic>;
        if (tsMap.containsKey('_seconds')) {
          timestamp = DateTime.fromMillisecondsSinceEpoch(
            (tsMap['_seconds'] as int) * 1000,
          );
        } else {
          timestamp = DateTime.now();
        }
      } else {
        timestamp = DateTime.now();
      }
    } catch (e) {
      timestamp = DateTime.now();
    }

    return Comment(
      id: map['id'] ?? '',
      userId: map['userId'] ?? '',
      userName: map['userName'] ?? '',
      text: map['text'] ?? '',
      timestamp: timestamp,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'userId': userId,
      'userName': userName,
      'text': text,
      'timestamp': timestamp.toUtc().toIso8601String(),
    };
  }
}