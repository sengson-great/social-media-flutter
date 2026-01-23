import 'package:flutter/material.dart';

import '../model/user_model.dart';
import '../model/user_repository.dart';


class PostProfileAvatar extends StatelessWidget {
  final String userId;
  final double radius;

  const PostProfileAvatar({
    super.key,
    required this.userId,
    this.radius = 20,
  });

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<UserModel?>(
      future: UserRepository().getUser(userId),
      builder: (context, snapshot) {
        String? profileImageUrl;

        if (snapshot.hasData && snapshot.data?.photoUrl != null) {
          profileImageUrl = snapshot.data!.photoUrl;
        }

        return CircleAvatar(
          radius: radius,
          backgroundImage: profileImageUrl != null && profileImageUrl.isNotEmpty
              ? NetworkImage(profileImageUrl)
              : null,
          child: profileImageUrl == null || profileImageUrl.isEmpty
              ? Icon(Icons.person, size: radius)
              : null,
        );
      },
    );
  }
}