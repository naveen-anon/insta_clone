import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../models/user_model.dart';
import '../services/firestore_service.dart';
import 'profile_screen.dart';

class FollowersFollowingScreen extends StatefulWidget {
  final String uid;
  final bool initialTabFollowers;
  const FollowersFollowingScreen({
    super.key,
    required this.uid,
    this.initialTabFollowers = true,
  });

  @override
  State<FollowersFollowingScreen> createState() =>
      _FollowersFollowingScreenState();
}

class _FollowersFollowingScreenState extends State<FollowersFollowingScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final _fs = FirestoreService();

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 2,
      vsync: this,
      initialIndex: widget.initialTabFollowers ? 0 : 1,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFE0E5EC),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        bottom: TabBar(
          controller: _tabController,
          labelColor: Colors.black,
          tabs: const [Tab(text: 'Followers'), Tab(text: 'Following')],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _UserListStream(stream: _fs.watchFollowers(widget.uid)),
          _UserListStream(stream: _fs.watchFollowing(widget.uid)),
        ],
      ),
    );
  }
}

class _UserListStream extends StatelessWidget {
  final Stream<List<String>> stream;
  const _UserListStream({required this.stream});

  @override
  Widget build(BuildContext context) {
    final fs = FirestoreService();
    return StreamBuilder<List<String>>(
      stream: stream,
      builder: (context, snap) {
        if (snap.hasError) {
          return const Center(child: Text('Could not load this list.'));
        }
        if (!snap.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final uids = snap.data!;
        if (uids.isEmpty) {
          return const Center(child: Text('No one here yet.'));
        }
        return ListView.builder(
          itemCount: uids.length,
          itemBuilder: (context, i) => _UserTile(uid: uids[i], fs: fs),
        );
      },
    );
  }
}

/// Keeps one Future per user instead of refetching on every rebuild.
class _UserTile extends StatefulWidget {
  final String uid;
  final FirestoreService fs;
  const _UserTile({required this.uid, required this.fs});

  @override
  State<_UserTile> createState() => _UserTileState();
}

class _UserTileState extends State<_UserTile> {
  late final Future<AppUser?> _future = widget.fs.getUser(widget.uid);

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<AppUser?>(
      future: _future,
      builder: (context, userSnap) {
        if (userSnap.hasError) return const SizedBox.shrink();
        if (!userSnap.hasData) {
          return const ListTile(
            leading: CircleAvatar(child: Icon(Icons.person)),
            title: Text('Loading...'),
          );
        }
        final user = userSnap.data;
        if (user == null) return const SizedBox.shrink();
        return ListTile(
          leading: CircleAvatar(
            backgroundImage: user.avatarUrl.isNotEmpty
                ? CachedNetworkImageProvider(user.avatarUrl)
                : null,
            child: user.avatarUrl.isEmpty ? const Icon(Icons.person) : null,
          ),
          title: Text(user.username),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => ProfileScreen(uid: user.uid)),
          ),
        );
      },
    );
  }
}
