class UserModel {
  final String uid;
  final String? email;
  final String? firstName;
  final String? lastName;
  final String? bio;
  final String? photoUrl;
  final String? backgroundUrl;
  final int? followers;
  final int? following;
  final int? posts;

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

  // Updated with proper null handling for uid
  factory UserModel.fromMap(Map<String, dynamic> data) {
    return UserModel(
      uid: data['uid']?.toString() ?? '',
      email: data['email']?.toString(),
      firstName: data['firstName']?.toString(),
      lastName: data['lastName']?.toString(),
      bio: data['bio']?.toString(),
      photoUrl: data['photoUrl']?.toString(),
      backgroundUrl: data['backgroundUrl']?.toString(),
      followers: (data['followers'] as num?)?.toInt() ?? 0,
      following: (data['following'] as num?)?.toInt() ?? 0,
      posts: (data['posts'] as num?)?.toInt() ?? 0,
    );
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