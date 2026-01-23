class UserModel {
  final String uid;
  final String? email;
  final String? firstName;
  final String? lastName;
  final String? bio;
  final String? photoUrl;
  final String? backgroundUrl;
  final int followers;
  final int following;
  final int posts;

  UserModel({
    required this.uid,
    this.email,
    this.firstName,
    this.lastName,
    this.bio,
    this.photoUrl,
    this.backgroundUrl,
    this.followers = 0,
    this.following = 0,
    this.posts = 0,
  });

  factory UserModel.fromMap(Map<String, dynamic> data) {
    return UserModel(
      uid: data['uid']?.toString() ?? '',
      email: data['email']?.toString(),
      firstName: data['firstName']?.toString(),
      lastName: data['lastName']?.toString(),
      bio: data['bio']?.toString(),
      photoUrl: data['photoUrl']?.toString(),
      backgroundUrl: data['backgroundUrl']?.toString(),

      // Handle both cases: could be number or list
      followers: _parseFollowerCount(data['followers']),
      following: _parseFollowerCount(data['following']),

      posts: (data['posts'] as num?)?.toInt() ?? 0,
    );
  }

  // Helper method to parse follower/following count
  static int _parseFollowerCount(dynamic value) {
    if (value == null) return 0;

    // If it's already a number
    if (value is int) return value;
    if (value is double) return value.toInt();

    // If it's a string that can be parsed as number
    if (value is String) {
      final parsed = int.tryParse(value);
      if (parsed != null) return parsed;
    }

    // If it's a list, return the length
    if (value is List<dynamic>) return value.length;

    // Try to cast to num as a last resort
    if (value is num) return value.toInt();

    return 0;
  }

  Map<String, dynamic> toMap() {
    return {
      'uid': uid,
      'email': email,
      'firstName': firstName,
      'lastName': lastName,
      'bio': bio,
      'photoUrl': photoUrl,
      'backgroundUrl': backgroundUrl,
      'followers': followers,
      'following': following,
      'posts': posts,
    };
  }

  UserModel copyWith({
    String? uid,
    String? email,
    String? firstName,
    String? lastName,
    String? bio,
    String? photoUrl,
    String? backgroundUrl,
    int? followers,
    int? following,
    int? posts,
  }) {
    return UserModel(
      uid: uid ?? this.uid,
      email: email ?? this.email,
      firstName: firstName ?? this.firstName,
      lastName: lastName ?? this.lastName,
      bio: bio ?? this.bio,
      photoUrl: photoUrl ?? this.photoUrl,
      backgroundUrl: backgroundUrl ?? this.backgroundUrl,
      followers: followers ?? this.followers,
      following: following ?? this.following,
      posts: posts ?? this.posts,
    );
  }
}