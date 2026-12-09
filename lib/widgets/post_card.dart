import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../models/post.dart';
import 'clay_container.dart';

class PostCard extends StatefulWidget {
  final Post post;
  const PostCard({super.key, required this.post});

  @override
  State<PostCard> createState() => _PostCardState();
}

class _PostCardState extends State<PostCard> {
  bool liked = false;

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
                    backgroundImage: CachedNetworkImageProvider(post.userAvatarUrl),
                  ),
                ),
                const SizedBox(width: 10),
                Text(post.username,
                    style: const TextStyle(fontWeight: FontWeight.w600)),
              ],
            ),
          ),
          CachedNetworkImage(
            imageUrl: post.imageUrl,
            width: double.infinity,
            height: 320,
            fit: BoxFit.cover,
            placeholder: (_, __) => Container(
              height: 320,
              color: Colors.black12,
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
                      onTap: () => setState(() => liked = !liked),
                      child: Icon(
                        liked ? Icons.favorite : Icons.favorite_border,
                        color: liked ? Colors.redAccent : Colors.black87,
                        size: 26,
                      ),
                    ),
                    const SizedBox(width: 14),
                    const Icon(Icons.mode_comment_outlined, size: 24),
                    const SizedBox(width: 14),
                    const Icon(Icons.send_outlined, size: 24),
                  ],
                ),
                const SizedBox(height: 8),
                Text('${post.likes + (liked ? 1 : 0)} likes',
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
                Text('View all ${post.comments} comments',
                    style: const TextStyle(color: Colors.black54)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
