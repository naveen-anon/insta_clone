import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../models/post.dart';
import 'clay_container.dart';
import '../screens/comments_screen.dart';

class PostCard extends StatefulWidget {
  final Post post;
  final String postId;
  final bool liked;
  final bool saved;
  final VoidCallback onLikeToggle;
  final VoidCallback onSaveToggle;

  /// When set (own posts), the 3-dot menu offers "Delete post".
  final VoidCallback? onDelete;

  const PostCard({
    super.key,
    required this.post,
    required this.postId,
    this.liked = false,
    this.saved = false,
    required this.onLikeToggle,
    required this.onSaveToggle,
    this.onDelete,
  });

  @override
  State<PostCard> createState() => _PostCardState();
}

class _PostCardState extends State<PostCard> {
  Future<void> _openPostMenu() async {
    final action = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => SafeArea(
        child: ClayContainer(
          borderRadius: 24,
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading:
                    const Icon(Icons.delete_outline, color: Colors.redAccent),
                title: const Text(
                  'Delete post',
                  style: TextStyle(color: Colors.redAccent),
                ),
                onTap: () => Navigator.pop(sheetContext, 'delete'),
              ),
              ListTile(
                leading: const Icon(Icons.close),
                title: const Text('Cancel'),
                onTap: () => Navigator.pop(sheetContext),
              ),
            ],
          ),
        ),
      ),
    );
    if (action != 'delete' || !mounted) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete post?'),
        content: const Text("This can't be undone."),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed == true) widget.onDelete!();
  }

  @override
  Widget build(BuildContext context) {
    final post = widget.post;
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                ClayContainer(
                  borderRadius: 100,
                  padding: const EdgeInsets.all(2),
                  child: CircleAvatar(
                    radius: 20,
                    backgroundImage: post.userAvatarUrl.isNotEmpty
                        ? CachedNetworkImageProvider(post.userAvatarUrl)
                        : null,
                    child: post.userAvatarUrl.isEmpty
                        ? const Icon(Icons.person, size: 20)
                        : null,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(post.username,
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                ),
                widget.onDelete == null
                    ? const Icon(Icons.more_vert)
                    : IconButton(
                        onPressed: _openPostMenu,
                        icon: const Icon(Icons.more_vert),
                        tooltip: 'Post options',
                        visualDensity: VisualDensity.compact,
                      ),
              ],
            ),
          ),
          GestureDetector(
            onDoubleTap: widget.liked ? null : widget.onLikeToggle,
            child: CachedNetworkImage(
              imageUrl: post.imageUrl,
              width: double.infinity,
              height: 320,
              fit: BoxFit.cover,
              placeholder: (_, __) => Container(
                height: 320,
                color: Colors.black12,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    GestureDetector(
                      onTap: widget.onLikeToggle,
                      child: Icon(
                        widget.liked ? Icons.favorite : Icons.favorite_border,
                        color: widget.liked ? Colors.redAccent : Colors.black87,
                        size: 26,
                      ),
                    ),
                    const SizedBox(width: 14),
                    GestureDetector(
                      onTap: () => showModalBottomSheet(
                        context: context,
                        isScrollControlled: true,
                        backgroundColor: Colors.transparent,
                        builder: (_) => CommentsScreen(postId: widget.postId),
                      ),
                      child: const Icon(Icons.mode_comment_outlined, size: 24),
                    ),
                    const SizedBox(width: 14),
                    const Icon(Icons.send_outlined, size: 24),
                    const Spacer(),
                    GestureDetector(
                      onTap: widget.onSaveToggle,
                      child: Icon(
                        widget.saved ? Icons.bookmark : Icons.bookmark_border,
                        size: 24,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text('${post.likes} likes',
                    style: const TextStyle(fontWeight: FontWeight.w600)),
                const SizedBox(height: 4),
                RichText(
                  text: TextSpan(
                    style: const TextStyle(color: Colors.black87),
                    children: [
                      TextSpan(
                        text: '${post.username}  ',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      TextSpan(text: post.caption),
                    ],
                  ),
                ),
                const SizedBox(height: 4),
                GestureDetector(
                  onTap: () => showModalBottomSheet(
                    context: context,
                    isScrollControlled: true,
                    backgroundColor: Colors.transparent,
                    builder: (_) => CommentsScreen(postId: widget.postId),
                  ),
                  child: Text('View all ${post.comments} comments',
                      style: const TextStyle(color: Colors.black54)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
