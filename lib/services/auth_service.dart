// services/auth_service.dart
import 'package:firebase_auth/firebase_auth.dart';

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;

  // Get current user
  User? get currentUser => _auth.currentUser;

  // Get current user data as map
  Map<String, dynamic> getCurrentUserData() {
    final user = _auth.currentUser;
    if (user == null) {
      return {
        'id': 'anonymous_user',
        'name': 'Anonymous',
        'photoUrl': null,
      };
    }

    return {
      'id': user.uid,
      'name': user.displayName ?? user.email?.split('@')[0] ?? 'User',
      'photoUrl': user.photoURL,
      'email': user.email,
    };
  }

  // Check if user is logged in
  bool get isLoggedIn => _auth.currentUser != null;

  // Sign in anonymously (for testing)
  Future<void> signInAnonymously() async {
    await _auth.signInAnonymously();
  }
}