import 'package:cached_network_image/cached_network_image.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../models/user_model.dart';
import '../services/firestore_service.dart';
import '../widgets/clay_container.dart';
import 'chat_screen.dart';

/// Inbox: the current user's 1:1 conversations, newest activity first.
class InboxScreen extends StatefulWidget {
  const InboxScreen({super.key});

  @override
  State<InboxScreen> createState() => _InboxScreenState();
}

class _InboxScreenState extends State<InboxScreen> {
  final _fs = FirestoreService();
  final Map<String, Future<AppUser?>> _userFutures = {};
  late Stream<QuerySnapshot<Map<String, dynamic>>> _conversationsStream;

  String get _myUid => FirebaseAuth.instance.currentUser!.uid;

  @override
  void initState() {
    super.initState();
    _conversationsStream = _fs.watchConversations(_myUid);
  }

  void _retry() {
    setState(() => _conversationsStream = _fs.watchConversations(_myUid));
  }

  Future<AppUser?> _userFuture(String uid) {
    return _userFutures.putIfAbsent(uid, () => _fs.getUser(uid));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFE0E5EC),
      appBar: AppBar(
        title: const Text('Messages'),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: _conversationsStream,
        builder: (context, snap) {
          if (snap.hasError) {
            return _InboxPlaceholder(
              icon: Icons.cloud_off,
              text: 'Could not load messages.',
              actionLabel: 'Retry',
              onAction: _retry,
            );
          }
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final docs = snap.data!.docs;
          if (docs.isEmpty) {
            return const _InboxPlaceholder(
              icon: Icons.send_outlined,
              text: 'No messages yet.\nOpen a profile and tap Message.',
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.all(12),
            itemCount: docs.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (context, i) {
              final doc = docs[i];
              final data = doc.data();
              final participants =
                  (data['participants'] as List<dynamic>? ?? [])
                      .map((e) => e.toString())
                      .toList();
              final otherUid = participants.firstWhere(
                (uid) => uid != _myUid,
                orElse: () => '',
              );
              if (otherUid.isEmpty) return const SizedBox.shrink();
              return _ConversationTile(
                otherUid: otherUid,
                userFuture: _userFuture(otherUid),
                lastMessage: (data['lastMessage'] as String?) ?? '',
                lastSenderId: (data['lastSenderId'] as String?) ?? '',
                updatedAt: (data['updatedAt'] as Timestamp?)?.toDate(),
                myUid: _myUid,
              );
            },
          );
        },
      ),
    );
  }
}

class _ConversationTile extends StatelessWidget {
  final String otherUid;
  final Future<AppUser?> userFuture;
  final String lastMessage;
  final String lastSenderId;
  final DateTime? updatedAt;
  final String myUid;

  const _ConversationTile({
    required this.otherUid,
    required this.userFuture,
    required this.lastMessage,
    required this.lastSenderId,
    required this.updatedAt,
    required this.myUid,
  });

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<AppUser?>(
      future: userFuture,
      builder: (context, snap) {
        final user = snap.data;
        final username = user?.username ?? '...';
        final avatarUrl = user?.avatarUrl ?? '';
        final preview =
            lastSenderId == myUid ? 'You: $lastMessage' : lastMessage;
        return ClayContainer(
          borderRadius: 18,
          padding: EdgeInsets.zero,
          child: ListTile(
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            leading: CircleAvatar(
              radius: 24,
              backgroundImage: avatarUrl.isNotEmpty
                  ? CachedNetworkImageProvider(avatarUrl)
                  : null,
              child: avatarUrl.isEmpty ? const Icon(Icons.person) : null,
            ),
            title: Text(
              username,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            subtitle: Text(
              preview,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.black54),
            ),
            trailing: Text(
              _relativeTime(updatedAt),
              style: const TextStyle(fontSize: 11, color: Colors.black45),
            ),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => ChatScreen(otherUid: otherUid),
              ),
            ),
          ),
        );
      },
    );
  }

  String _relativeTime(DateTime? time) {
    if (time == null) return '';
    final diff = DateTime.now().difference(time);
    if (diff.inMinutes < 1) return 'now';
    if (diff.inHours < 1) return '${diff.inMinutes}m';
    if (diff.inDays < 1) return '${diff.inHours}h';
    if (diff.inDays < 7) return '${diff.inDays}d';
    return '${time.day}/${time.month}/${time.year}';
  }
}

class _InboxPlaceholder extends StatelessWidget {
  final IconData icon;
  final String text;
  final String? actionLabel;
  final VoidCallback? onAction;

  const _InboxPlaceholder({
    required this.icon,
    required this.text,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 42, color: Colors.black38),
            const SizedBox(height: 12),
            Text(
              text,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.black54),
            ),
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: onAction,
                child: Text(actionLabel!),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
