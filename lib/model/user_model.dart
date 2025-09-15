class UserModel {
  final String uid;
  final String? email;
  final String? firstName;
  final String? lastName;
  final String? bio;
  final String? photoUrl;
  final String? backgroundUrl; // Add this line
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
    this.backgroundUrl, // Add this line
    this.followers = 0,
    this.following = 0,
    this.posts = 0,
  });

  factory UserModel.fromMap(Map<String, dynamic> data, String id) {
    return UserModel(
      uid: id,
      email: data['email'],
      firstName: data['firstName'],
      lastName: data['lastName'],
      bio: data['bio'],
      photoUrl: data['photoUrl'],
      backgroundUrl: data['backgroundUrl'], // Add this line
      followers: data['followers'] ?? 0,
      following: data['following'] ?? 0,
      posts: data['posts'] ?? 0,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'email': email,
      'firstName': firstName,
      'lastName': lastName,
      'bio': bio,
      'photoUrl': photoUrl,
      'backgroundUrl': backgroundUrl, // Add this line
      'followers': followers,
      'following': following,
      'posts': posts,
    };
  }

  UserModel copyWith({
    String? email,
    String? firstName,
    String? lastName,
    String? bio,
    String? photoUrl,
    String? backgroundUrl, // Add this line
    int? followers,
    int? following,
    int? posts,
  }) {
    return UserModel(
      uid: uid,
      email: email ?? this.email,
      firstName: firstName ?? this.firstName,
      lastName: lastName ?? this.lastName,
      bio: bio ?? this.bio,
      photoUrl: photoUrl ?? this.photoUrl,
      backgroundUrl: backgroundUrl ?? this.backgroundUrl, // Add this line
      followers: followers ?? this.followers,
      following: following ?? this.following,
      posts: posts ?? this.posts,
    );
  }
}