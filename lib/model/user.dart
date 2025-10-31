class User{
  int id;
  String name;
  String profilePictureUrl;
  String caption;
  String postsUrl;
  int likes;
  int comments;
  int shares;

  var commentList;

  User({
    required this.id,
    required this.name,
    required this.profilePictureUrl,
    required this.caption,
    required this.postsUrl,
    required this.likes,
    required this.comments,
    required this.shares,
  });
}