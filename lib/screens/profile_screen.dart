import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/user_model.dart';
import '../services/firestore_service.dart';
import '../widgets/clay_container.dart';
import 'followers_following_screen.dart';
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
  bool _isFollowing = false;
  bool _checkingFollow = true;
  bool _followBusy = false;

  String get _myUid => FirebaseAuth.instance.currentUser!.uid;
  bool get _isOwnProfile => widget.uid == _myUid;

  @override
  void initState() {
    super.initState();
    if (!_isOwnProfile) _checkFollowStatus();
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
                SizedBox(
                  width: double.infinity,
                  child: _isOwnProfile
                      ? OutlinedButton(
                          onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute(
                                builder: (_) => const EditProfileScreen()),
                          ),
                          child: const Text('Edit profile'),
                        )
                      : _checkingFollow
                          ? const Center(child: CircularProgressIndicator())
                          : ElevatedButton(
                              onPressed: _followBusy ? null : _toggleFollow,
                              child: Text(_isFollowing ? 'Unfollow' : 'Follow'),
                            ),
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
