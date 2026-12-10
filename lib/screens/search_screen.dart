import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../models/user_model.dart';
import '../services/firestore_service.dart';
import '../widgets/clay_container.dart';
import '../widgets/glass_container.dart';
import 'profile_screen.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final _fs = FirestoreService();
  final _queryCtrl = TextEditingController();
  List<AppUser> _results = [];
  bool _loading = false;
  int _searchSeq = 0;

  Future<void> _search(String text) async {
    final seq = ++_searchSeq;
    setState(() => _loading = true);
    try {
      final results = await _fs.searchUsers(text);
      if (mounted && seq == _searchSeq) {
        setState(() {
          _results = results;
          _loading = false;
        });
      }
    } catch (_) {
      // Ignore stale/failed queries; a newer keystroke will replace them.
      if (mounted && seq == _searchSeq) {
        setState(() {
          _results = [];
          _loading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFE0E5EC),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(12),
              child: GlassContainer(
                borderRadius: 16,
                child: TextField(
                  controller: _queryCtrl,
                  onChanged: _search,
                  decoration: const InputDecoration(
                    hintText: 'Search users...',
                    prefixIcon: Icon(Icons.search),
                    border: InputBorder.none,
                    contentPadding: EdgeInsets.symmetric(vertical: 14),
                  ),
                ),
              ),
            ),
            if (_loading) const LinearProgressIndicator(),
            Expanded(
              child: _results.isEmpty
                  ? Center(
                      child: Text(
                        _queryCtrl.text.isEmpty
                            ? 'Search for people by username'
                            : 'No users found',
                        style: const TextStyle(color: Colors.black54),
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      itemCount: _results.length,
                      itemBuilder: (context, i) {
                        final user = _results[i];
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: ClayContainer(
                            borderRadius: 16,
                            child: ListTile(
                              leading: CircleAvatar(
                                backgroundImage: user.avatarUrl.isNotEmpty
                                    ? CachedNetworkImageProvider(user.avatarUrl)
                                    : null,
                                child: user.avatarUrl.isEmpty
                                    ? const Icon(Icons.person)
                                    : null,
                              ),
                              title: Text(user.username),
                              subtitle:
                                  Text('${user.followersCount} followers'),
                              onTap: () => Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => ProfileScreen(uid: user.uid),
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
