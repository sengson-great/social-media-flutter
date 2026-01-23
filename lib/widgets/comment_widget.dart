import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../components/PostProfileAvatar.dart';
import '../model/post_model.dart';
import '../model/user_model.dart';

class CommentWidget extends StatelessWidget {
  final Comment comment;
  final bool isOwnComment;
  final VoidCallback? onDelete;

  // REMOVE the 'user' parameter - we don't need it
  const CommentWidget({
    super.key,
    required this.comment,
    required this.isOwnComment,
    this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PostProfileAvatar(
            userId: comment.userId,
            radius: 20,
          ),
          const SizedBox(width: 12),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        comment.userName, // This already shows "James Sok"!
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
                    ),
                    Text(
                      _formatTime(comment.timestamp),
                      style: const TextStyle(
                        fontSize: 12,
                        color: Colors.grey,
                      ),
                    ),
                    if (isOwnComment && onDelete != null) ...[
                      IconButton(
                        icon: const Icon(Icons.delete_outline, size: 18),
                        onPressed: onDelete,
                        color: Colors.grey,
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 4),
                Text(comment.text),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _formatTime(DateTime timestamp) {
    final now = DateTime.now();
    final difference = now.difference(timestamp);

    if (difference.inMinutes < 1) return 'Just now';
    if (difference.inHours < 1) return '${difference.inMinutes}m';
    if (difference.inDays < 1) return '${difference.inHours}h';
    return '${difference.inDays}d';
  }
}