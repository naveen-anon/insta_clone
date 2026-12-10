import 'dart:io';
import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:image_picker/image_picker.dart';
import '../widgets/clay_container.dart';
import '../widgets/glass_container.dart';
import '../widgets/post_card.dart';
import '../models/post.dart';
import '../services/firestore_service.dart';
import 'profile_screen.dart';
import 'create_post_screen.dart';
import 'search_screen.dart';
import 'story_viewer_screen.dart';

class FeedScreen extends StatefulWidget {
  const FeedScreen({super.key});

  @override
  State<FeedScreen> createState() => _FeedScreenState();
}

class _FeedScreenState extends State<FeedScreen> {
  final _fs = FirestoreService();
  bool _uploadingStory = false;

  String get _myUid => FirebaseAuth.instance.currentUser!.uid;

  void _onNavTap(int index) {
    switch (index) {
      case 1:
        Navigator.of(context)
            .push(MaterialPageRoute(builder: (_) => const SearchScreen()));
        break;
      case 2:
        Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const CreatePostScreen()));
        break;
      case 4:
        Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => ProfileScreen(uid: _myUid)),
        );
        break;
    }
  }

  Future<void> _addStory() async {
    final picker = ImagePicker();
    final picked =
        await picker.pickImage(source: ImageSource.gallery, imageQuality: 85);
    if (picked == null) return;
    setState(() => _uploadingStory = true);
    try {
      final uid = _myUid;
      final user = await _fs.getUser(uid);
      final imageUrl =
          await _fs.uploadStoryImage(uid, File(picked.path));
      await _fs.createStory(
        uid: uid,
        username: user?.username ?? 'you',
        avatarUrl: user?.avatarUrl ?? '',
        imageUrl: imageUrl,
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not upload story: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _uploadingStory = false);
    }
  }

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
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: _fs.watchFeed(),
        builder: (context, snap) {
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final docs = snap.data!.docs;
          return ListView(
            padding: const EdgeInsets.only(top: 80, bottom: 20),
            children: [
              // --- Stories row: real Firestore stories, grouped by user ---
              SizedBox(
                height: 100,
                child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                  stream: _fs.watchActiveStories(),
                  builder: (context, storySnap) {
                    final storyDocs = storySnap.data?.docs ?? [];
                    // group by uid, keep newest-first order already from query
                    final Map<String, List<Map<String, dynamic>>> grouped = {};
                    for (final d in storyDocs) {
                      final data = d.data();
                      grouped.putIfAbsent(data['uid'], () => []).add(data);
                    }
                    final uids = grouped.keys.toList();

                    return ListView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      children: [
                        // "Your story" add button — always first
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          child: GestureDetector(
                            onTap: _uploadingStory ? null : _addStory,
                            child: Column(
                              children: [
                                ClayContainer(
                                  borderRadius: 100,
                                  padding: const EdgeInsets.all(3),
                                  child: CircleAvatar(
                                    radius: 30,
                                    child: _uploadingStory
                                        ? const SizedBox(
                                            height: 18,
                                            width: 18,
                                            child: CircularProgressIndicator(
                                                strokeWidth: 2))
                                        : const Icon(Icons.add),
                                  ),
                                ),
                                const SizedBox(height: 4),
                                const Text('Your story',
                                    style: TextStyle(fontSize: 11)),
                              ],
                            ),
                          ),
                        ),
                        ...uids.map((uid) {
                          final stories = grouped[uid]!;
                          final first = stories.first;
                          return Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            child: GestureDetector(
                              onTap: () => Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => StoryViewerScreen(
                                    stories: stories
                                        .map((s) => StoryItem(
                                              imageUrl: s['imageUrl'] ?? '',
                                              username: s['username'] ?? '',
                                              avatarUrl: s['avatarUrl'] ?? '',
                                            ))
                                        .toList(),
                                  ),
                                ),
                              ),
                              child: Column(
                                children: [
                                  ClayContainer(
                                    borderRadius: 100,
                                    padding: const EdgeInsets.all(3),
                                    child: CircleAvatar(
                                      radius: 30,
                                      backgroundImage: (first['avatarUrl'] ?? '')
                                              .toString()
                                              .isNotEmpty
                                          ? CachedNetworkImageProvider(
                                              first['avatarUrl'])
                                          : null,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    first['username'] ?? '',
                                    style: const TextStyle(fontSize: 11),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ),
                            ),
                          );
                        }),
                      ],
                    );
                  },
                ),
              ),
              const SizedBox(height: 10),
              if (docs.isEmpty)
                const Padding(
                  padding: EdgeInsets.only(top: 60),
                  child: Center(child: Text('No posts yet. Be the first!')),
                ),
              ...docs.map((doc) {
                final data = doc.data();
                final postId = doc.id;
                final post = Post(
                  username: data['username'] ?? '',
                  userAvatarUrl: data['avatarUrl'] ?? '',
                  imageUrl: data['imageUrl'] ?? '',
                  caption: data['caption'] ?? '',
                  likes: data['likesCount'] ?? 0,
                  comments: data['commentsCount'] ?? 0,
                );
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  child: ClayContainer(
                    padding: EdgeInsets.zero,
                    child: StreamBuilder<bool>(
                      stream: _fs.watchIsLiked(postId, _myUid),
                      builder: (context, likedSnap) {
                        final liked = likedSnap.data ?? false;
                        return StreamBuilder<bool>(
                          stream: _fs.watchIsSaved(_myUid, postId),
                          builder: (context, savedSnap) {
                            final saved = savedSnap.data ?? false;
                            return PostCard(
                              post: post,
                              postId: postId,
                              liked: liked,
                              saved: saved,
                              onLikeToggle: () =>
                                  _fs.toggleLike(postId, _myUid, !liked),
                              onSaveToggle: () =>
                                  _fs.toggleSave(_myUid, postId, !saved),
                            );
                          },
                        );
                      },
                    ),
                  ),
                );
              }),
            ],
          );
        },
      ),
      bottomNavigationBar: ClayContainer(
        borderRadius: 0,
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            IconButton(
                onPressed: () => _onNavTap(0),
                icon: const Icon(Icons.home, size: 28)),
            IconButton(
                onPressed: () => _onNavTap(1),
                icon: const Icon(Icons.search, size: 28)),
            IconButton(
                onPressed: () => _onNavTap(2),
                icon: const Icon(Icons.add_box_outlined, size: 28)),
            IconButton(
                onPressed: () => _onNavTap(3),
                icon: const Icon(Icons.movie_creation_outlined, size: 28)),
            IconButton(
                onPressed: () => _onNavTap(4),
                icon: const Icon(Icons.person_outline, size: 28)),
          ],
        ),
      ),
    );
  }
}
