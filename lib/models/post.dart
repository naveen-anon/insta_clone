class Post {
  final String username;
  final String userAvatarUrl;
  final String imageUrl;
  final String caption;
  final int likes;
  final int comments;

  Post({
    required this.username,
    required this.userAvatarUrl,
    required this.imageUrl,
    required this.caption,
    required this.likes,
    required this.comments,
  });
}

class Story {
  final String username;
  final String imageUrl;

  Story({required this.username, required this.imageUrl});
}

// Dummy data for UI preview (replace with real backend later)
final List<Story> dummyStories = List.generate(
  8,
  (i) => Story(
    username: 'user_$i',
    imageUrl: 'https://picsum.photos/seed/story$i/200/200',
  ),
);

final List<Post> dummyPosts = List.generate(
  6,
  (i) => Post(
    username: 'user_$i',
    userAvatarUrl: 'https://picsum.photos/seed/avatar$i/100/100',
    imageUrl: 'https://picsum.photos/seed/post$i/600/600',
    caption: 'This is a sample caption for post #$i #flutter #ui',
    likes: 120 + i * 17,
    comments: 4 + i,
  ),
);
