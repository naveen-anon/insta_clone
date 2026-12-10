import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';

class StoryItem {
  final String imageUrl;
  final String username;
  final String avatarUrl;
  StoryItem(
      {required this.imageUrl,
      required this.username,
      required this.avatarUrl});
}

/// Full-screen story viewer — tap right/left to advance/go back,
/// auto-advances every 5s like real Instagram stories.
class StoryViewerScreen extends StatefulWidget {
  final List<StoryItem> stories;
  final int initialIndex;

  const StoryViewerScreen({
    super.key,
    required this.stories,
    this.initialIndex = 0,
  });

  @override
  State<StoryViewerScreen> createState() => _StoryViewerScreenState();
}

class _StoryViewerScreenState extends State<StoryViewerScreen>
    with SingleTickerProviderStateMixin {
  late int _index;
  late AnimationController _controller;
  static const _duration = Duration(seconds: 5);

  @override
  void initState() {
    super.initState();
    _index = widget.initialIndex;
    _controller = AnimationController(vsync: this, duration: _duration)
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed) _next();
      });
    _controller.forward();
  }

  void _next() {
    if (_index < widget.stories.length - 1) {
      setState(() => _index++);
      _controller
        ..reset()
        ..forward();
    } else {
      Navigator.of(context).pop();
    }
  }

  void _prev() {
    if (_index > 0) {
      setState(() => _index--);
      _controller
        ..reset()
        ..forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final story = widget.stories[_index];
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          Positioned.fill(
            child: CachedNetworkImage(
              imageUrl: story.imageUrl,
              fit: BoxFit.contain,
            ),
          ),
          // Tap zones: left 1/3 = prev, right 2/3 = next
          Positioned.fill(
            child: Row(
              children: [
                Expanded(
                  flex: 1,
                  child: GestureDetector(
                    onTap: _prev,
                    behavior: HitTestBehavior.translucent,
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: GestureDetector(
                    onTap: _next,
                    behavior: HitTestBehavior.translucent,
                  ),
                ),
              ],
            ),
          ),
          // Progress bars
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Row(
                children: List.generate(widget.stories.length, (i) {
                  return Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 2),
                      child: AnimatedBuilder(
                        animation: _controller,
                        builder: (context, _) {
                          double value;
                          if (i < _index) {
                            value = 1;
                          } else if (i == _index) {
                            value = _controller.value;
                          } else {
                            value = 0;
                          }
                          return ClipRRect(
                            borderRadius: BorderRadius.circular(2),
                            child: LinearProgressIndicator(
                              value: value,
                              minHeight: 3,
                              backgroundColor: Colors.white24,
                              valueColor:
                                  const AlwaysStoppedAnimation(Colors.white),
                            ),
                          );
                        },
                      ),
                    ),
                  );
                }),
              ),
            ),
          ),
          // Header: avatar + username + close
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 16, 12, 0),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 18,
                    backgroundImage: story.avatarUrl.isNotEmpty
                        ? CachedNetworkImageProvider(story.avatarUrl)
                        : null,
                  ),
                  const SizedBox(width: 8),
                  Text(story.username,
                      style: const TextStyle(
                          color: Colors.white, fontWeight: FontWeight.w600)),
                  const Spacer(),
                  IconButton(
                    icon: const Icon(Icons.close, color: Colors.white),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
