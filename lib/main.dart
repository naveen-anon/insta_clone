import 'package:flutter/material.dart';
import 'screens/feed_screen.dart';

void main() {
  runApp(const InstaCloneApp());
}

class InstaCloneApp extends StatelessWidget {
  const InstaCloneApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'insta_clone',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        scaffoldBackgroundColor: const Color(0xFFE0E5EC),
        fontFamily: 'Roboto',
        useMaterial3: true,
      ),
      home: const FeedScreen(),
    );
  }
}
