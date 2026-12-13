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
import 'inbox_screen.dart';
import 'search_screen.dart';
import 'story_viewer_screen.dart';

class FeedScreen extends StatefulWidget {
  const FeedScreen({super.key});

  @override
  State<FeedScreen> createState() => _FeedScreenState();
}

class _FeedScreenState extends State<FeedScreen> {
  static const int _pageSize = 10;

  final _fs = FirestoreService();
  final _scrollCtrl = ScrollController();

  late Stream<QuerySnapshot<Map<String, dynamic>>> _feedStream;
  late Stream<QuerySnapshot<Map<String, dynamic>>> _storiesStream;

  int _limit = _pageSize;
  int _loadedCount = 0;
  bool _growing = false;
  bool _uploadingStory = false;

  String get _myUid => FirebaseAuth.instance.currentUser!.uid;

  @override
  void initState() {
    super.initState();
    _feedStream = _fs.watchFeed(limit: _limit);
    _storiesStream = _fs.watchActiveStories();
    _scrollCtrl.addListener(_maybeLoadMore);
    // Housekeeping: drop expired story docs and backfill search fields for
    // accounts created before username search existed. Best-effort.
    _fs.cleanupExpiredStories(currentUid: _myUid).catchError((_) {});
    _fs.ensureUserSearchFields(_myUid).catchError((_) {});
  }

  @override
  void dispose() {
    _scrollCtrl.removeListener(_maybeLoadMore);
    _scrollCtrl.dispose();
    super.dispose();
  }

  /// Grow the feed window when the user scrolls near the bottom. Only asks
  /// for another page while the previous one came back full.
  void _maybeLoadMore() {
    if (_growing || !_scrollCtrl.hasClients) return;
    if (_loadedCount < _limit) return;
    if (_scrollCtrl.position.pixels >=
        _scrollCtrl.position.maxScrollExtent - 400) {
      _growing = true;
      setState(() {
        _limit += _pageSize;
        _feedStream = _fs.watchFeed(limit: _limit);
      });
    }
  }

  Future<void> _refresh() async {
    setState(() {
      _limit = _pageSize;
      _growing = false;
      _feedStream = _fs.watchFeed(limit: _limit);
      _storiesStream = _fs.watchActiveStories();
    });
    try {
      await _feedStream.first;
    } catch (_) {
      // StreamBuilder renders the error state with a retry button.
    }
  }

  void _retryFeed() {
    setState(() {
      _feedStream = _fs.watchFeed(limit: _limit);
      _storiesStream = _fs.watchActiveStories();
    });
  }

  Future<void> _deletePost(String postId) async {
    try {
      await _fs.deletePost(postId);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Post deleted.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not delete post: $e')),
        );
      }
    }
  }

  void _onNavTap(int index) {
    switch (index) {
      case 1:
        Navigator.of(context)
            .push(MaterialPageRoute(builder: (_) => const SearchScreen()));
        break;
      case 2:
        Navigator.of(context)
            .push(MaterialPageRoute(builder: (_) => const CreatePostScreen()));
        break;
      case 3:
        _comingSoon('Reels');
        break;
      case 4:
        Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => ProfileScreen(uid: _myUid)),
        );
        break;
    }
  }

  void _comingSoon(String label) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('$label is not built yet.')),
    );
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
      final upload = await _fs.uploadStoryImage(uid, File(picked.path));
      await _fs.createStory(
        uid: uid,
        username: user?.username ?? 'you',
        avatarUrl: user?.avatarUrl ?? '',
        imageUrl: upload.url,
        imagePath: upload.path,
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
            actions: [
              IconButton(
                onPressed: () => _comingSoon('Notifications'),
                icon: const Icon(Icons.favorite_border),
              ),
              const SizedBox(width: 4),
              IconButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const InboxScreen()),
                ),
                icon: const Icon(Icons.send_outlined),
              ),
              const SizedBox(width: 8),
            ],
          ),
        ),
      ),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: _feedStream,
        builder: (context, snap) {
          if (snap.hasError) {
            return _FeedError(onRetry: _retryFeed);
          }
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final docs = snap.data!.docs;
          _loadedCount = docs.length;
          _growing = false;
          return RefreshIndicator(
            onRefresh: _refresh,
            child: ListView(
              controller: _scrollCtrl,
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.only(top: 80, bottom: 20),
              children: [
                // --- Stories row: real Firestore stories, grouped by user ---
                SizedBox(
                  height: 100,
                  child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                    stream: _storiesStream,
                    builder: (context, storySnap) {
                      final storyDocs = storySnap.data?.docs ?? [];
                      // group by uid, keep newest-first order already from query
                      final Map<String, List<Map<String, dynamic>>> grouped =
                          {};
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
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 6),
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
                                        backgroundImage:
                                            (first['avatarUrl'] ?? '')
                                                    .toString()
                                                    .isNotEmpty
                                                ? CachedNetworkImageProvider(
                                                    first['avatarUrl'])
                                                : null,
                                        child: (first['avatarUrl'] ?? '')
                                                .toString()
                                                .isEmpty
                                            ? const Icon(Icons.person)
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
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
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
                                onDelete: data['uid'] == _myUid
                                    ? () => _deletePost(postId)
                                    : null,
                              );
                            },
                          );
                        },
                      ),
                    ),
                  );
                }),
                if (_loadedCount >= _limit && _loadedCount > 0)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 16),
                    child: Center(
                      child: SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    ),
                  ),
              ],
            ),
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

class _FeedError extends StatelessWidget {
  final VoidCallback onRetry;
  const _FeedError({required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.only(top: 120),
      children: [
        const Icon(Icons.cloud_off, size: 42, color: Colors.black45),
        const SizedBox(height: 12),
        const Center(child: Text('Could not load the feed.')),
        const SizedBox(height: 8),
        Center(
          child: OutlinedButton(onPressed: onRetry, child: const Text('Retry')),
        ),
      ],
    );
  }
}
