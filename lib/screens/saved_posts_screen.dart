import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/post.dart';
import '../services/firestore_service.dart';
import '../widgets/clay_container.dart';
import '../widgets/post_card.dart';

/// The "Saved" collection: posts the current user bookmarked from the feed.
class SavedPostsScreen extends StatefulWidget {
  const SavedPostsScreen({super.key});

  @override
  State<SavedPostsScreen> createState() => _SavedPostsScreenState();
}

class _SavedPostsScreenState extends State<SavedPostsScreen> {
  final _fs = FirestoreService();

  String get _myUid => FirebaseAuth.instance.currentUser!.uid;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFE0E5EC),
      appBar: AppBar(
        title: const Text('Saved'),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: StreamBuilder<List<String>>(
        stream: _fs.watchSavedPostIds(_myUid),
        builder: (context, snap) {
          if (snap.hasError) {
            return const Center(child: Text('Could not load saved posts.'));
          }
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final ids = snap.data!;
          if (ids.isEmpty) {
            return const Center(
              child: Text(
                'Nothing saved yet.\nTap the bookmark on a post to save it.',
                textAlign: TextAlign.center,
              ),
            );
          }
          return ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: ids.length,
            itemBuilder: (context, i) => _SavedPostCard(
              fs: _fs,
              uid: _myUid,
              postId: ids[i],
            ),
          );
        },
      ),
    );
  }
}

class _SavedPostCard extends StatelessWidget {
  final FirestoreService fs;
  final String uid;
  final String postId;

  const _SavedPostCard({
    required this.fs,
    required this.uid,
    required this.postId,
  });

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      future: fs.getPost(postId),
      builder: (context, postSnap) {
        if (postSnap.hasError) return const SizedBox.shrink();
        if (!postSnap.hasData) {
          return const Padding(
            padding: EdgeInsets.all(12),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        final doc = postSnap.data!;
        if (!doc.exists) return const SizedBox.shrink();
        final data = doc.data()!;
        final post = Post(
          username: data['username'] ?? '',
          userAvatarUrl: data['avatarUrl'] ?? '',
          imageUrl: data['imageUrl'] ?? '',
          caption: data['caption'] ?? '',
          likes: data['likesCount'] ?? 0,
          comments: data['commentsCount'] ?? 0,
        );
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: ClayContainer(
            padding: EdgeInsets.zero,
            child: StreamBuilder<bool>(
              stream: fs.watchIsLiked(postId, uid),
              builder: (context, likedSnap) {
                final liked = likedSnap.data ?? false;
                return StreamBuilder<bool>(
                  stream: fs.watchIsSaved(uid, postId),
                  builder: (context, savedSnap) {
                    final saved = savedSnap.data ?? false;
                    return PostCard(
                      post: post,
                      postId: postId,
                      liked: liked,
                      saved: saved,
                      onLikeToggle: () => fs.toggleLike(postId, uid, !liked),
                      onSaveToggle: () => fs.toggleSave(uid, postId, !saved),
                      onDelete: data['uid'] == uid
                          ? () async {
                              try {
                                await fs.deletePost(postId);
                              } catch (e) {
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content:
                                          Text('Could not delete post: $e'),
                                    ),
                                  );
                                }
                              }
                            }
                          : null,
                    );
                  },
                );
              },
            ),
          ),
        );
      },
    );
  }
}
