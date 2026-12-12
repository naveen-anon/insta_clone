import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/user_model.dart';
import '../services/firestore_service.dart';
import '../widgets/clay_container.dart';
import 'chat_screen.dart';
import 'followers_following_screen.dart';
import 'post_detail_screen.dart';
import 'saved_posts_screen.dart';
import 'settings_screen.dart';
import 'edit_profile_screen.dart';

class ProfileScreen extends StatefulWidget {
  final String
      uid; // uid of profile being viewed (can be own or someone else's)
  const ProfileScreen({super.key, required this.uid});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _fs = FirestoreService();
  late Stream<QuerySnapshot<Map<String, dynamic>>> _postsStream;
  bool _isFollowing = false;
  bool _checkingFollow = true;
  bool _followBusy = false;

  String get _myUid => FirebaseAuth.instance.currentUser!.uid;
  bool get _isOwnProfile => widget.uid == _myUid;

  @override
  void initState() {
    super.initState();
    _postsStream = _fs.watchUserPosts(widget.uid);
    if (!_isOwnProfile) _checkFollowStatus();
  }

  void _retryPosts() {
    setState(() => _postsStream = _fs.watchUserPosts(widget.uid));
  }

  Future<void> _checkFollowStatus() async {
    try {
      final following = await _fs.isFollowing(_myUid, widget.uid);
      if (mounted) {
        setState(() {
          _isFollowing = following;
          _checkingFollow = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _checkingFollow = false);
    }
  }

  Future<void> _toggleFollow() async {
    if (_followBusy) return;
    setState(() => _followBusy = true);
    try {
      if (_isFollowing) {
        await _fs.unfollowUser(currentUid: _myUid, targetUid: widget.uid);
      } else {
        await _fs.followUser(currentUid: _myUid, targetUid: widget.uid);
      }
      if (mounted) setState(() => _isFollowing = !_isFollowing);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not update follow: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _followBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFE0E5EC),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: StreamBuilder<AppUser?>(
          stream: _fs.watchUser(widget.uid),
          builder: (_, snap) => Text(snap.data?.username ?? '...'),
        ),
        actions: [
          if (_isOwnProfile) ...[
            IconButton(
              icon: const Icon(Icons.bookmark_border),
              tooltip: 'Saved',
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const SavedPostsScreen()),
              ),
            ),
            IconButton(
              icon: const Icon(Icons.settings_outlined),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const SettingsScreen()),
              ),
            ),
          ],
        ],
      ),
      body: StreamBuilder<AppUser?>(
        stream: _fs.watchUser(widget.uid),
        builder: (context, snap) {
          if (snap.hasError) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Could not load this profile.'),
                  const SizedBox(height: 8),
                  OutlinedButton(
                    onPressed: () => setState(() {}),
                    child: const Text('Retry'),
                  ),
                ],
              ),
            );
          }
          if (snap.connectionState == ConnectionState.waiting &&
              !snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final user = snap.data;
          if (user == null) {
            return const Center(child: Text('User not found.'));
          }
          return SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                ClayContainer(
                  borderRadius: 100,
                  padding: const EdgeInsets.all(4),
                  child: CircleAvatar(
                    radius: 48,
                    backgroundImage: user.avatarUrl.isNotEmpty
                        ? CachedNetworkImageProvider(user.avatarUrl)
                        : null,
                    child: user.avatarUrl.isEmpty
                        ? const Icon(Icons.person, size: 48)
                        : null,
                  ),
                ),
                const SizedBox(height: 16),
                Text(user.username,
                    style: const TextStyle(
                        fontSize: 20, fontWeight: FontWeight.bold)),
                if (user.bio.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(user.bio, textAlign: TextAlign.center),
                ],
                const SizedBox(height: 20),
                ClayContainer(
                  borderRadius: 20,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      _StatColumn(label: 'Posts', count: user.postsCount),
                      GestureDetector(
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => FollowersFollowingScreen(
                              uid: widget.uid,
                              initialTabFollowers: true,
                            ),
                          ),
                        ),
                        child: _StatColumn(
                            label: 'Followers', count: user.followersCount),
                      ),
                      GestureDetector(
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => FollowersFollowingScreen(
                              uid: widget.uid,
                              initialTabFollowers: false,
                            ),
                          ),
                        ),
                        child: _StatColumn(
                            label: 'Following', count: user.followingCount),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                _isOwnProfile
                    ? SizedBox(
                        width: double.infinity,
                        child: OutlinedButton(
                          onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute(
                                builder: (_) => const EditProfileScreen()),
                          ),
                          child: const Text('Edit profile'),
                        ),
                      )
                    : Row(
                        children: [
                          Expanded(
                            child: _checkingFollow
                                ? const Center(
                                    child: SizedBox(
                                      height: 20,
                                      width: 20,
                                      child: CircularProgressIndicator(
                                          strokeWidth: 2),
                                    ),
                                  )
                                : ElevatedButton(
                                    onPressed:
                                        _followBusy ? null : _toggleFollow,
                                    child: Text(
                                        _isFollowing ? 'Unfollow' : 'Follow'),
                                  ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () => Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) =>
                                      ChatScreen(otherUid: widget.uid),
                                ),
                              ),
                              icon: const Icon(Icons.send_outlined, size: 18),
                              label: const Text('Message'),
                            ),
                          ),
                        ],
                      ),
                const SizedBox(height: 24),
                _PostsGrid(
                  stream: _postsStream,
                  isOwnProfile: _isOwnProfile,
                  onRetry: _retryPosts,
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _StatColumn extends StatelessWidget {
  final String label;
  final int count;
  const _StatColumn({required this.label, required this.count});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        children: [
          Text('$count',
              style:
                  const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          Text(label, style: const TextStyle(color: Colors.black54)),
        ],
      ),
    );
  }
}

/// Three-column grid of a profile's posts, like Instagram's profile tab.
class _PostsGrid extends StatelessWidget {
  final Stream<QuerySnapshot<Map<String, dynamic>>> stream;
  final bool isOwnProfile;
  final VoidCallback onRetry;

  const _PostsGrid({
    required this.stream,
    required this.isOwnProfile,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: stream,
      builder: (context, snap) {
        if (snap.hasError) {
          return Column(
            children: [
              const Text('Could not load posts.'),
              const SizedBox(height: 8),
              OutlinedButton(onPressed: onRetry, child: const Text('Retry')),
            ],
          );
        }
        if (!snap.hasData) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 24),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        final docs = snap.data!.docs;
        if (docs.isEmpty) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 28),
            child: Column(
              children: [
                const Icon(Icons.grid_on_outlined,
                    size: 40, color: Colors.black38),
                const SizedBox(height: 8),
                Text(
                  isOwnProfile ? 'Share your first photo.' : 'No posts yet.',
                  style: const TextStyle(color: Colors.black54),
                ),
              ],
            ),
          );
        }
        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          padding: const EdgeInsets.only(top: 8),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 3,
            crossAxisSpacing: 4,
            mainAxisSpacing: 4,
          ),
          itemCount: docs.length,
          itemBuilder: (context, i) {
            final doc = docs[i];
            final imageUrl = (doc.data()['imageUrl'] as String?) ?? '';
            return GestureDetector(
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => PostDetailScreen(postId: doc.id),
                ),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: imageUrl.isEmpty
                    ? Container(
                        color: Colors.black12,
                        child: const Icon(Icons.broken_image_outlined,
                            color: Colors.black38),
                      )
                    : CachedNetworkImage(
                        imageUrl: imageUrl,
                        fit: BoxFit.cover,
                        placeholder: (_, __) =>
                            Container(color: Colors.black12),
                        errorWidget: (_, __, ___) => Container(
                          color: Colors.black12,
                          child: const Icon(Icons.broken_image_outlined,
                              color: Colors.black38),
                        ),
                      ),
              ),
            );
          },
        );
      },
    );
  }
}
