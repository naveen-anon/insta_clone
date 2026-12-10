class AppUser {
  final String uid;
  final String username;
  final String email;
  final String bio;
  final String avatarUrl;
  final int followersCount;
  final int followingCount;
  final int postsCount;
  final DateTime createdAt;

  AppUser({
    required this.uid,
    required this.username,
    required this.email,
    this.bio = '',
    this.avatarUrl = '',
    this.followersCount = 0,
    this.followingCount = 0,
    this.postsCount = 0,
    required this.createdAt,
  });

  factory AppUser.fromMap(Map<String, dynamic> map, String uid) {
    return AppUser(
      uid: uid,
      username: map['username'] ?? '',
      email: map['email'] ?? '',
      bio: map['bio'] ?? '',
      avatarUrl: map['avatarUrl'] ?? '',
      followersCount: map['followersCount'] ?? 0,
      followingCount: map['followingCount'] ?? 0,
      postsCount: map['postsCount'] ?? 0,
      createdAt: map['createdAt'] != null
          ? DateTime.fromMillisecondsSinceEpoch(map['createdAt'])
          : DateTime.now(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'username': username,
      'usernameLower': username.toLowerCase(),
      'email': email,
      'bio': bio,
      'avatarUrl': avatarUrl,
      'followersCount': followersCount,
      'followingCount': followingCount,
      'postsCount': postsCount,
      'createdAt': createdAt.millisecondsSinceEpoch,
    };
  }
}
