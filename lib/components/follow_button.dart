// components/follow_button.dart
import 'package:flutter/material.dart';
import '../services/follow_service.dart';

class FollowButton extends StatefulWidget {
  final String targetUserId;
  final VoidCallback? onFollowChanged;

  const FollowButton({
    super.key,
    required this.targetUserId,
    this.onFollowChanged,
  });

  @override
  State<FollowButton> createState() => _FollowButtonState();
}

class _FollowButtonState extends State<FollowButton> {
  final FollowService _followService = FollowService();
  bool _isFollowing = false;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _checkFollowStatus();
    _setupListener();
  }

  void _setupListener() {
    // Listen for real-time follow status changes
    _followService.followStatusStream(widget.targetUserId).listen((isFollowing) {
      if (mounted) {
        setState(() {
          _isFollowing = isFollowing;
        });
      }
    });
  }

  Future<void> _checkFollowStatus() async {
    setState(() => _isLoading = true);
    try {
      final isFollowing = await _followService.isFollowing(widget.targetUserId);
      if (mounted) {
        setState(() => _isFollowing = isFollowing);
      }
    } catch (e) {
      print('Error checking follow status: $e');
    }
    if (mounted) {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _toggleFollow() async {
    if (_isLoading) return;

    // Store current state for potential rollback
    final previousState = _isFollowing;

    // Optimistically update UI
    setState(() {
      _isLoading = true;
      _isFollowing = !_isFollowing;
    });

    try {
      // Call the actual follow/unfollow service
      if (previousState) {
        // Was following, now unfollow
        await _followService.unfollowUser(widget.targetUserId);
      } else {
        // Was not following, now follow
        await _followService.followUser(widget.targetUserId);
      }

      // Notify parent widget
      widget.onFollowChanged?.call();

      // Show success message
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_isFollowing ? 'Followed!' : 'Unfollowed'),
          backgroundColor: _isFollowing ? Colors.green : Colors.grey,
          duration: const Duration(seconds: 2),
        ),
      );
    } catch (e) {
      print('Error toggling follow: $e');

      // Rollback on error
      setState(() => _isFollowing = previousState);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed: ${e.toString()}'),
          backgroundColor: Colors.red,
          duration: const Duration(seconds: 3),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading && !_isFollowing) {
      // Only show loading on initial load
      return SizedBox(
        width: 120,
        height: 36,
        child: Center(
          child: SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: Theme.of(context).primaryColor,
            ),
          ),
        ),
      );
    }

    return SizedBox(
      width: 120,
      height: 36,
      child: ElevatedButton(
        onPressed: _toggleFollow,
        style: ElevatedButton.styleFrom(
          backgroundColor: _isFollowing
              ? Colors.grey.shade200
              : Theme.of(context).primaryColor,
          foregroundColor: _isFollowing
              ? Colors.grey.shade800
              : Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
          ),
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 16),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (_isLoading && _isFollowing)
              SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.grey.shade600,
                ),
              )
            else if (_isFollowing)
              const Icon(Icons.check, size: 16)
            else
              const Icon(Icons.person_add, size: 16),

            const SizedBox(width: 6),

            Text(
              _isFollowing ? 'Following' : 'Follow',
              style: TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 14,
              ),
            ),
          ],
        ),
      ),
    );
  }
}