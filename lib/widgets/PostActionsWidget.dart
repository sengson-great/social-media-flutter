import 'package:flutter/material.dart';

class PostActionsWidget extends StatelessWidget {
  final int likeCount;
  final int commentCount;
  final bool isLiked;
  final VoidCallback onLikePressed;
  final VoidCallback onCommentPressed;
  final VoidCallback onSharePressed;

  const PostActionsWidget({
    super.key,
    required this.likeCount,
    required this.commentCount,
    required this.isLiked,
    required this.onLikePressed,
    required this.onCommentPressed,
    required this.onSharePressed,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        // Like button
        IconButton(
          icon: Icon(
            isLiked ? Icons.favorite : Icons.favorite_border,
            color: isLiked ? Colors.red : Colors.grey,
          ),
          onPressed: onLikePressed,
        ),
        Text(
          _formatCount(likeCount),
          style: const TextStyle(fontSize: 14),
        ),

        const SizedBox(width: 16),

        // Comment button
        IconButton(
          icon: const Icon(Icons.comment, color: Colors.grey),
          onPressed: onCommentPressed,
        ),
        Text(
          _formatCount(commentCount),
          style: const TextStyle(fontSize: 14),
        ),

        const Spacer(),

        // Share button
        IconButton(
          icon: const Icon(Icons.share, color: Colors.grey),
          onPressed: onSharePressed,
        ),
      ],
    );
  }

  String _formatCount(int count) {
    if (count < 1000) return count.toString();
    if (count < 1000000) return '${(count / 1000).toStringAsFixed(1)}K';
    return '${(count / 1000000).toStringAsFixed(1)}M';
  }
}