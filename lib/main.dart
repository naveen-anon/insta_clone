import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'firebase_options.dart';
import 'screens/login_screen.dart';
import 'screens/feed_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  } catch (e) {
    // Placeholder firebase_options.dart (or a bad config) must not crash to
    // a black screen: show the setup steps instead.
    runApp(SetupRequiredApp(error: '$e'));
    return;
  }
  runApp(const InstaCloneApp());
}

/// Shown when the app is built without a real Firebase project linked.
class SetupRequiredApp extends StatelessWidget {
  final String error;
  const SetupRequiredApp({super.key, required this.error});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        scaffoldBackgroundColor: const Color(0xFFE0E5EC),
        useMaterial3: true,
      ),
      home: Scaffold(
        body: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.local_fire_department,
                    size: 56, color: Colors.deepOrange),
                const SizedBox(height: 16),
                const Text(
                  'Firebase is not configured',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Run these commands in the project folder, then rebuild:\n\n'
                  'flutterfire configure\n'
                  'flutter build apk --release',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 20),
                Text(
                  error,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 11, color: Colors.black54),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class InstaCloneApp extends StatelessWidget {
  /// Optional override for tests, so the app can be pumped without Firebase.
  final Stream<User?>? authStateChanges;

  const InstaCloneApp({super.key, this.authStateChanges});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'insta_clone',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        scaffoldBackgroundColor: const Color(0xFFE0E5EC),
        useMaterial3: true,
      ),
      home: AuthGate(authStateChanges: authStateChanges),
    );
  }
}

/// Routes to FeedScreen if signed in, LoginScreen otherwise.
/// Reacts live to sign-in/sign-out via authStateChanges stream.
class AuthGate extends StatelessWidget {
  final Stream<User?>? authStateChanges;

  const AuthGate({super.key, this.authStateChanges});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: authStateChanges ?? FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        if (snapshot.hasData) {
          return const FeedScreen();
        }
        return const LoginScreen();
      },
    );
  }
}
