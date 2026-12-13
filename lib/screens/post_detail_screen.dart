import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../models/post.dart';
import '../services/firestore_service.dart';
import '../widgets/clay_container.dart';
import '../widgets/post_card.dart';

/// Full-screen view of a single post, opened from a profile grid tile.
class PostDetailScreen extends StatefulWidget {
  final String postId;
  const PostDetailScreen({super.key, required this.postId});

  @override
  State<PostDetailScreen> createState() => _PostDetailScreenState();
}

class _PostDetailScreenState extends State<PostDetailScreen> {
  final _fs = FirestoreService();
  late Stream<DocumentSnapshot<Map<String, dynamic>>> _postStream;

  String get _myUid => FirebaseAuth.instance.currentUser!.uid;

  @override
  void initState() {
    super.initState();
    _postStream = _fs.watchPost(widget.postId);
  }

  void _retry() {
    setState(() => _postStream = _fs.watchPost(widget.postId));
  }

  Future<void> _deleteAndClose() async {
    try {
      await _fs.deletePost(widget.postId);
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not delete post: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFE0E5EC),
      appBar: AppBar(
        title: const Text('Post'),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: _postStream,
        builder: (context, snap) {
          if (snap.hasError) {
            return _PostDetailError(onRetry: _retry);
          }
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final doc = snap.data!;
          if (!doc.exists) {
            return const Center(child: Text('This post no longer exists.'));
          }
          final data = doc.data()!;
          final post = Post(
            username: data['username'] ?? '',
            userAvatarUrl: data['avatarUrl'] ?? '',
            imageUrl: data['imageUrl'] ?? '',
            caption: data['caption'] ?? '',
            likes: (data['likesCount'] as num?)?.toInt() ?? 0,
            comments: (data['commentsCount'] as num?)?.toInt() ?? 0,
          );
          return ListView(
            padding: const EdgeInsets.all(12),
            children: [
              ClayContainer(
                padding: EdgeInsets.zero,
                child: StreamBuilder<bool>(
                  stream: _fs.watchIsLiked(widget.postId, _myUid),
                  builder: (context, likedSnap) {
                    final liked = likedSnap.data ?? false;
                    return StreamBuilder<bool>(
                      stream: _fs.watchIsSaved(_myUid, widget.postId),
                      builder: (context, savedSnap) {
                        final saved = savedSnap.data ?? false;
                        return PostCard(
                          post: post,
                          postId: widget.postId,
                          liked: liked,
                          saved: saved,
                          onLikeToggle: () =>
                              _fs.toggleLike(widget.postId, _myUid, !liked),
                          onSaveToggle: () =>
                              _fs.toggleSave(_myUid, widget.postId, !saved),
                          onDelete:
                              data['uid'] == _myUid ? _deleteAndClose : null,
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _PostDetailError extends StatelessWidget {
  final VoidCallback onRetry;
  const _PostDetailError({required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('Could not load this post.'),
          const SizedBox(height: 8),
          OutlinedButton(onPressed: onRetry, child: const Text('Retry')),
        ],
      ),
    );
  }
}
