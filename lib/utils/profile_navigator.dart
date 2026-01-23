// utils/profile_navigator.dart
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../pages/MyProfilePage.dart';
import '../pages/UserProfilePage.dart';

class ProfileNavigator {
  static void navigateToProfile(BuildContext context, String? userId) {
    final currentUserId = FirebaseAuth.instance.currentUser?.uid;

    // If viewing own profile or no userId provided
    if (userId == null || userId == currentUserId) {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (context) => const MyProfilePage(userId: '',)),
      );
    } else {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => UserProfilePage(userId: userId),
        ),
      );
    }
  }
}