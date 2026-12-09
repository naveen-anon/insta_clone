import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../widgets/clay_container.dart';
import '../widgets/glass_container.dart';
import '../widgets/post_card.dart';
import '../models/post.dart';

class FeedScreen extends StatelessWidget {
  const FeedScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFE0E5EC),
      extendBodyBehindAppBar: true,
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(70),
        child: GlassContainer(
          borderRadius: 0,
          child: AppBar(
            backgroundColor: Colors.transparent,
            elevation: 0,
            title: const Text(
              'insta_clone',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 22),
            ),
            actions: const [
              Icon(Icons.favorite_border),
              SizedBox(width: 16),
              Icon(Icons.send_outlined),
              SizedBox(width: 16),
            ],
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.only(top: 80, bottom: 20),
        children: [
          // Stories row
          SizedBox(
            height: 100,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              itemCount: dummyStories.length,
              itemBuilder: (_, i) {
                final story = dummyStories[i];
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Column(
                    children: [
                      ClayContainer(
                        borderRadius: 100,
                        padding: const EdgeInsets.all(3),
                        child: CircleAvatar(
                          radius: 30,
                          backgroundImage:
                              CachedNetworkImageProvider(story.imageUrl),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(story.username, style: const TextStyle(fontSize: 11)),
                    ],
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 10),
          // Posts
          ...dummyPosts.map(
            (post) => Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: ClayContainer(
                padding: EdgeInsets.zero,
                child: PostCard(post: post),
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: ClayContainer(
        borderRadius: 0,
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: const Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            Icon(Icons.home, size: 28),
            Icon(Icons.search, size: 28),
            Icon(Icons.add_box_outlined, size: 28),
            Icon(Icons.movie_creation_outlined, size: 28),
            Icon(Icons.person_outline, size: 28),
          ],
        ),
      ),
    );
  }
}
